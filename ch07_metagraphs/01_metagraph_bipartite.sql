-- GraphDuck Chapter 7: Metagraphs — Graphs About Graphs
-- Note: DuckPGQ examples require the DuckPGQ extension: INSTALL duckpgq FROM community; LOAD duckpgq;

-- ====================================================================
-- SECTION: Named Graphs - The Simplest Path to Nested Structure
-- Nodes gain a location column that indicates which graph they belong to
-- ====================================================================

CREATE TABLE nodes_named (
    id       INTEGER PRIMARY KEY,
    label    VARCHAR NOT NULL,
    location INTEGER REFERENCES nodes_named(id)  -- NULL = main graph
);

CREATE TABLE edges_named (
    id     INTEGER PRIMARY KEY,
    label  VARCHAR NOT NULL,
    source INTEGER NOT NULL REFERENCES nodes_named(id),
    target INTEGER NOT NULL REFERENCES nodes_named(id)
);


-- ====================================================================
-- SECTION: Directed Metagraph - Model 1: Edges Connect Nodesets
-- ====================================================================

CREATE TABLE nodes_mg1 (
    id    INTEGER PRIMARY KEY,
    label VARCHAR NOT NULL
);

CREATE TABLE nodesets_mg1 (
    id INTEGER PRIMARY KEY
);

CREATE TABLE nodeset_members_mg1 (
    nodeset_id INTEGER NOT NULL REFERENCES nodesets_mg1(id),
    node_id    INTEGER NOT NULL REFERENCES nodes_mg1(id)
);

CREATE TABLE edges_mg1 (
    id         INTEGER PRIMARY KEY,
    label      VARCHAR NOT NULL,
    source_set INTEGER NOT NULL REFERENCES nodesets_mg1(id),
    target_set INTEGER NOT NULL REFERENCES nodesets_mg1(id)
);


-- ====================================================================
-- SECTION: Full Metagraph - Model 3: Edges as Nodes with Subgraphs
-- Most general form with unified element set including both node and edge IDs
-- ====================================================================

CREATE TABLE elements (
    id    INTEGER PRIMARY KEY,
    label VARCHAR NOT NULL,
    kind  VARCHAR NOT NULL  -- 'node' or 'edge'
);

CREATE TABLE element_sets (
    id INTEGER PRIMARY KEY
);

CREATE TABLE element_set_members (
    set_id     INTEGER NOT NULL REFERENCES element_sets(id),
    element_id INTEGER NOT NULL REFERENCES elements(id)
);

CREATE TABLE meta_edges (
    id         INTEGER PRIMARY KEY,
    label      VARCHAR NOT NULL,
    source_set INTEGER NOT NULL REFERENCES element_sets(id),
    target_set INTEGER NOT NULL REFERENCES element_sets(id),
    graph_set  INTEGER REFERENCES element_sets(id)  -- optional subgraph
);


-- ====================================================================
-- SECTION: The Bipartite Edge-Node Pattern
-- Six tables: entities, edge_nodes, connects, binds, meta_connects, meta_binds
-- ====================================================================

-- ==============================================
-- ENTITY NODES: the "things" in our graph
-- ==============================================
CREATE TABLE entities (
    id          INTEGER PRIMARY KEY,
    label       VARCHAR NOT NULL,
    type        VARCHAR NOT NULL,    -- Person, Concept, Event, Fact, Time
    layer       INTEGER DEFAULT 1,   -- 1=entity, 2=fact, 3=event, 4=memory
    properties  JSON,
    learned_at  TIMESTAMP DEFAULT current_timestamp,
    expired_at  TIMESTAMP
);

-- ==============================================
-- EDGE NODES: relationships promoted to nodes
-- Four fundamental types from Semantic Spacetime
-- ==============================================
CREATE TABLE edge_nodes (
    id          INTEGER PRIMARY KEY,
    edge_type   VARCHAR NOT NULL,   -- Similar, Contains, HasProperty, LeadsTo,
                                    -- Causes, Prevents, BecauseOf,
                                    -- Before, After, During, ValidFrom, ValidTo
    label       VARCHAR,
    layer       INTEGER DEFAULT 0,  -- 0 = structural edge-node
    weight      DOUBLE DEFAULT 1.0,
    confidence  DOUBLE DEFAULT 1.0,
    properties  JSON,
    learned_at  TIMESTAMP DEFAULT current_timestamp,
    expired_at  TIMESTAMP
);

