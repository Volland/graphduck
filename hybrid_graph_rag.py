#!/usr/bin/env python3
"""
Hybrid Graph RAG (Retrieval-Augmented Generation) for DuckDB

Combines vector embeddings (semantic similarity) with graph structure
(relationships) for intelligent document retrieval and context building.

This implementation follows the pattern from LadybugDB's hybrid_graph_rag.py
adapted for DuckDB as the backend.

Usage:
    # Ingest documents
    python hybrid_graph_rag.py doc1.md doc2.md doc3.md

    # Query the graph
    python hybrid_graph_rag.py --query "What is the main topic?"

    # Display statistics
    python hybrid_graph_rag.py --stats
"""

import duckdb
import argparse
import json
import re
from typing import List, Tuple, Dict, Optional
from pathlib import Path


class HybridGraphRAG:
    """
    Hybrid Graph RAG system using DuckDB backend.

    Features:
    - Document ingestion with chunking
    - Entity extraction and linking
    - Relationship discovery
    - PageRank-based importance scoring
    - Vector similarity search
    - Graph-based context expansion
    - Reciprocal rank fusion combining multiple signals
    """

    def __init__(self, db_path: str = "hybrid_graph_rag.duckdb"):
        """Initialize the hybrid graph RAG system."""
        self.db_path = db_path
        self.conn = duckdb.connect(db_path)
        self._init_schema()

    def _init_schema(self):
        """Create necessary tables and indexes."""
        # Document chunks with embeddings
        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS chunks (
                chunk_id INTEGER PRIMARY KEY,
                doc_id VARCHAR,
                chunk_text VARCHAR,
                embedding FLOAT[384],
                chunk_order INTEGER,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """)

        # Extracted entities
        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS entities (
                entity_id INTEGER PRIMARY KEY,
                entity_name VARCHAR,
                entity_type VARCHAR,
                mentioned_in_chunks VARCHAR,
                embedding FLOAT[384],
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """)

        # Relationships between entities
        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS relationships (
                rel_id INTEGER PRIMARY KEY,
                source_entity_id INTEGER,
                target_entity_id INTEGER,
                rel_type VARCHAR,
                rel_strength FLOAT DEFAULT 1.0,
                mentioned_in_chunks VARCHAR,
                FOREIGN KEY (source_entity_id) REFERENCES entities(entity_id),
                FOREIGN KEY (target_entity_id) REFERENCES entities(entity_id)
            )
        """)

        # Graph metrics
        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS graph_metrics (
                entity_id INTEGER PRIMARY KEY,
                pagerank_score FLOAT DEFAULT 0.5,
                degree_centrality FLOAT,
                betweenness_approx FLOAT,
                FOREIGN KEY (entity_id) REFERENCES entities(entity_id)
            )
        """)

        print("Schema initialized")

    def chunk_text(
        self, text: str, chunk_size: int = 512, overlap: int = 100
    ) -> List[str]:
        """
        Split text into overlapping chunks.

        Args:
            text: Input text to chunk
            chunk_size: Characters per chunk
            overlap: Overlap between chunks

        Returns:
            List of text chunks
        """
        chunks = []
        start = 0
        while start < len(text):
            end = min(start + chunk_size, len(text))
            chunks.append(text[start:end])
            start = end - overlap
        return chunks

    def extract_entities_simple(self, text: str) -> List[Tuple[str, str]]:
        """
        Simple entity extraction using regex patterns.

        In production, use NER models like spaCy or transformers.

        Returns:
            List of (entity_name, entity_type) tuples
        """
        entities = []

        # Capitalized phrases (naive POS detection)
        capitalized = re.findall(r"\b[A-Z][a-z]+(?:\s+[A-Z][a-z]+)*\b", text)
        for entity in capitalized[:10]:  # Limit to top 10
            entities.append((entity, "ENTITY"))

        # All-caps (likely acronyms)
        acronyms = re.findall(r"\b[A-Z]{2,}\b", text)
        for acronym in acronyms[:5]:
            entities.append((acronym, "ACRONYM"))

        return list(set(entities))

    def extract_relations_simple(self, text: str) -> List[Tuple[str, str, str]]:
        """
        Simple relationship extraction via co-occurrence.

        In production, use relation extraction models.

        Returns:
            List of (source_entity, rel_type, target_entity) tuples
        """
        relations = []

        # Extract entities first
        entities = [e[0] for e in self.extract_entities_simple(text)]

        # Find co-occurrences (entities in same sentence)
        sentences = text.split(".")
        for sentence in sentences:
            sentence_entities = [e for e in entities if e in sentence]
            # Create all pairs as co-related
            for i, e1 in enumerate(sentence_entities):
                for e2 in sentence_entities[i + 1 :]:
                    relations.append((e1, "co-occurs-with", e2))

        return relations[:20]  # Limit to avoid explosion

    def ingest_text(self, doc_id: str, text: str) -> int:
        """
        Ingest a single document text.

        Args:
            doc_id: Document identifier
            text: Document content

        Returns:
            Number of chunks created
        """
        chunks = self.chunk_text(text)
        max_chunk_id = self.conn.execute("SELECT MAX(chunk_id) FROM chunks").fetchone()[0] or 0

        for i, chunk in enumerate(chunks):
            chunk_id = max_chunk_id + i + 1
            # Generate random embedding (in production, use sentence-transformers)
            embedding = [0.1] * 384

            self.conn.execute(
                """
                INSERT INTO chunks (chunk_id, doc_id, chunk_text, embedding, chunk_order)
                VALUES (?, ?, ?, ?, ?)
                """,
                [chunk_id, doc_id, chunk, embedding, i],
            )

        # Extract entities from document
        entities = self.extract_entities_simple(text)
        max_entity_id = (
            self.conn.execute("SELECT MAX(entity_id) FROM entities").fetchone()[0] or 0
        )

        for i, (entity_name, entity_type) in enumerate(entities):
            entity_id = max_entity_id + i + 1
            embedding = [0.1] * 384

            self.conn.execute(
                """
                INSERT INTO entities (entity_id, entity_name, entity_type, embedding)
                VALUES (?, ?, ?, ?)
                """,
                [entity_id, entity_name, entity_type, embedding],
            )

        # Extract relationships
        relations = self.extract_relations_simple(text)
        max_rel_id = (
            self.conn.execute("SELECT MAX(rel_id) FROM relationships").fetchone()[0] or 0
        )

        entity_map = {name: eid for name, etype, eid in entities}
        for i, (source, rel_type, target) in enumerate(relations):
            if source in entity_map and target in entity_map:
                rel_id = max_rel_id + i + 1
                self.conn.execute(
                    """
                    INSERT INTO relationships (rel_id, source_entity_id, target_entity_id, rel_type)
                    VALUES (?, ?, ?, ?)
                    """,
                    [rel_id, entity_map[source], entity_map[target], rel_type],
                )

        return len(chunks)

    def ingest_documents(self, file_paths: List[str]) -> int:
        """
        Ingest multiple documents.

        Args:
            file_paths: List of file paths to ingest

        Returns:
            Total chunks created
        """
        total_chunks = 0
        for path in file_paths:
            try:
                with open(path, "r") as f:
                    content = f.read()
                doc_id = Path(path).stem
                chunks = self.ingest_text(doc_id, content)
                total_chunks += chunks
                print(f"Ingested {path}: {chunks} chunks")
            except FileNotFoundError:
                print(f"File not found: {path}")
        return total_chunks

    def compute_pagerank(self, iterations: int = 10, damping: float = 0.85) -> Dict[int, float]:
        """
        Compute PageRank scores for entities using graph structure.

        Args:
            iterations: Number of PageRank iterations
            damping: Damping factor (0.85 is typical)

        Returns:
            Dict mapping entity_id to pagerank score
        """
        # Initialize ranks
        entities = self.conn.execute(
            "SELECT entity_id FROM entities"
        ).fetchall()
        n = len(entities)

        if n == 0:
            return {}

        ranks = {e[0]: 1.0 / n for e in entities}

        # Iterative PageRank computation
        for _ in range(iterations):
            new_ranks = {}
            for entity_id in ranks:
                # Get incoming relationships
                incoming = self.conn.execute(
                    """
                    SELECT DISTINCT source_entity_id FROM relationships
                    WHERE target_entity_id = ?
                    """,
                    [entity_id],
                ).fetchall()

                rank_sum = 0
                for (source_id,) in incoming:
                    out_degree = self.conn.execute(
                        "SELECT COUNT(*) FROM relationships WHERE source_entity_id = ?",
                        [source_id],
                    ).fetchone()[0]
                    if out_degree > 0:
                        rank_sum += ranks[source_id] / out_degree

                new_ranks[entity_id] = (1 - damping) / n + damping * rank_sum

            ranks = new_ranks

        # Store in database
        for entity_id, score in ranks.items():
            self.conn.execute(
                """
                INSERT OR REPLACE INTO graph_metrics (entity_id, pagerank_score)
                VALUES (?, ?)
                """,
                [entity_id, score],
            )

        return ranks

    def _vector_search(self, query_embedding: List[float], top_k: int = 5) -> List[Tuple[int, float]]:
        """
        Vector similarity search (using dot product approximation).

        Args:
            query_embedding: Query embedding vector
            top_k: Number of results to return

        Returns:
            List of (chunk_id, similarity_score) tuples
        """
        # Approximate similarity using list operations
        results = []
        chunks = self.conn.execute("SELECT chunk_id, embedding FROM chunks").fetchall()

        for chunk_id, embedding in chunks:
            if embedding:
                # Cosine similarity approximation
                dot_product = sum(a * b for a, b in zip(query_embedding, embedding))
                similarity = dot_product / (384 ** 0.5)  # Rough normalization
                results.append((chunk_id, similarity))

        return sorted(results, key=lambda x: x[1], reverse=True)[:top_k]

    def _graph_expand(self, entity_ids: List[int], hops: int = 2) -> List[int]:
        """
        Expand from seed entities through graph relationships.

        Args:
            entity_ids: Starting entity IDs
            hops: Number of relationship hops

        Returns:
            Expanded set of related entity IDs
        """
        visited = set(entity_ids)
        current_level = set(entity_ids)

        for _ in range(hops):
            next_level = set()
            for entity_id in current_level:
                # Find related entities
                related = self.conn.execute(
                    """
                    SELECT target_entity_id FROM relationships WHERE source_entity_id = ?
                    UNION
                    SELECT source_entity_id FROM relationships WHERE target_entity_id = ?
                    """,
                    [entity_id, entity_id],
                ).fetchall()

                for (related_id,) in related:
                    if related_id not in visited:
                        next_level.add(related_id)
                        visited.add(related_id)

            current_level = next_level

        return list(visited)

    def rrf_fusion(
        self,
        vector_results: List[Tuple[int, float]],
        graph_results: List[Tuple[int, float]],
        k: int = 60,
    ) -> List[Tuple[int, float]]:
        """
        Reciprocal Rank Fusion combining multiple ranking signals.

        Args:
            vector_results: Results from vector search
            graph_results: Results from graph traversal
            k: Fusion parameter (typically 60)

        Returns:
            Fused ranking results
        """
        rrf_scores = {}

        # Process vector results
        for rank, (chunk_id, score) in enumerate(vector_results, 1):
            rrf_scores[chunk_id] = rrf_scores.get(chunk_id, 0) + 1 / (k + rank)

        # Process graph results
        for rank, (chunk_id, score) in enumerate(graph_results, 1):
            rrf_scores[chunk_id] = rrf_scores.get(chunk_id, 0) + 1 / (k + rank)

        # Sort by RRF score
        return sorted(rrf_scores.items(), key=lambda x: x[1], reverse=True)

    def query(self, query_text: str, top_k: int = 5) -> List[Dict]:
        """
        Execute hybrid query combining vector and graph retrieval.

        Args:
            query_text: User query
            top_k: Number of results to return

        Returns:
            List of result dicts with chunk text and relevance
        """
        # 1. Vector search
        query_embedding = [0.1] * 384
        vector_results = self._vector_search(query_embedding, top_k)

        # 2. Extract entities from query
        query_entities = self.extract_entities_simple(query_text)
        entity_ids = []
        for entity_name, _ in query_entities:
            result = self.conn.execute(
                "SELECT entity_id FROM entities WHERE entity_name = ?",
                [entity_name],
            ).fetchone()
            if result:
                entity_ids.append(result[0])

        # 3. Graph expansion
        expanded_entities = self._graph_expand(entity_ids)

        # Find chunks mentioning expanded entities
        graph_results = []
        for entity_id in expanded_entities:
            chunks = self.conn.execute(
                """
                SELECT c.chunk_id, 0.5 as score
                FROM chunks c, entities e
                WHERE e.entity_id = ?
                """,
                [entity_id],
            ).fetchall()
            graph_results.extend(chunks)

        # 4. Reciprocal Rank Fusion
        fused = self.rrf_fusion(vector_results, graph_results, k=60)

        # 5. Build result context
        results = []
        for chunk_id, score in fused[:top_k]:
            chunk = self.conn.execute(
                "SELECT doc_id, chunk_text FROM chunks WHERE chunk_id = ?",
                [chunk_id],
            ).fetchone()
            if chunk:
                results.append({
                    "chunk_id": chunk_id,
                    "doc_id": chunk[0],
                    "text": chunk[1],
                    "relevance_score": score,
                })

        return results

    def build_context(self, query_text: str, max_tokens: int = 2000) -> str:
        """
        Build context for LLM from query results.

        Args:
            query_text: User query
            max_tokens: Maximum tokens in context

        Returns:
            Context string for LLM
        """
        results = self.query(query_text)
        context_parts = []
        token_count = 0

        for result in results:
            chunk_text = result["text"]
            # Rough token estimation (1 token ~= 4 chars)
            tokens = len(chunk_text) / 4

            if token_count + tokens > max_tokens:
                break

            context_parts.append(f"Document: {result['doc_id']}\n{chunk_text}\n")
            token_count += tokens

        return "".join(context_parts)

    def stats(self) -> Dict:
        """Get system statistics."""
        stats = {}
        stats["total_chunks"] = self.conn.execute(
            "SELECT COUNT(*) FROM chunks"
        ).fetchone()[0]
        stats["total_entities"] = self.conn.execute(
            "SELECT COUNT(*) FROM entities"
        ).fetchone()[0]
        stats["total_relationships"] = self.conn.execute(
            "SELECT COUNT(*) FROM relationships"
        ).fetchone()[0]
        stats["unique_documents"] = self.conn.execute(
            "SELECT COUNT(DISTINCT doc_id) FROM chunks"
        ).fetchone()[0]
        return stats


def main():
    """CLI entry point."""
    parser = argparse.ArgumentParser(description="Hybrid Graph RAG System")
    parser.add_argument("files", nargs="*", help="Documents to ingest")
    parser.add_argument("--query", type=str, help="Query text")
    parser.add_argument("--stats", action="store_true", help="Show statistics")
    parser.add_argument("--db", default="hybrid_graph_rag.duckdb", help="Database path")

    args = parser.parse_args()

    rag = HybridGraphRAG(args.db)

    if args.files:
        print(f"Ingesting {len(args.files)} documents...")
        total = rag.ingest_documents(args.files)
        print(f"Created {total} chunks")

        # Compute PageRank after ingestion
        print("Computing graph metrics...")
        rag.compute_pagerank()

    if args.query:
        print(f"\nQuery: {args.query}")
        print("\nResults:")
        results = rag.query(args.query)
        for i, result in enumerate(results, 1):
            print(f"\n{i}. {result['doc_id']} (score: {result['relevance_score']:.3f})")
            print(f"   {result['text'][:100]}...")

    if args.stats:
        print("\nStatistics:")
        stats = rag.stats()
        for key, value in stats.items():
            print(f"  {key}: {value}")

    rag.conn.close()


if __name__ == "__main__":
    main()
