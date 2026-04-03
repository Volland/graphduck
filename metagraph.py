"""
GraphDuck Metagraph: Bipartite Edge-Node Pattern in DuckDB
==========================================================
A complete metagraph implementation using DuckDB with the bipartite
edge-node pattern from Semantic Spacetime. Supports hyperedges,
meta-reasoning (edges about edges), PageRank, causal chains,
temporal snapshots, and DuckPGQ Property Graph integration.

Usage:
    mg = Metagraph("knowledge.duckdb")
    mg.add_entity("Alice", "Person", properties={"role": "researcher"})
    mg.add_entity("Bob", "Person")
    mg.add_edge("Contains", "team contains Alice", ["team"], ["Alice"])
    mg.add_meta_edge("HasProperty", "peer reviewed", source_edge_id=100, target_edge_id=100)
    results = mg.traverse("Alice", edge_types=["Contains", "LeadsTo"])
    mg.compute_pagerank(iterations=10)
"""

from __future__ import annotations

import json
from dataclasses import dataclass, field
from typing import Optional

import duckdb


# ---------------------------------------------------------------------------
# Data classes
# ---------------------------------------------------------------------------

@dataclass
class Entity:
    id: int
    label: str
    type: str
    layer: int = 1
    properties: dict = field(default_factory=dict)


@dataclass
class EdgeNode:
    id: int
    edge_type: str
    label: str
    layer: int = 0
    weight: float = 1.0
    confidence: float = 1.0
    properties: dict = field(default_factory=dict)


@dataclass
class TraversalResult:
    source: str
    edge_type: str
    edge_label: str
    target: str
    confidence: float
    depth: int = 1
    metadata: dict = field(default_factory=dict)


# ---------------------------------------------------------------------------
# Schema DDL
# ---------------------------------------------------------------------------

SCHEMA_DDL = """
CREATE TABLE IF NOT EXISTS entities (
    id          INTEGER PRIMARY KEY,
    label       VARCHAR NOT NULL,
    type        VARCHAR NOT NULL,
    layer       INTEGER DEFAULT 1,
    properties  JSON,
    learned_at  TIMESTAMP DEFAULT current_timestamp,
    expired_at  TIMESTAMP
);

CREATE TABLE IF NOT EXISTS edge_nodes (
    id          INTEGER PRIMARY KEY,
    edge_type   VARCHAR NOT NULL,
    label       VARCHAR,
    layer       INTEGER DEFAULT 0,
    weight      DOUBLE DEFAULT 1.0,
    confidence  DOUBLE DEFAULT 1.0,
    properties  JSON,
    learned_at  TIMESTAMP DEFAULT current_timestamp,
    expired_at  TIMESTAMP
);

CREATE TABLE IF NOT EXISTS connects (
    entity_id    INTEGER NOT NULL,
    edge_node_id INTEGER NOT NULL,
    role         VARCHAR DEFAULT 'source',
    position     INTEGER DEFAULT 0
);

CREATE TABLE IF NOT EXISTS binds (
    edge_node_id INTEGER NOT NULL,
    entity_id    INTEGER NOT NULL,
    role         VARCHAR DEFAULT 'target',
    position     INTEGER DEFAULT 0
);

CREATE TABLE IF NOT EXISTS meta_connects (
    source_edge_id INTEGER NOT NULL,
    edge_node_id   INTEGER NOT NULL,
    role           VARCHAR DEFAULT 'meta_source'
);

CREATE TABLE IF NOT EXISTS meta_binds (
    edge_node_id   INTEGER NOT NULL,
    target_edge_id INTEGER NOT NULL,
    role           VARCHAR DEFAULT 'meta_target'
);

CREATE SEQUENCE IF NOT EXISTS entity_seq START 1;
CREATE SEQUENCE IF NOT EXISTS edge_node_seq START 1000;
"""


# ---------------------------------------------------------------------------
# Metagraph class
# ---------------------------------------------------------------------------