-- ==============================================
-- CONNECTS: entities → edge-nodes (source side)
-- ==============================================
CREATE TABLE connects (
    entity_id    INTEGER NOT NULL REFERENCES entities(id),
    edge_node_id INTEGER NOT NULL REFERENCES edge_nodes(id),
    role         VARCHAR DEFAULT 'source',
    position     INTEGER DEFAULT 0
);

-- ==============================================
-- BINDS: edge-nodes → entities (target side)
-- ==============================================
CREATE TABLE binds (
    edge_node_id INTEGER NOT NULL REFERENCES edge_nodes(id),
    entity_id    INTEGER NOT NULL REFERENCES entities(id),
    role         VARCHAR DEFAULT 'target',
    position     INTEGER DEFAULT 0
);

-- ==============================================
-- META-EDGES: edge-nodes connecting TO edge-nodes
-- This is what makes it a META-graph
-- ==============================================
CREATE TABLE meta_connects (
    source_edge_id INTEGER NOT NULL REFERENCES edge_nodes(id),
    edge_node_id   INTEGER NOT NULL REFERENCES edge_nodes(id),
    role           VARCHAR DEFAULT 'meta_source'
);

CREATE TABLE meta_binds (
    edge_node_id   INTEGER NOT NULL REFERENCES edge_nodes(id),
    target_edge_id INTEGER NOT NULL REFERENCES edge_nodes(id),
    role           VARCHAR DEFAULT 'meta_target'
);


-- ====================================================================
-- SECTION: Wiring the Metagraph - A Complete Example
-- Research collaboration metagraph
-- ====================================================================

-- Entities
INSERT INTO entities VALUES
    (1,  'Alice',           'Person',  1, '{"role":"researcher"}',      '2024-01-15', NULL),
    (2,  'Bob',             'Person',  1, '{"role":"engineer"}',        '2024-01-15', NULL),
    (3,  'Carol',           'Person',  1, '{"role":"manager"}',         '2024-02-01', NULL),
    (4,  'GraphRAG',        'Concept', 1, '{"domain":"AI"}',            '2024-03-01', NULL),
    (5,  'DuckDB',          'Concept', 1, '{"domain":"databases"}',     '2024-01-01', NULL),
    (6,  'Metagraphs',      'Concept', 1, '{"domain":"graph_theory"}',  '2024-02-15', NULL),
    (7,  'Paper Published', 'Event',   3, '{"venue":"SIGMOD"}',         '2024-06-01', NULL),
    (8,  'Sprint Planning', 'Event',   3, '{"sprint":42}',              '2024-03-15', NULL),
    (9,  'Hybrid RAG wins', 'Fact',    2, '{"source":"paper"}',         '2024-06-01', NULL);

-- Edge-nodes: relationships as first-class citizens
INSERT INTO edge_nodes VALUES
    -- Contains edges
    (100, 'Contains',    'paper contains GraphRAG',    0, 1.0, 1.0,
     '{"containment":"topical"}',       '2024-06-01', NULL),
    (101, 'Contains',    'paper contains DuckDB',      0, 1.0, 1.0,
     '{"containment":"topical"}',       '2024-06-01', NULL),
    -- Similar edge
    (200, 'Similar',     'GraphRAG ~ Metagraphs',      0, 0.87, 0.95,
     '{"method":"cosine"}',             '2024-03-01', NULL),
    -- LeadsTo edges
    (300, 'LeadsTo',     'research → publication',     0, 1.0, 0.85,
     '{"mechanism":"research_output"}', '2024-05-01', NULL),
    -- HasProperty edges
    (400, 'HasProperty', 'Alice expertise',            0, 1.0, 0.95,
     '{"property":"expertise","value":"graphs"}',   '2024-01-15', NULL),
    (401, 'HasProperty', 'Bob expertise',              0, 1.0, 0.9,
     '{"property":"expertise","value":"systems"}',  '2024-01-15', NULL),
    -- Causes: a HYPEREDGE with 3 participants
    (600, 'Causes',      'collaboration → innovation', 0, 1.0, 0.8,
     '{"directness":"indirect"}',       '2024-06-01', NULL);

-- Wire: entity → CONNECTS → edge_node
INSERT INTO connects VALUES
    (7, 100, 'source', 0),    -- Paper contains GraphRAG
    (7, 101, 'source', 0),    -- Paper contains DuckDB
    (4, 200, 'source', 0),    -- GraphRAG similar to...
    (1, 300, 'participant', 0), -- Alice's research leads to...
    (1, 400, 'source', 0),    -- Alice has property
    (2, 401, 'source', 0),    -- Bob has property
    -- Hyperedge: 3 participants in a single Causes relationship
    (1, 600, 'participant', 0),
    (2, 600, 'participant', 1),
    (3, 600, 'participant', 2);

