"""GraphDuck Chapter 13: Hybrid RAG Pipeline - HybridGraphRAG class"""

import duckdb
import json
import hashlib
from typing import List, Dict, Any, Tuple
import re

class HybridGraphRAG:
    """
    A Hybrid Graph RAG system with DuckDB backend.
    Combines vector search with graph-based retrieval.
    """

    def __init__(self, db_path: str = ":memory:", embedding_dim: int = 384):
        self.conn = duckdb.connect(db_path)
        self.embedding_dim = embedding_dim
        self._init_schema()

    def _init_schema(self):
        """Initialize the RAG schema."""
        # Create sequences for auto-incrementing IDs
        for seq in ['chunk_seq', 'entity_seq', 'ce_seq', 'rel_seq']:
            self.conn.execute(f"CREATE SEQUENCE IF NOT EXISTS {seq} START 1")

        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS chunks (
                id INTEGER PRIMARY KEY DEFAULT nextval('chunk_seq'),
                document_id VARCHAR,
                chunk_index INTEGER,
                text TEXT,
                embedding FLOAT[384],
                token_count INTEGER,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """)

        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS entities (
                id INTEGER PRIMARY KEY DEFAULT nextval('entity_seq'),
                name VARCHAR UNIQUE,
                entity_type VARCHAR,
                embedding FLOAT[384],
                description TEXT,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """)

        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS chunk_entities (
                id INTEGER PRIMARY KEY DEFAULT nextval('ce_seq'),
                chunk_id INTEGER REFERENCES chunks(id),
                entity_id INTEGER REFERENCES entities(id),
                frequency INTEGER DEFAULT 1,
                position INTEGER
            )
        """)

        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS relationships (
                id INTEGER PRIMARY KEY DEFAULT nextval('rel_seq'),
                source_entity_id INTEGER REFERENCES entities(id),
                target_entity_id INTEGER REFERENCES entities(id),
                relationship_type VARCHAR,
                weight DOUBLE DEFAULT 1.0,
                evidence_chunks JSON,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """)

        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS pagerank_scores (
                entity_id INTEGER PRIMARY KEY REFERENCES entities(id),
                score DOUBLE,
                computed_at TIMESTAMP
            )
        """)

    def ingest_text(self, text: str, document_id: str,
                   embedding_fn=None, entity_extraction_fn=None):
        """
        Ingest a document: chunk it, extract entities, build relationships.
        """
        # Chunk the text
        chunks = self._chunk_text(text, chunk_size=256, overlap=64)

        # For each chunk: insert, extract entities, link
        for chunk_idx, chunk_text in enumerate(chunks):
            chunk_id = self._insert_chunk(document_id, chunk_idx, chunk_text, embedding_fn)

            # Extract entities
            entities = entity_extraction_fn(chunk_text) if entity_extraction_fn else self._extract_entities(chunk_text)

            for entity in entities:
                entity_id = self._insert_entity(entity['name'], entity['type'], embedding_fn)
                self.conn.execute("""
                    INSERT INTO chunk_entities (chunk_id, entity_id, position, frequency)
                    VALUES (?, ?, ?, 1)
                """, [chunk_id, entity_id, entity.get('position', 0)])

            # Extract relationships
            relationships = self._extract_relationships(chunk_text, entities)
            for rel in relationships:
                source_entity_id = self._lookup_entity(rel['source'])
                target_entity_id = self._lookup_entity(rel['target'])
                if source_entity_id and target_entity_id:
                    self.conn.execute("""
                        INSERT OR IGNORE INTO relationships
                        (source_entity_id, target_entity_id, relationship_type, weight, evidence_chunks)
                        VALUES (?, ?, ?, 1.0, ?)
                    """, [source_entity_id, target_entity_id, rel['type'], json.dumps([chunk_id])])

    def _chunk_text(self, text: str, chunk_size: int = 256, overlap: int = 64) -> List[str]:
        """Split text into overlapping chunks."""
        words = text.split()
        chunks = []
        for i in range(0, len(words), chunk_size - overlap):
            chunk = ' '.join(words[i:i + chunk_size])
            chunks.append(chunk)
        return chunks

    def _insert_chunk(self, document_id: str, chunk_index: int, text: str, embedding_fn=None):
        """Insert a chunk and return its ID."""
        embedding = embedding_fn(text) if embedding_fn else None
        result = self.conn.execute("""
            INSERT INTO chunks (document_id, chunk_index, text, embedding, token_count)
            VALUES (?, ?, ?, ?, ?)
            RETURNING id
        """, [document_id, chunk_index, text, embedding, len(text.split())])
        return result.fetchall()[0][0]

    def _extract_entities(self, text: str) -> List[Dict]:
        """Simple entity extraction: capitalized phrases."""
        entities = []
        pattern = r'\b[A-Z][a-z]+(?:\s[A-Z][a-z]+)*\b'
        matches = re.finditer(pattern, text)
        seen = set()
        for match in matches:
            entity_name = match.group()
            if entity_name not in seen and len(entity_name) > 2:
                entities.append({
                    'name': entity_name,
                    'type': 'unknown',
                    'position': match.start()
                })
                seen.add(entity_name)
        return entities

    def _extract_relationships(self, text: str, entities: List[Dict]) -> List[Dict]:
        """Extract relationships via co-occurrence."""
        relationships = []
        entity_names = [e['name'] for e in entities]
        for i, e1 in enumerate(entity_names):
            for e2 in entity_names[i+1:]:
                if e1 in text and e2 in text:
                    relationships.append({
                        'source': e1,
                        'target': e2,
                        'type': 'co_occurs'
                    })
        return relationships

    def _insert_entity(self, name: str, entity_type: str, embedding_fn=None):
        """Insert or get entity, return ID."""
        embedding = embedding_fn(name) if embedding_fn else None
        result = self.conn.execute("""
            INSERT OR IGNORE INTO entities (name, entity_type, embedding)
            VALUES (?, ?, ?)
        """, [name, entity_type, embedding])

        # Now fetch the ID
        result = self.conn.execute("""
            SELECT id FROM entities WHERE name = ?
        """, [name])
        return result.fetchall()[0][0]

    def _lookup_entity(self, name: str):
        """Get entity ID by name."""
        result = self.conn.execute("""
            SELECT id FROM entities WHERE name = ?
        """, [name])
        rows = result.fetchall()
        return rows[0][0] if rows else None

    def compute_pagerank(self, iterations: int = 10, damping_factor: float = 0.85):
        """
        Compute PageRank on the entity relationship graph.
        """
        num_entities = self.conn.execute("SELECT COUNT(*) FROM entities").fetchall()[0][0]
        init_score = 1.0 / num_entities

        # Clear old scores
        self.conn.execute("DELETE FROM pagerank_scores")

        # Initialize
        self.conn.execute("""
            INSERT INTO pagerank_scores (entity_id, score, computed_at)
            SELECT id, ?, CURRENT_TIMESTAMP
            FROM entities
        """, [init_score])

        # Iterate
        for iteration in range(iterations):
            self.conn.execute("""
                CREATE TEMP TABLE temp_pr AS
                SELECT
                  e.id,
                  ? / ? +
                  ? * COALESCE(SUM(pr.score / out_degree.count), 0) as new_score
                FROM entities e
                LEFT JOIN relationships r ON e.id = r.target_entity_id
                LEFT JOIN pagerank_scores pr ON r.source_entity_id = pr.entity_id
                LEFT JOIN (
                  SELECT source_entity_id, COUNT(*) as count
                  FROM relationships
                  GROUP BY source_entity_id
                ) out_degree ON r.source_entity_id = out_degree.source_entity_id
                GROUP BY e.id
            """, [1.0 - damping_factor, num_entities, damping_factor])

            self.conn.execute("""
                UPDATE pagerank_scores
                SET score = (SELECT new_score FROM temp_pr WHERE temp_pr.id = pagerank_scores.entity_id)
                WHERE entity_id IN (SELECT id FROM temp_pr)
            """)

            self.conn.execute("DROP TABLE temp_pr")

    def query(self, query_text: str, embedding_fn=None, k: int = 10) -> List[Dict[str, Any]]:
        """
        Execute hybrid retrieval: vector search + graph expansion + RRF fusion.

        When embedding_fn is provided, uses actual cosine similarity for ranking.
        Without embedding_fn, falls back to text matching (ILIKE).
        """
        query_embedding = embedding_fn(query_text) if embedding_fn else None

        # --- Stage 1: Vector search on chunks ---
        if query_embedding is not None:
            chunks_result = self.conn.execute("""
                SELECT id, text,
                       array_cosine_similarity(embedding, ?::FLOAT[384]) AS sim_score
                FROM chunks
                WHERE embedding IS NOT NULL
                ORDER BY sim_score DESC
                LIMIT 20
            """, [query_embedding]).fetchall()
        else:
            # Fallback: text similarity via ILIKE
            chunks_result = self.conn.execute("""
                SELECT id, text, 0.5 AS sim_score
                FROM chunks
                WHERE text ILIKE '%' || ? || '%'
                LIMIT 20
            """, [query_text]).fetchall()

        # --- Stage 2: Vector search on entities + graph expansion ---
        if query_embedding is not None:
            seed_entities = self.conn.execute("""
                SELECT id, name, entity_type,
                       array_cosine_similarity(embedding, ?::FLOAT[384]) AS sim_score
                FROM entities
                WHERE embedding IS NOT NULL
                ORDER BY sim_score DESC
                LIMIT 10
            """, [query_embedding]).fetchall()
        else:
            seed_entities = self.conn.execute("""
                SELECT id, name, entity_type, 0.5 AS sim_score
                FROM entities
                WHERE name ILIKE '%' || ? || '%'
                LIMIT 10
            """, [query_text]).fetchall()

        # Graph expansion: one-hop neighbors of seed entities
        seed_ids = [e[0] for e in seed_entities]
        expanded_chunk_ids = set()
        if seed_ids:
            placeholders = ','.join(['?'] * len(seed_ids))
            # Find chunks connected to seed entities and their one-hop neighbors
            expansion_result = self.conn.execute(f"""
                SELECT DISTINCT ce.chunk_id
                FROM chunk_entities ce
                WHERE ce.entity_id IN ({placeholders})
                UNION
                SELECT DISTINCT ce.chunk_id
                FROM relationships r
                JOIN chunk_entities ce ON ce.entity_id = r.target_entity_id
                WHERE r.source_entity_id IN ({placeholders})
            """, seed_ids + seed_ids).fetchall()
            expanded_chunk_ids = {row[0] for row in expansion_result}

        # --- Stage 3: Reciprocal Rank Fusion ---
        # Build vector-rank lookup
        vector_rank = {}
        for rank, (chunk_id, text, score) in enumerate(chunks_result):
            vector_rank[chunk_id] = {'text': text, 'vector_rank': rank, 'sim_score': score}

        # Build graph-rank: chunks found via expansion get a bonus
        graph_rank = {}
        for rank, chunk_id in enumerate(expanded_chunk_ids):
            graph_rank[chunk_id] = rank

        # Merge all unique chunk IDs
        all_chunk_ids = set(vector_rank.keys()) | expanded_chunk_ids
        results = []
        for chunk_id in all_chunk_ids:
            v_rank = vector_rank.get(chunk_id, {}).get('vector_rank', 100)
            g_rank = graph_rank.get(chunk_id, 100)
            text = vector_rank.get(chunk_id, {}).get('text')

            # If chunk came only from graph expansion, fetch its text
            if text is None:
                row = self.conn.execute(
                    "SELECT text FROM chunks WHERE id = ?", [chunk_id]
                ).fetchone()
                text = row[0] if row else ""

            # RRF: combine vector and graph ranks (k=60 is standard)
            rrf_score = (1.0 / (v_rank + 60)) + (1.0 / (g_rank + 60))
            results.append({
                'type': 'chunk',
                'id': chunk_id,
                'text': text,
                'rrf_score': rrf_score,
                'vector_rank': v_rank,
                'graph_rank': g_rank
            })

        return sorted(results, key=lambda x: x['rrf_score'], reverse=True)[:k]

    def build_context(self, query_text: str, embedding_fn=None) -> str:
        """
        Retrieve and assemble context for LLM.
        """
        results = self.query(query_text, embedding_fn)
        context_parts = []
        for result in results:
            if result['type'] == 'chunk':
                context_parts.append(result['text'])
        return "\n\n".join(context_parts)


# Example usage
if __name__ == "__main__":
    # Mock embedding function (in practice, use sentence-transformers)
    def mock_embed(text: str):
        return [0.1] * 384

    rag = HybridGraphRAG(db_path="/tmp/rag.db", embedding_dim=384)

    # Ingest a document
    sample_text = """
    Alice works at Acme Corporation in New York.
    Bob is Alice's manager at Acme.
    The project involves developing a new AI system.
    Alice and Bob discuss the project timeline daily.
    """

    rag.ingest_text(sample_text, "doc1", embedding_fn=mock_embed)

    # Compute PageRank
    rag.compute_pagerank(iterations=10)

    # Query
    context = rag.build_context("What is the project about?", embedding_fn=mock_embed)
    print("Retrieved context:")
    print(context)