class Metagraph:
    """Metagraph backed by a single DuckDB file.

    Implements the bipartite edge-node pattern:
        entity → CONNECTS → edge_node → BINDS → entity

    With meta-level extension:
        edge_node → META_CONNECTS → edge_node → META_BINDS → edge_node
    """

    def __init__(self, db_path: str = ":memory:"):
        self.db_path = db_path
        self.con = duckdb.connect(db_path)
        self._init_schema()

    def _init_schema(self):
        """Create all metagraph tables."""
        for stmt in SCHEMA_DDL.strip().split(";"):
            stmt = stmt.strip()
            if stmt:
                self.con.execute(stmt + ";")

    # -- Entity operations ---------------------------------------------------

    def add_entity(
        self,
        label: str,
        type: str,
        layer: int = 1,
        properties: Optional[dict] = None,
    ) -> int:
        """Add an entity node. Returns the entity ID."""
        eid = self.con.execute("SELECT nextval('entity_seq');").fetchone()[0]
        self.con.execute(
            """INSERT INTO entities (id, label, type, layer, properties)
               VALUES (?, ?, ?, ?, ?);""",
            [eid, label, type, layer, json.dumps(properties or {})],
        )
        return eid

    def get_entity(self, label: str) -> Optional[Entity]:
        """Find an entity by label."""
        row = self.con.execute(
            "SELECT id, label, type, layer, properties FROM entities WHERE label = ?;",
            [label],
        ).fetchone()
        if row:
            return Entity(row[0], row[1], row[2], row[3], json.loads(row[4] or "{}"))
        return None

    # -- Edge-node operations ------------------------------------------------

    def add_edge(
        self,
        edge_type: str,
        label: str,
        source_labels: list[str],
        target_labels: list[str],
        weight: float = 1.0,
        confidence: float = 1.0,
        properties: Optional[dict] = None,
    ) -> int:
        """Add an edge-node connecting sources to targets (supports hyperedges).

        Returns the edge-node ID.
        """
        enid = self.con.execute("SELECT nextval('edge_node_seq');").fetchone()[0]
        self.con.execute(
            """INSERT INTO edge_nodes (id, edge_type, label, weight, confidence, properties)
               VALUES (?, ?, ?, ?, ?, ?);""",
            [enid, edge_type, label, weight, confidence, json.dumps(properties or {})],
        )

        # Wire sources
        for pos, src_label in enumerate(source_labels):
            src = self.get_entity(src_label)
            if src:
                self.con.execute(
                    "INSERT INTO connects VALUES (?, ?, 'source', ?);",
                    [src.id, enid, pos],
                )

        # Wire targets
        for pos, tgt_label in enumerate(target_labels):
            tgt = self.get_entity(tgt_label)
            if tgt:
                self.con.execute(
                    "INSERT INTO binds VALUES (?, ?, 'target', ?);",
                    [enid, tgt.id, pos],
                )

        return enid

    def add_meta_edge(
        self,
        edge_type: str,
        label: str,
        source_edge_id: int,
        target_edge_id: int,
        confidence: float = 1.0,
        properties: Optional[dict] = None,
    ) -> int:
        """Add a meta-edge: a relationship ABOUT other relationships."""
        enid = self.con.execute("SELECT nextval('edge_node_seq');").fetchone()[0]
        self.con.execute(
            """INSERT INTO edge_nodes (id, edge_type, label, confidence, properties)
               VALUES (?, ?, ?, ?, ?);""",
            [enid, edge_type, label, confidence, json.dumps(properties or {})],
        )
        self.con.execute(
            "INSERT INTO meta_connects VALUES (?, ?, 'meta_source');",
            [source_edge_id, enid],
        )
        self.con.execute(
            "INSERT INTO meta_binds VALUES (?, ?, 'meta_target');",
            [enid, target_edge_id],
        )
        return enid

    # -- Queries -------------------------------------------------------------

    def traverse(
        self,
        entity_label: str,
        edge_types: Optional[list[str]] = None,
        direction: str = "outgoing",
    ) -> list[TraversalResult]:
        """Traverse from an entity through edge-nodes to connected entities."""
        type_filter = ""
        params: list = [entity_label]
        if edge_types:
            placeholders = ", ".join(["?" for _ in edge_types])
            type_filter = f"AND en.edge_type IN ({placeholders})"
            params.extend(edge_types)

        if direction == "outgoing":
            query = f"""
                SELECT src.label, en.edge_type, en.label, tgt.label, en.confidence
                FROM entities src
                JOIN connects c ON c.entity_id = src.id
                JOIN edge_nodes en ON en.id = c.edge_node_id
                JOIN binds b ON b.edge_node_id = en.id
                JOIN entities tgt ON tgt.id = b.entity_id
                WHERE src.label = ? {type_filter};
            """
        else:
            query = f"""
                SELECT src.label, en.edge_type, en.label, tgt.label, en.confidence
                FROM entities tgt
                JOIN binds b ON b.entity_id = tgt.id
                JOIN edge_nodes en ON en.id = b.edge_node_id
                JOIN connects c ON c.edge_node_id = en.id
                JOIN entities src ON src.id = c.entity_id
                WHERE tgt.label = ? {type_filter};
            """

        results = []
        for row in self.con.execute(query, params).fetchall():
            results.append(TraversalResult(
                source=row[0], edge_type=row[1], edge_label=row[2],
                target=row[3], confidence=row[4],
            ))
        return results

    def get_meta_annotations(self, edge_node_id: Optional[int] = None) -> list[dict]:
        """Get meta-annotations on edge-nodes."""
        where = "WHERE mc.source_edge_id = ?" if edge_node_id else ""
        params = [edge_node_id] if edge_node_id else []

        rows = self.con.execute(f"""
            SELECT
                base.id, base.edge_type, base.label,
                meta.id, meta.edge_type, meta.label, meta.properties
            FROM edge_nodes base
            JOIN meta_connects mc ON mc.source_edge_id = base.id
            JOIN edge_nodes meta ON meta.id = mc.edge_node_id
            {where};
        """, params).fetchall()

        return [
            {
                "base_id": r[0], "base_type": r[1], "base_label": r[2],
                "meta_id": r[3], "meta_type": r[4], "meta_label": r[5],
                "meta_properties": json.loads(r[6] or "{}"),
            }
            for r in rows
        ]

    def causal_chain(
        self, target_label: str, max_depth: int = 3
    ) -> list[TraversalResult]:
        """Trace causal chains leading to a target entity."""
        rows = self.con.execute("""
            WITH RECURSIVE chain AS (
                SELECT src.id, src.label, src.type,
                       en.edge_type, en.label AS via, en.confidence, 1 AS depth
                FROM entities tgt
                JOIN binds b ON b.entity_id = tgt.id
                JOIN edge_nodes en ON en.id = b.edge_node_id
                JOIN connects c ON c.edge_node_id = en.id
                JOIN entities src ON src.id = c.entity_id
                WHERE tgt.label = ?
                  AND en.edge_type IN ('LeadsTo', 'Causes', 'BecauseOf')

                UNION ALL

                SELECT src2.id, src2.label, src2.type,
                       en2.edge_type, en2.label, en2.confidence, cc.depth + 1
                FROM chain cc
                JOIN binds b2 ON b2.entity_id = cc.id
                JOIN edge_nodes en2 ON en2.id = b2.edge_node_id
                JOIN connects c2 ON c2.edge_node_id = en2.id
                JOIN entities src2 ON src2.id = c2.entity_id
                WHERE en2.edge_type IN ('LeadsTo', 'Causes', 'Contains', 'HasProperty')
                  AND cc.depth < ?
                  AND src2.id != cc.id
            )
            SELECT DISTINCT depth, label, type, edge_type, via, confidence
            FROM chain ORDER BY depth, label;
        """, [target_label, max_depth]).fetchall()

        return [
            TraversalResult(
                source=r[1], edge_type=r[3], edge_label=r[4],
                target=target_label, confidence=r[5], depth=r[0],
            )
            for r in rows
        ]

    def compute_pagerank(self, iterations: int = 10, damping: float = 0.85) -> list[tuple[str, float]]:
        """Compute PageRank over the flattened metagraph."""
        self.con.execute("""
            CREATE OR REPLACE VIEW flat_edges AS
            SELECT c.entity_id AS src, b.entity_id AS dst
            FROM connects c
            JOIN binds b ON b.edge_node_id = c.edge_node_id
            WHERE c.entity_id != b.entity_id;
        """)

        n = self.con.execute("SELECT COUNT(*) FROM entities;").fetchone()[0]
        self.con.execute(f"""
            CREATE OR REPLACE TABLE pagerank AS
            SELECT id, label, {1.0 / n} AS rank FROM entities;
        """)

        for _ in range(iterations):
            self.con.execute(f"""
                CREATE OR REPLACE TABLE pagerank AS
                WITH out_degree AS (
                    SELECT src, COUNT(*) AS degree FROM flat_edges GROUP BY src
                ),
                contributions AS (
                    SELECT fe.dst AS id, SUM(pr.rank / od.degree) AS incoming
                    FROM flat_edges fe
                    JOIN pagerank pr ON pr.id = fe.src
                    JOIN out_degree od ON od.src = fe.src
                    GROUP BY fe.dst
                )
                SELECT e.id, e.label,
                    {(1 - damping) / n} + {damping} * COALESCE(c.incoming, 0) AS rank
                FROM entities e
                LEFT JOIN contributions c ON c.id = e.id;
            """)

        rows = self.con.execute(
            "SELECT label, rank FROM pagerank ORDER BY rank DESC;"
        ).fetchall()
        return [(r[0], r[1]) for r in rows]

    def temporal_snapshot(self, before_date: str) -> list[dict]:
        """Get the metagraph state before a given date."""
        rows = self.con.execute("""
            SELECT e.label, e.type, en.edge_type, en.label, en.learned_at
            FROM entities e
            JOIN connects c ON c.entity_id = e.id
            JOIN edge_nodes en ON en.id = c.edge_node_id
            WHERE en.learned_at < ?
              AND (en.expired_at IS NULL OR en.expired_at > ?)
            ORDER BY en.learned_at;
        """, [before_date, before_date]).fetchall()

        return [
            {"entity": r[0], "type": r[1], "edge_type": r[2],
             "edge_label": r[3], "learned_at": str(r[4])}
            for r in rows
        ]

    def degree_centrality(self) -> list[dict]:
        """Compute degree centrality for all entities."""
        rows = self.con.execute("""
            SELECT e.label, e.type,
                COUNT(DISTINCT c.edge_node_id) AS outgoing,
                COUNT(DISTINCT b.edge_node_id) AS incoming,
                COUNT(DISTINCT c.edge_node_id) + COUNT(DISTINCT b.edge_node_id) AS total
            FROM entities e
            LEFT JOIN connects c ON c.entity_id = e.id
            LEFT JOIN binds b ON b.entity_id = e.id
            GROUP BY e.id, e.label, e.type
            ORDER BY total DESC;
        """).fetchall()

        return [
            {"label": r[0], "type": r[1], "outgoing": r[2],
             "incoming": r[3], "total": r[4]}
            for r in rows
        ]

    def stats(self) -> dict:
        """Return metagraph statistics."""
        row = self.con.execute("""
            SELECT
                (SELECT COUNT(*) FROM entities),
                (SELECT COUNT(*) FROM edge_nodes),
                (SELECT COUNT(*) FROM connects),
                (SELECT COUNT(*) FROM binds),
                (SELECT COUNT(*) FROM meta_connects),
                (SELECT COUNT(*) FROM meta_binds);
        """).fetchone()

        type_dist = self.con.execute("""
            SELECT edge_type, COUNT(*), ROUND(AVG(confidence), 2)
            FROM edge_nodes GROUP BY edge_type ORDER BY COUNT(*) DESC;
        """).fetchall()

        return {
            "entities": row[0],
            "edge_nodes": row[1],
            "connects": row[2],
            "binds": row[3],
            "meta_connects": row[4],
            "meta_binds": row[5],
            "edge_types": {r[0]: {"count": r[1], "avg_confidence": r[2]} for r in type_dist},
        }

    # -- DuckPGQ integration -------------------------------------------------

    def create_property_graph(self, name: str = "metagraph"):
        """Create a DuckPGQ Property Graph over the metagraph tables.

        Requires: INSTALL duckpgq FROM community; LOAD duckpgq;
        """
        self.con.execute(f"""
            CREATE PROPERTY GRAPH {name}
            VERTEX TABLES (
                entities    LABEL entity,
                edge_nodes  LABEL edge_node
            )
            EDGE TABLES (
                connects
                    SOURCE KEY (entity_id)      REFERENCES entities (id)
                    DESTINATION KEY (edge_node_id) REFERENCES edge_nodes (id)
                    LABEL connects_to,
                binds
                    SOURCE KEY (edge_node_id)   REFERENCES edge_nodes (id)
                    DESTINATION KEY (entity_id)    REFERENCES entities (id)
                    LABEL binds_to,
                meta_connects
                    SOURCE KEY (source_edge_id) REFERENCES edge_nodes (id)
                    DESTINATION KEY (edge_node_id) REFERENCES edge_nodes (id)
                    LABEL meta_connects_to,
                meta_binds
                    SOURCE KEY (edge_node_id)   REFERENCES edge_nodes (id)
                    DESTINATION KEY (target_edge_id) REFERENCES edge_nodes (id)
                    LABEL meta_binds_to
            );
        """)

    def pgq_traverse(self, entity_label: str, edge_type: str, graph_name: str = "metagraph"):
        """Traverse using DuckPGQ GRAPH_TABLE pattern matching.

        Requires DuckPGQ extension and a created Property Graph.
        """
        return self.con.execute(f"""
            FROM GRAPH_TABLE ({graph_name}
                MATCH (src:entity)-[c:connects_to]->(en:edge_node)
                                  -[b:binds_to]->(tgt:entity)
                WHERE src.label = ? AND en.edge_type = ?
                COLUMNS (src.label AS source, en.label AS via, tgt.label AS target,
                         en.confidence)
            );
        """, [entity_label, edge_type]).fetchall()

    def pgq_meta_query(self, graph_name: str = "metagraph"):
        """Query meta-annotations using DuckPGQ pattern matching."""
        return self.con.execute(f"""
            FROM GRAPH_TABLE ({graph_name}
                MATCH (base:edge_node)-[:meta_connects_to]->(meta:edge_node)
                                      -[:meta_binds_to]->(target:edge_node)
                COLUMNS (base.label AS base_edge,
                         meta.label AS annotation,
                         target.label AS annotated_edge)
            );
        """).fetchall()