-- Wire: edge_node → BINDS → entity
INSERT INTO binds VALUES
    (100, 4, 'target', 0),    -- ...contains GraphRAG
    (101, 5, 'target', 0),    -- ...contains DuckDB
    (200, 6, 'target', 0),    -- ...similar to Metagraphs
    (300, 7, 'target', 0),    -- ...leads to Paper
    (400, 4, 'target', 0),    -- ...expertise in GraphRAG
    (401, 5, 'target', 0),    -- ...expertise in DuckDB
    (600, 9, 'target', 0);    -- ...causes Hybrid RAG wins


-- ====================================================================
-- SECTION: Querying the Metagraph - Bipartite Traversal
-- What does 'Paper Published' contain?
-- ====================================================================

SELECT
    src.label AS source,
    en.edge_type,
    en.label AS relationship,
    tgt.label AS target,
    en.confidence
FROM entities src
JOIN connects c ON c.entity_id = src.id
JOIN edge_nodes en ON en.id = c.edge_node_id
JOIN binds b ON b.edge_node_id = en.id
JOIN entities tgt ON tgt.id = b.entity_id
WHERE src.label = 'Paper Published'
  AND en.edge_type = 'Contains';


-- ====================================================================
-- SECTION: Querying the Metagraph - Hyperedge Queries
-- Who participated in the collaboration that caused 'Hybrid RAG wins'?
-- ====================================================================

SELECT
    src.label AS participant,
    src.type,
    c.role,
    c.position,
    en.label AS relationship,
    tgt.label AS outcome
FROM edge_nodes en
JOIN connects c ON c.edge_node_id = en.id
JOIN entities src ON src.id = c.entity_id
JOIN binds b ON b.edge_node_id = en.id
JOIN entities tgt ON tgt.id = b.entity_id
WHERE en.id = 600
ORDER BY c.position;


-- ====================================================================
-- SECTION: Entity Importance via Metagraph Degree Centrality
-- ====================================================================

SELECT
    e.label, e.type,
    COUNT(DISTINCT c.edge_node_id) AS outgoing,
    COUNT(DISTINCT b.edge_node_id) AS incoming,
    COUNT(DISTINCT c.edge_node_id)
      + COUNT(DISTINCT b.edge_node_id) AS total_degree
FROM entities e
LEFT JOIN connects c ON c.entity_id = e.id
LEFT JOIN binds b ON b.entity_id = e.id
GROUP BY e.id, e.label, e.type
ORDER BY total_degree DESC;


-- ====================================================================
-- SECTION: Meta-Reasoning - Edges About Edges
-- Add meta-edges: edge-nodes that connect to other edge-nodes
-- ====================================================================

-- META edge-nodes: annotations ON relationships
INSERT INTO edge_nodes VALUES
    -- Annotate the Similar edge with peer-review status
    (700, 'HasProperty', 'peer-review annotation',      0, 1.0, 1.0,
     '{"property":"peer_reviewed","value":"true"}',    '2024-07-01', NULL),
    -- Explain WHY the research led to paper
    (701, 'BecauseOf',   'reason for publication',      0, 1.0, 0.9,
     '{"explanation":"positive experimental results"}','2024-06-01', NULL);

-- Wire meta-level: edge-node → meta_connects → meta_edge → meta_binds → edge-node
INSERT INTO meta_connects VALUES
    (200, 700, 'meta_source'),   -- Similar(200) gets annotated by HasProperty(700)
    (300, 701, 'meta_source');   -- LeadsTo(300) gets explained by BecauseOf(701)

INSERT INTO meta_binds VALUES
    (700, 200, 'meta_target'),   -- annotation points back to Similar
    (701, 300, 'meta_target');   -- explanation points back to LeadsTo


-- ====================================================================
-- SECTION: Querying Meta-Level
-- What annotations exist on our relationships?
-- ====================================================================

SELECT
    base.edge_type  || ': ' || base.label  AS base_edge,
    meta.edge_type  || ': ' || meta.label  AS meta_annotation,
    meta.properties AS meta_details
FROM edge_nodes base
JOIN meta_connects mc ON mc.source_edge_id = base.id
JOIN edge_nodes meta ON meta.id = mc.edge_node_id;


-- ====================================================================
-- SECTION: Recursive Causal Chains
-- Trace multi-hop paths through the metagraph
-- ====================================================================

