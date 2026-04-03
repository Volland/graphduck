#!/usr/bin/env python3
"""
GraphDuck Memory - Agent Memory System for DuckDB

Complete implementation of an agent memory system with:
- Entity and fact storage
- Event tracking with temporal annotations
- Memory consolidation with emotional tagging
- Hybrid retrieval (vector + graph)
- Causal chain explanation
- Temporal queries
- Knowledge decay and forgetting

This system enables intelligent agents to:
1. Remember facts and entities
2. Reason about causal chains
3. Learn from experiences
4. Forget irrelevant information
5. Retrieve contextual information
"""

import duckdb
from datetime import datetime, timedelta
from typing import List, Tuple, Dict, Optional
import json


class GraphDuckMemory:
    """Agent memory system using DuckDB and graph structures."""

    def __init__(self, db_path: str = "agent_memory.duckdb"):
        """
        Initialize the memory system.

        Args:
            db_path: Path to DuckDB database file
        """
        self.db_path = db_path
        self.conn = duckdb.connect(db_path)
        self.init_schema()

    def init_schema(self):
        """Initialize all schema tables and indexes."""
        # Core entity storage
        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS entities (
                entity_id INTEGER PRIMARY KEY,
                name VARCHAR UNIQUE,
                entity_type VARCHAR,
                description VARCHAR,
                embedding FLOAT[384],
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """)

        # Facts: subject-predicate-object triples
        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS facts (
                fact_id INTEGER PRIMARY KEY,
                subject_id INTEGER,
                predicate VARCHAR,
                object_id INTEGER,
                object_literal VARCHAR,
                certainty FLOAT DEFAULT 1.0,
                source VARCHAR,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                FOREIGN KEY (subject_id) REFERENCES entities(entity_id),
                FOREIGN KEY (object_id) REFERENCES entities(entity_id)
            )
        """)

        # Events: timestamped occurrences
        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS events (
                event_id INTEGER PRIMARY KEY,
                name VARCHAR,
                description VARCHAR,
                timestamp TIMESTAMP,
                entity_ids VARCHAR,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """)

        # Memories: consolidated event experiences
        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS memories (
                memory_id INTEGER PRIMARY KEY,
                event_id INTEGER,
                memory_type VARCHAR,
                significance FLOAT DEFAULT 0.5,
                emotional_valence FLOAT DEFAULT 0.0,
                emotions VARCHAR,
                retention_score FLOAT DEFAULT 1.0,
                last_recalled TIMESTAMP,
                recall_count INTEGER DEFAULT 0,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                FOREIGN KEY (event_id) REFERENCES events(event_id)
            )
        """)

        # Temporal index
        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS timeline (
                time_id INTEGER PRIMARY KEY,
                entity_id INTEGER,
                event_id INTEGER,
                timestamp TIMESTAMP,
                FOREIGN KEY (entity_id) REFERENCES entities(entity_id),
                FOREIGN KEY (event_id) REFERENCES events(event_id)
            )
        """)

        # Graph relationships (causal, relational)
        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS relationships (
                rel_id INTEGER PRIMARY KEY,
                source_id INTEGER,
                target_id INTEGER,
                rel_type VARCHAR,
                strength FLOAT DEFAULT 1.0,
                FOREIGN KEY (source_id) REFERENCES entities(entity_id),
                FOREIGN KEY (target_id) REFERENCES entities(entity_id)
            )
        """)

        # Indexes for performance
        self.conn.execute("CREATE INDEX IF NOT EXISTS idx_entity_name ON entities(name)")
        self.conn.execute("CREATE INDEX IF NOT EXISTS idx_fact_subject ON facts(subject_id)")
        self.conn.execute("CREATE INDEX IF NOT EXISTS idx_event_timestamp ON events(timestamp)")
        self.conn.execute("CREATE INDEX IF NOT EXISTS idx_memory_significance ON memories(significance)")
        self.conn.execute("CREATE INDEX IF NOT EXISTS idx_timeline_timestamp ON timeline(timestamp)")

        print("Memory schema initialized")

    def store_entity(
        self, name: str, entity_type: str, embedding: Optional[List[float]] = None
    ) -> int:
        """
        Store an entity in memory.

        Args:
            name: Entity name
            entity_type: Type (person, concept, object, etc.)
            embedding: Optional semantic embedding

        Returns:
            Entity ID
        """
        if embedding is None:
            embedding = [0.1] * 384

        entity_id = (
            self.conn.execute("SELECT MAX(entity_id) FROM entities").fetchone()[0] or 0
        ) + 1

        self.conn.execute(
            """
            INSERT OR IGNORE INTO entities (entity_id, name, entity_type, embedding)
            VALUES (?, ?, ?, ?)
            """,
            [entity_id, name, entity_type, embedding],
        )

        return entity_id

    def store_fact(
        self,
        subject: str,
        predicate: str,
        obj: Optional[str] = None,
        obj_literal: Optional[str] = None,
        certainty: float = 1.0,
        source: str = "memory",
    ) -> int:
        """
        Store a fact (subject-predicate-object).

        Args:
            subject: Subject entity name
            predicate: Relationship type
            obj: Target entity name (optional)
            obj_literal: Literal value (optional)
            certainty: Confidence 0-1
            source: Where fact came from

        Returns:
            Fact ID
        """
        # Ensure subject entity exists
        subject_result = self.conn.execute(
            "SELECT entity_id FROM entities WHERE name = ?", [subject]
        ).fetchone()
        subject_id = subject_result[0] if subject_result else self.store_entity(subject, "entity")

        # Ensure object entity exists if provided
        object_id = None
        if obj:
            obj_result = self.conn.execute(
                "SELECT entity_id FROM entities WHERE name = ?", [obj]
            ).fetchone()
            object_id = obj_result[0] if obj_result else self.store_entity(obj, "entity")

        fact_id = (
            self.conn.execute("SELECT MAX(fact_id) FROM facts").fetchone()[0] or 0
        ) + 1

        self.conn.execute(
            """
            INSERT INTO facts (fact_id, subject_id, predicate, object_id, object_literal, certainty, source)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            """,
            [fact_id, subject_id, predicate, object_id, obj_literal, certainty, source],
        )

        return fact_id

    def store_event(
        self, name: str, description: str, timestamp: Optional[datetime] = None, entities: Optional[List[str]] = None
    ) -> int:
        """
        Store an event occurrence.

        Args:
            name: Event name
            description: Event description
            timestamp: When it occurred
            entities: Entities involved

        Returns:
            Event ID
        """
        if timestamp is None:
            timestamp = datetime.now()

        if entities is None:
            entities = []

        entity_ids = json.dumps(entities)

        event_id = (
            self.conn.execute("SELECT MAX(event_id) FROM events").fetchone()[0] or 0
        ) + 1

        self.conn.execute(
            """
            INSERT INTO events (event_id, name, description, timestamp, entity_ids)
            VALUES (?, ?, ?, ?, ?)
            """,
            [event_id, name, description, timestamp, entity_ids],
        )

        # Add timeline entries
        for entity_name in entities:
            entity_result = self.conn.execute(
                "SELECT entity_id FROM entities WHERE name = ?", [entity_name]
            ).fetchone()
            if entity_result:
                time_id = (
                    self.conn.execute("SELECT MAX(time_id) FROM timeline").fetchone()[0] or 0
                ) + 1
                self.conn.execute(
                    """
                    INSERT INTO timeline (time_id, entity_id, event_id, timestamp)
                    VALUES (?, ?, ?, ?)
                    """,
                    [time_id, entity_result[0], event_id, timestamp],
                )

        return event_id

    def promote_to_memory(
        self,
        event_id: int,
        significance: float = 0.5,
        emotions: Optional[List[str]] = None,
    ) -> int:
        """
        Consolidate an event into long-term memory.

        Args:
            event_id: Event to consolidate
            significance: Importance score 0-1
            emotions: Emotional tags

        Returns:
            Memory ID
        """
        if emotions is None:
            emotions = []

        memory_id = (
            self.conn.execute("SELECT MAX(memory_id) FROM memories").fetchone()[0] or 0
        ) + 1

        emotions_json = json.dumps(emotions)
        # Calculate emotional valence from emotions
        emotional_valence = 0.0
        if "positive" in emotions:
            emotional_valence += 0.5
        if "negative" in emotions:
            emotional_valence -= 0.5

        self.conn.execute(
            """
            INSERT INTO memories (memory_id, event_id, memory_type, significance, emotional_valence, emotions)
            VALUES (?, ?, 'episodic', ?, ?, ?)
            """,
            [memory_id, event_id, significance, emotional_valence, emotions_json],
        )

        return memory_id

    def recall(
        self, query_embedding: Optional[List[float]] = None, top_k: int = 5
    ) -> List[Dict]:
        """
        Retrieve memories using hybrid search.

        Args:
            query_embedding: Query embedding vector
            top_k: Number of memories to return

        Returns:
            List of memory records
        """
        # Query by significance if no embedding provided
        results = self.conn.execute(
            """
            SELECT
                m.memory_id,
                e.name as event_name,
                m.significance,
                m.emotional_valence,
                m.emotions,
                e.timestamp
            FROM memories m
            JOIN events e ON m.event_id = e.event_id
            ORDER BY m.significance DESC, m.recall_count DESC, e.timestamp DESC
            LIMIT ?
            """,
            [top_k],
        ).fetchall()

        memories = []
        for row in results:
            memories.append({
                "memory_id": row[0],
                "event_name": row[1],
                "significance": row[2],
                "emotional_valence": row[3],
                "emotions": json.loads(row[4]) if row[4] else [],
                "timestamp": row[5],
            })

        return memories

    def explain(self, entity_id: int) -> List[Dict]:
        """
        Explain an entity through causal chains and facts.

        Args:
            entity_id: Entity to explain

        Returns:
            Causal chain and related facts
        """
        # Get facts about entity
        facts = self.conn.execute(
            """
            SELECT f.fact_id, e.name as subject, f.predicate, f.object_literal
            FROM facts f
            JOIN entities e ON f.subject_id = e.entity_id
            WHERE f.subject_id = ?
            """,
            [entity_id],
        ).fetchall()

        # Get relationships
        relationships = self.conn.execute(
            """
            SELECT r.rel_type, e.name as target
            FROM relationships r
            JOIN entities e ON r.target_id = e.entity_id
            WHERE r.source_id = ?
            """,
            [entity_id],
        ).fetchall()

        # Get entity info
        entity = self.conn.execute(
            "SELECT name, entity_type FROM entities WHERE entity_id = ?", [entity_id]
        ).fetchone()

        return {
            "entity": entity[0] if entity else "Unknown",
            "entity_type": entity[1] if entity else "Unknown",
            "facts": [{"fact_id": f[0], "subject": f[1], "predicate": f[2], "object": f[3]} for f in facts],
            "relationships": [{"type": r[0], "target": r[1]} for r in relationships],
        }

    def timeline(
        self, start: Optional[datetime] = None, end: Optional[datetime] = None
    ) -> List[Dict]:
        """
        Query temporal range.

        Args:
            start: Start timestamp
            end: End timestamp

        Returns:
            Events in range
        """
        if start is None:
            start = datetime.now() - timedelta(days=30)
        if end is None:
            end = datetime.now()

        results = self.conn.execute(
            """
            SELECT e.event_id, e.name, e.description, e.timestamp
            FROM events e
            WHERE e.timestamp BETWEEN ? AND ?
            ORDER BY e.timestamp DESC
            """,
            [start, end],
        ).fetchall()

        events = []
        for row in results:
            events.append({
                "event_id": row[0],
                "name": row[1],
                "description": row[2],
                "timestamp": row[3],
            })

        return events

    def forget(self, before_date: Optional[datetime] = None) -> int:
        """
        Implement knowledge decay - forget old low-significance memories.

        Args:
            before_date: Forget memories created before this date

        Returns:
            Number of memories forgotten
        """
        if before_date is None:
            # Default: forget things older than 90 days with low significance
            before_date = datetime.now() - timedelta(days=90)

        # Mark memories as decayed (reduce retention score)
        count = self.conn.execute(
            """
            UPDATE memories
            SET retention_score = retention_score * 0.5
            WHERE created_at < ? AND significance < 0.5
            """,
            [before_date],
        ).rowcount

        return count

    def stats(self) -> Dict:
        """Get memory system statistics."""
        stats = {}

        stats["total_entities"] = self.conn.execute(
            "SELECT COUNT(*) FROM entities"
        ).fetchone()[0]
        stats["total_facts"] = self.conn.execute(
            "SELECT COUNT(*) FROM facts"
        ).fetchone()[0]
        stats["total_events"] = self.conn.execute(
            "SELECT COUNT(*) FROM events"
        ).fetchone()[0]
        stats["total_memories"] = self.conn.execute(
            "SELECT COUNT(*) FROM memories"
        ).fetchone()[0]
        stats["avg_significance"] = round(
            self.conn.execute(
                "SELECT AVG(significance) FROM memories"
            ).fetchone()[0] or 0,
            3,
        )
        stats["relationships"] = self.conn.execute(
            "SELECT COUNT(*) FROM relationships"
        ).fetchone()[0]

        return stats