# ---------------------------------------------------------------------------
# CLI demo
# ---------------------------------------------------------------------------

if __name__ == "__main__":
    mg = Metagraph()

    # Build a research collaboration metagraph
    alice = mg.add_entity("Alice", "Person", properties={"role": "researcher"})
    bob = mg.add_entity("Bob", "Person", properties={"role": "engineer"})
    carol = mg.add_entity("Carol", "Person", properties={"role": "manager"})
    graphrag = mg.add_entity("GraphRAG", "Concept", properties={"domain": "AI"})
    duckdb_concept = mg.add_entity("DuckDB", "Concept", properties={"domain": "databases"})
    metagraphs = mg.add_entity("Metagraphs", "Concept", properties={"domain": "graph_theory"})
    paper = mg.add_entity("Paper Published", "Event", layer=3)
    hybrid = mg.add_entity("Hybrid RAG wins", "Fact", layer=2)

    # Add edges (including a hyperedge)
    contains1 = mg.add_edge("Contains", "paper contains GraphRAG", ["Paper Published"], ["GraphRAG"])
    contains2 = mg.add_edge("Contains", "paper contains DuckDB", ["Paper Published"], ["DuckDB"])
    similar = mg.add_edge("Similar", "GraphRAG ~ Metagraphs", ["GraphRAG"], ["Metagraphs"], weight=0.87, confidence=0.95)
    leads = mg.add_edge("LeadsTo", "research → publication", ["Alice"], ["Paper Published"], confidence=0.85)
    expertise = mg.add_edge("HasProperty", "Alice expertise", ["Alice"], ["GraphRAG"], confidence=0.95)

    # Hyperedge: 3 participants cause 1 outcome
    causes = mg.add_edge("Causes", "collaboration → innovation", ["Alice", "Bob", "Carol"], ["Hybrid RAG wins"], confidence=0.8)

    # Meta-edge: annotate the Similar edge
    meta_annotation = mg.add_meta_edge(
        "HasProperty", "peer-review annotation",
        source_edge_id=similar, target_edge_id=similar,
        properties={"property": "peer_reviewed", "value": "true"},
    )

    # --- Query ---
    print("=" * 60)
    print("Traversal: Paper Published → Contains")
    print("=" * 60)
    for r in mg.traverse("Paper Published", ["Contains"]):
        print(f"  {r.source} --[{r.edge_type}]--> {r.target} (conf={r.confidence})")

    print()
    print("=" * 60)
    print("Hyperedge: Who caused 'Hybrid RAG wins'?")
    print("=" * 60)
    for r in mg.traverse("Hybrid RAG wins", ["Causes"], direction="incoming"):
        print(f"  {r.source} --[{r.edge_type}]--> {r.target}")

    print()
    print("=" * 60)
    print("Meta-annotations")
    print("=" * 60)
    for ann in mg.get_meta_annotations():
        print(f"  Base: {ann['base_type']}: {ann['base_label']}")
        print(f"    ↳ Meta: {ann['meta_type']}: {ann['meta_label']}")
        print(f"      {ann['meta_properties']}")

    print()
    print("=" * 60)
    print("Causal chain → Paper Published")
    print("=" * 60)
    for r in mg.causal_chain("Paper Published"):
        print(f"  Depth {r.depth}: {r.source} via [{r.edge_type}] '{r.edge_label}' conf={r.confidence}")

    print()
    print("=" * 60)
    print("PageRank (10 iterations)")
    print("=" * 60)
    for label, rank in mg.compute_pagerank(iterations=10):
        print(f"  {label:25s} rank={rank:.6f}")

    print()
    print("=" * 60)
    print("Degree centrality")
    print("=" * 60)
    for d in mg.degree_centrality():
        print(f"  {d['label']:25s} out={d['outgoing']} in={d['incoming']} total={d['total']}")

    print()
    print("=" * 60)
    print("Statistics")
    print("=" * 60)
    s = mg.stats()
    print(f"  Entities:      {s['entities']}")
    print(f"  Edge-nodes:    {s['edge_nodes']}")
    print(f"  Connects:      {s['connects']}")
    print(f"  Binds:         {s['binds']}")
    print(f"  Meta-connects: {s['meta_connects']}")
    print(f"  Meta-binds:    {s['meta_binds']}")
    print(f"  Edge types:    {s['edge_types']}")