WITH RECURSIVE causal_chain AS (
    -- Seed: find what directly leads to Paper Published
    SELECT
        src.id, src.label, src.type,
        en.edge_type, en.label AS via,
        en.confidence,
        1 AS depth
    FROM entities tgt
    JOIN binds b ON b.entity_id = tgt.id
    JOIN edge_nodes en ON en.id = b.edge_node_id
    JOIN connects c ON c.edge_node_id = en.id
    JOIN entities src ON src.id = c.entity_id
    WHERE tgt.label = 'Paper Published'
      AND en.edge_type IN ('LeadsTo', 'Causes')

    UNION ALL

    -- Expand: follow Contains and HasProperty edges backwards
    SELECT
        src2.id, src2.label, src2.type,
        en2.edge_type, en2.label,
        en2.confidence,
        cc.depth + 1
    FROM causal_chain cc
    JOIN binds b2 ON b2.entity_id = cc.id
    JOIN edge_nodes en2 ON en2.id = b2.edge_node_id
    JOIN connects c2 ON c2.edge_node_id = en2.id
    JOIN entities src2 ON src2.id = c2.entity_id
    WHERE en2.edge_type IN ('Contains', 'HasProperty')
      AND cc.depth < 3
      AND src2.id != cc.id
)
SELECT DISTINCT depth, label, type, edge_type, via, confidence
FROM causal_chain
ORDER BY depth, label;


-- ====================================================================
-- SECTION: PageRank on the Metagraph
-- Run PageRank over the bipartite structure by flattening it
-- ====================================================================

-- Flatten: entity → entity via edge-nodes
CREATE OR REPLACE VIEW flat_edges AS
SELECT c.entity_id AS src, b.entity_id AS dst
FROM connects c
JOIN binds b ON b.edge_node_id = c.edge_node_id
WHERE c.entity_id != b.entity_id;

-- Initialize PageRank
CREATE TABLE pagerank AS
SELECT id, label, 1.0 / (SELECT COUNT(*) FROM entities) AS rank
FROM entities;

-- Iterate (run this block 10-20 times for convergence)
CREATE OR REPLACE TABLE pagerank AS
WITH out_degree AS (
    SELECT src, COUNT(*) AS degree FROM flat_edges GROUP BY src
),
contributions AS (
    SELECT
        fe.dst AS id,
        SUM(pr.rank / od.degree) AS incoming_rank
    FROM flat_edges fe
    JOIN pagerank pr ON pr.id = fe.src
    JOIN out_degree od ON od.src = fe.src
    GROUP BY fe.dst
)
SELECT
    e.id, e.label,
    0.15 / (SELECT COUNT(*) FROM entities)
      + 0.85 * COALESCE(c.incoming_rank, 0) AS rank
FROM entities e
LEFT JOIN contributions c ON c.id = e.id;

-- Read results
SELECT label, ROUND(rank, 6) AS pagerank
FROM pagerank
ORDER BY rank DESC;


-- ====================================================================
-- SECTION: DuckPGQ Property Graph over the Metagraph
-- NOTE: Requires DuckPGQ extension (INSTALL duckpgq FROM community; LOAD duckpgq;)
-- Uncomment the following code when DuckPGQ is available
-- ====================================================================

-- -- Load the extension
-- INSTALL duckpgq FROM community;
-- LOAD duckpgq;

-- -- Declare a Property Graph with two vertex types and four edge types
-- CREATE PROPERTY GRAPH metagraph
-- VERTEX TABLES (
--     entities    LABEL entity,
--     edge_nodes  LABEL edge_node
-- )
-- EDGE TABLES (
--     connects
--         SOURCE KEY (entity_id)     REFERENCES entities (id)
--         DESTINATION KEY (edge_node_id) REFERENCES edge_nodes (id)
--         LABEL connects_to,
--     binds
--         SOURCE KEY (edge_node_id)  REFERENCES edge_nodes (id)
--         DESTINATION KEY (entity_id)    REFERENCES entities (id)
--         LABEL binds_to,
--     meta_connects
--         SOURCE KEY (source_edge_id) REFERENCES edge_nodes (id)
--         DESTINATION KEY (edge_node_id) REFERENCES edge_nodes (id)
--         LABEL meta_connects_to,
--     meta_binds
--         SOURCE KEY (edge_node_id)   REFERENCES edge_nodes (id)
--         DESTINATION KEY (target_edge_id) REFERENCES edge_nodes (id)
--         LABEL meta_binds_to
-- );