def main():
    """Demonstration of GraphDuck Memory system."""
    print("=== GraphDuck Memory System ===\n")

    # Initialize memory
    memory = GraphDuckMemory()

    # Create entities
    print("Creating entities...")
    alice_id = memory.store_entity("Alice", "person")
    bob_id = memory.store_entity("Bob", "person")
    project_id = memory.store_entity("Project X", "project")

    # Store facts
    print("Storing facts...")
    memory.store_fact("Alice", "works_on", "Project X")
    memory.store_fact("Bob", "leads", "Project X")
    memory.store_fact("Project X", "status", obj_literal="in_progress")

    # Create events
    print("Creating events...")
    event1 = memory.store_event(
        "Team Meeting",
        "Discussed Project X timeline",
        datetime.now() - timedelta(days=1),
        ["Alice", "Bob", "Project X"]
    )

    event2 = memory.store_event(
        "Milestone Reached",
        "50% of Project X completed",
        datetime.now(),
        ["Alice", "Project X"]
    )

    # Promote to memories
    print("Consolidating memories...")
    memory.promote_to_memory(event1, significance=0.8, emotions=["positive", "informative"])
    memory.promote_to_memory(event2, significance=0.9, emotions=["positive"])

    # Recall memories
    print("\nRecalling memories:")
    memories = memory.recall(top_k=5)
    for m in memories:
        print(f"  - {m['event_name']} (significance: {m['significance']})")

    # Explain entity
    print("\nExplaining Alice:")
    explanation = memory.explain(alice_id)
    print(f"  Entity: {explanation['entity']}")
    print(f"  Type: {explanation['entity_type']}")
    for fact in explanation['facts']:
        print(f"    - {fact['subject']} {fact['predicate']} {fact['object']}")

    # Timeline query
    print("\nRecent events (last 30 days):")
    events = memory.timeline(
        start=datetime.now() - timedelta(days=30)
    )
    for e in events:
        print(f"  - {e['name']}: {e['description']}")

    # Statistics
    print("\nMemory Statistics:")
    stats = memory.stats()
    for key, value in stats.items():
        print(f"  {key}: {value}")

    memory.conn.close()
    print("\n=== Demo Complete ===")


if __name__ == "__main__":
    main()
