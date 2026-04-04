"""GraphDuck Chapter 11: Agentic Memory Patterns - MemoryAgent class"""

import duckdb
import json
import hashlib
from datetime import datetime, timedelta
from typing import List, Dict, Any

class MemoryAgent:
    """
    An agent with graph memory backed by DuckDB.
    Provides APIs for storing facts, events, and querying memory.
    """

    def __init__(self, db_path: str = ":memory:"):
        self.conn = duckdb.connect(db_path)
        self._init_schema()

    def _init_schema(self):
        """Initialize the memory graph schema."""

        # Fact nodes: semantic knowledge
        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS facts (
                id VARCHAR PRIMARY KEY,
                content TEXT,
                embedding FLOAT[384],
                confidence DOUBLE DEFAULT 0.8,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                consolidated_from VARCHAR,
                archived BOOLEAN DEFAULT false
            )
        """)

        # Event nodes: episodic knowledge
        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS events (
                id VARCHAR PRIMARY KEY,
                description TEXT,
                event_type VARCHAR,
                embedding FLOAT[384],
                observed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                significance_score DOUBLE DEFAULT 0.5,
                reviewed_for_consolidation BOOLEAN DEFAULT false,
                archived BOOLEAN DEFAULT false
            )
        """)

        # Actions: procedural memory
        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS actions (
                id VARCHAR PRIMARY KEY,
                description TEXT,
                action_type VARCHAR,
                parameters JSON,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                archived BOOLEAN DEFAULT false
            )
        """)

        # Edges: relationships between memory nodes
        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS edges (
                id VARCHAR PRIMARY KEY,
                source_id VARCHAR,
                target_id VARCHAR,
                relationship_type VARCHAR,
                weight DOUBLE DEFAULT 1.0,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                metadata JSON
            )
        """)

    def store_fact(self, content: str, confidence: float = 0.8, embedding: List[float] = None):
        """Store a semantic fact in memory."""
        fact_id = f"fact_{hashlib.md5(content.encode()).hexdigest()[:8]}"
        self.conn.execute("""
            INSERT OR REPLACE INTO facts (id, content, embedding, confidence)
            VALUES (?, ?, ?, ?)
        """, [fact_id, content, embedding, confidence])
        return fact_id

    def store_event(self, description: str, event_type: str,
                   significance: float = 0.5, embedding: List[float] = None):
        """Store an episodic event in memory."""
        event_id = f"event_{hashlib.md5(description.encode()).hexdigest()[:8]}"
        self.conn.execute("""
            INSERT INTO events (id, description, event_type, embedding, significance_score)
            VALUES (?, ?, ?, ?, ?)
        """, [event_id, description, event_type, embedding, significance])
        return event_id

    def store_action(self, description: str, action_type: str, parameters: Dict = None):
        """Store a procedural action."""
        action_id = f"action_{hashlib.md5(description.encode()).hexdigest()[:8]}"
        self.conn.execute("""
            INSERT INTO actions (id, description, action_type, parameters)
            VALUES (?, ?, ?, ?)
        """, [action_id, description, action_type, json.dumps(parameters or {})])
        return action_id

    def link(self, source_id: str, target_id: str, relationship_type: str, weight: float = 1.0):
        """Create an edge between two memory nodes."""
        edge_id = f"edge_{source_id}_{target_id}_{relationship_type}"
        self.conn.execute("""
            INSERT OR REPLACE INTO edges (id, source_id, target_id, relationship_type, weight)
            VALUES (?, ?, ?, ?, ?)
        """, [edge_id, source_id, target_id, relationship_type, weight])

    def promote_to_memory(self, event_id: str, fact_content: str, confidence: float = 0.9):
        """Consolidate an event into a persistent fact."""
        fact_id = self.store_fact(fact_content, confidence)
        self.conn.execute("""
            UPDATE events SET consolidated_from = ?, reviewed_for_consolidation = true
            WHERE id = ?
        """, [fact_id, event_id])
        return fact_id

    def recall(self, query: str, embedding: List[float] = None, max_hops: int = 2) -> Dict[str, Any]:
        """
        Retrieve memories related to the query.
        Stage 1: Vector search for relevant facts and events (or text fallback).
        Stage 2: Graph expansion to gather related nodes.
        Stage 3: Assemble context.
        """
        results = {
            "query": query,
            "facts": [],
            "events": [],
            "context": []
        }

        # Stage 1: Find relevant facts
        if embedding is not None:
            # Use actual vector similarity when embeddings are available
            facts_result = self.conn.execute("""
                SELECT id, content, confidence, created_at,
                       array_cosine_similarity(embedding, ?::FLOAT[384]) AS sim
                FROM facts
                WHERE NOT archived AND embedding IS NOT NULL
                ORDER BY sim DESC
                LIMIT 5
            """, [embedding]).fetchall()
        else:
            # Fallback: text search
            facts_result = self.conn.execute("""
                SELECT id, content, confidence, created_at, 0.5 AS sim
                FROM facts
                WHERE NOT archived
                  AND content ILIKE '%' || ? || '%'
                LIMIT 5
            """, [query]).fetchall()

        results["facts"] = [
            {"id": f[0], "content": f[1], "confidence": f[2],
             "created_at": str(f[3]), "similarity": f[4]}
            for f in facts_result
        ]

        # Stage 1b: Find relevant events
        if embedding is not None:
            events_result = self.conn.execute("""
                SELECT id, description, event_type, observed_at, significance_score,
                       array_cosine_similarity(embedding, ?::FLOAT[384]) AS sim
                FROM events
                WHERE NOT archived AND embedding IS NOT NULL
                ORDER BY sim DESC
                LIMIT 5
            """, [embedding]).fetchall()
        else:
            events_result = self.conn.execute("""
                SELECT id, description, event_type, observed_at, significance_score,
                       0.5 AS sim
                FROM events
                WHERE NOT archived
                ORDER BY significance_score DESC
                LIMIT 5
            """).fetchall()

        results["events"] = [
            {"id": e[0], "description": e[1], "type": e[2],
             "observed_at": str(e[3]), "significance": e[4], "similarity": e[5]}
            for e in events_result
        ]

        # Stage 2: Graph expansion from seed facts
        if results["facts"]:
            fact_ids = [f["id"] for f in results["facts"]]
            placeholders = ','.join(['?'] * len(fact_ids))

            expansion_result = self.conn.execute(f"""
                SELECT DISTINCT
                    e.relationship_type,
                    e.target_id,
                    f.content
                FROM edges e
                JOIN facts f ON e.target_id = f.id
                WHERE e.source_id IN ({placeholders})
                  AND f.archived = false
                LIMIT 10
            """, fact_ids).fetchall()

            results["context"] = [
                {"relation": exp[0], "target_id": exp[1], "target_content": exp[2]}
                for exp in expansion_result
            ]

        return results


# Example usage
if __name__ == "__main__":
    agent = MemoryAgent()

    # Store some facts
    fact1 = agent.store_fact("Customer 42 is a VIP", confidence=0.95)
    fact2 = agent.store_fact("VIP customers receive 20% discount", confidence=0.9)

    # Link them
    agent.link(fact1, fact2, "HasImplication")

    # Store an event
    event1 = agent.store_event(
        "Customer 42 placed order #1001",
        "order_placement",
        significance=0.7
    )

    # Link event to fact
    agent.link(event1, fact1, "InvolvesFact")

    # Consolidate
    agent.promote_to_memory(event1, "Customer 42 is a repeat high-value customer")

    # Recall
    memory = agent.recall("Customer 42 discount eligibility")
    print(json.dumps(memory, indent=2))