-- ====================================================================
-- SECTION: DuckPGQ Bipartite Traversal
-- Compare pure SQL with DuckPGQ pattern matching
-- NOTE: Requires DuckPGQ extension
-- ====================================================================

-- -- Pure SQL (5 JOINs)
-- SELECT src.label, en.label, tgt.label
-- FROM entities src
-- JOIN connects c ON c.entity_id = src.id
-- JOIN edge_nodes en ON en.id = c.edge_node_id
-- JOIN binds b ON b.edge_node_id = en.id
-- JOIN entities tgt ON tgt.id = b.entity_id
-- WHERE src.label = 'Paper Published' AND en.edge_type = 'Contains';

-- -- DuckPGQ GRAPH_TABLE (pattern matching)
-- FROM GRAPH_TABLE (metagraph
--     MATCH (src:entity)-[c:connects_to]->(en:edge_node)
--                       -[b:binds_to]->(tgt:entity)
--     WHERE src.label = 'Paper Published' AND en.edge_type = 'Contains'
--     COLUMNS (src.label AS source, en.label AS via, tgt.label AS target)
-- );


-- ====================================================================
-- SECTION: DuckPGQ Meta-Reasoning
-- Query meta-annotations: which edges have meta-edges about them?
-- NOTE: Requires DuckPGQ extension
-- ====================================================================

-- FROM GRAPH_TABLE (metagraph
--     MATCH (base:edge_node)-[mc:meta_connects_to]->(meta:edge_node)
--                           -[mb:meta_binds_to]->(target:edge_node)
--     COLUMNS (
--         base.label   AS base_edge,
--         meta.label   AS meta_annotation,
--         target.label AS annotated_edge
--     )
-- );


-- ====================================================================
-- SECTION: DuckPGQ Hyperedge Query
-- All participants in a Causes hyperedge
-- NOTE: Requires DuckPGQ extension
-- ====================================================================

-- FROM GRAPH_TABLE (metagraph
--     MATCH (participant:entity)-[c:connects_to]->(en:edge_node)
--                               -[b:binds_to]->(result:entity)
--     WHERE en.edge_type = 'Causes'
--     COLUMNS (
--         participant.label AS who,
--         c.role,
--         en.label AS relationship,
--         result.label AS outcome
--     )
-- );


-- ====================================================================
-- SECTION: DuckPGQ Multi-Hop Path
-- Two-hop path: Alice → (via edge) → intermediate → (via edge) → destination
-- NOTE: Requires DuckPGQ extension
-- ====================================================================

-- FROM GRAPH_TABLE (metagraph
--     MATCH (a:entity)-[:connects_to]->(e1:edge_node)-[:binds_to]->(mid:entity)
--                     -[:connects_to]->(e2:edge_node)-[:binds_to]->(dst:entity)
--     WHERE a.label = 'Alice'
--       AND e1.edge_type IN ('LeadsTo', 'Causes')
--     COLUMNS (
--         a.label    AS start,
--         e1.label   AS step1,
--         mid.label  AS intermediate,
--         e2.label   AS step2,
--         dst.label  AS destination
--     )
-- );


-- ====================================================================
-- SECTION: Temporal Snapshots
-- Query the metagraph as it existed at any point in time
-- What did we know before March 2024?
-- ====================================================================

SELECT e.label, e.type, en.edge_type, en.label AS relationship
FROM entities e
JOIN connects c ON c.entity_id = e.id
JOIN edge_nodes en ON en.id = c.edge_node_id
WHERE en.learned_at < '2024-03-01'
  AND (en.expired_at IS NULL OR en.expired_at > '2024-03-01')
ORDER BY en.learned_at;


-- ====================================================================
-- SECTION: Metagraph Statistics
-- Track structure and health metrics
-- ====================================================================

SELECT
    (SELECT COUNT(*) FROM entities)      AS entity_count,
    (SELECT COUNT(*) FROM edge_nodes)    AS edge_node_count,
    (SELECT COUNT(*) FROM connects)      AS connects_count,
    (SELECT COUNT(*) FROM binds)         AS binds_count,
    (SELECT COUNT(*) FROM meta_connects) AS meta_connects_count,
    (SELECT COUNT(*) FROM meta_binds)    AS meta_binds_count;

-- Edge type distribution
SELECT edge_type, COUNT(*) AS cnt,
       ROUND(AVG(confidence), 2) AS avg_confidence,
       ROUND(AVG(weight), 2) AS avg_weight
FROM edge_nodes
GROUP BY edge_type
ORDER BY cnt DESC;
