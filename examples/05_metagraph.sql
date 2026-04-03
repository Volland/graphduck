-- ============================================================
-- GraphDuck Example 5: Metagraph in DuckDB
-- Bipartite edge-node pattern with meta-reasoning + DuckPGQ
-- ============================================================
-- Run: duckdb < 05_metagraph.sql

-- ==============================================
-- SCHEMA: 6 tables implementing the metagraph
-- ==============================================

CREATE TABLE entities (
    id          INTEGER PRIMARY KEY,
    label       VARCHAR NOT NULL,
    type        VARCHAR NOT NULL,
    layer       INTEGER DEFAULT 1,
    properties  JSON,
    learned_at  TIMESTAMP DEFAULT current_timestamp,
    expired_at  TIMESTAMP
);

CREATE TABLE edge_nodes (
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

CREATE TABLE connects (
    entity_id    INTEGER NOT NULL REFERENCES entities(id),
    edge_node_id INTEGER NOT NULL REFERENCES edge_nodes(id),
    role         VARCHAR DEFAULT 'source',
    position     INTEGER DEFAULT 0
);

CREATE TABLE binds (
    edge_node_id INTEGER NOT NULL REFERENCES edge_nodes(id),
    entity_id    INTEGER NOT NULL REFERENCES entities(id),
    role         VARCHAR DEFAULT 'target',
    position     INTEGER DEFAULT 0
);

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

-- ==============================================
-- DATA: Research collaboration metagraph
-- ==============================================

INSERT INTO entities VALUES
    (1,  'Alice',           'Person',  1, '{"role":"researcher"}',      '2024-01-15', NULL),
    (2,  'Bob',             'Person',  1, '{"role":"engineer"}',        '2024-01-15', NULL),
    (3,  'Carol',           'Person',  1, '{"role":"manager"}',         '2024-02-01', NULL),
    (4,  'GraphRAG',        'Concept', 1, '{"domain":"AI"}',            '2024-03-01', NULL),
    (5,  'DuckDB',          'Concept', 1, '{"domain":"databases"}',     '2024-01-01', NULL),
    (6,  'Metagraphs',      'Concept', 1, '{"domain":"graph_theory"}',  '2024-02-15', NULL),
    (7,  'Paper Published', 'Event',   3, '{"venue":"SIGMOD"}',         '2024-06-01', NULL),
    (8,  'Sprint Planning', 'Event',   3, '{"sprint":42}',              '2024-03-15', NULL),
    (9,  'Hybrid RAG wins', 'Fact',    2, '{"source":"paper"}',         '2024-06-01', NULL),
    (10, 'Q1 2024',         'Time',    1, '{"granularity":"quarter"}',  '2024-01-01', NULL),
    (11, 'March 2024',      'Time',    1, '{"granularity":"month"}',    '2024-03-01', NULL);

INSERT INTO edge_nodes VALUES
    (100, 'Contains',    'paper contains GraphRAG',    0, 1.0, 1.0,  '{"containment":"topical"}',       '2024-06-01', NULL),
    (101, 'Contains',    'paper contains DuckDB',      0, 1.0, 1.0,  '{"containment":"topical"}',       '2024-06-01', NULL),
    (102, 'Contains',    'sprint contains metagraphs', 0, 1.0, 0.9,  '{"containment":"temporal"}',      '2024-03-15', NULL),
    (200, 'Similar',     'GraphRAG ~ Metagraphs',      0, 0.87, 0.95,'{"method":"cosine"}',             '2024-03-01', NULL),
    (300, 'LeadsTo',     'research → publication',     0, 1.0, 0.85, '{"mechanism":"research_output"}', '2024-05-01', NULL),
    (301, 'LeadsTo',     'planning → execution',       0, 1.0, 0.9,  '{"mechanism":"agile"}',           '2024-03-15', NULL),
    (400, 'HasProperty', 'Alice expertise',            0, 1.0, 0.95, '{"property":"expertise","value":"graphs"}',  '2024-01-15', NULL),
    (401, 'HasProperty', 'Bob expertise',              0, 1.0, 0.9,  '{"property":"expertise","value":"systems"}', '2024-01-15', NULL),
    (500, 'ValidFrom',   'paper from Q1',              0, 1.0, 1.0,  NULL,                              '2024-06-01', NULL),
    (501, 'Before',      'sprint before paper',        0, 1.0, 1.0,  NULL,                              '2024-03-15', NULL),
    (600, 'Causes',      'collaboration → innovation', 0, 1.0, 0.8,  '{"directness":"indirect"}',       '2024-06-01', NULL),
    -- META edge-nodes
    (700, 'HasProperty', 'peer-review annotation',     0, 1.0, 1.0,  '{"property":"peer_reviewed","value":"true"}',    '2024-07-01', NULL),
    (701, 'BecauseOf',   'reason for publication',     0, 1.0, 0.9,  '{"explanation":"positive experimental results"}','2024-06-01', NULL);

INSERT INTO connects VALUES
    (7,100,'source',0), (7,101,'source',0), (8,102,'source',0),
    (4,200,'source',0), (1,300,'participant',0), (8,301,'source',0),
    (1,400,'source',0), (2,401,'source',0), (7,500,'source',0),
    (8,501,'source',0),
    (1,600,'participant',0), (2,600,'participant',1), (3,600,'participant',2);

INSERT INTO binds VALUES
    (100,4,'target',0), (101,5,'target',0), (102,6,'target',0),
    (200,6,'target',0), (300,7,'target',0), (301,7,'target',0),
    (400,4,'target',0), (401,5,'target',0), (500,10,'target',0),
    (501,7,'target',0), (600,9,'target',0);

INSERT INTO meta_connects VALUES (200, 700, 'meta_source'), (300, 701, 'meta_source');
INSERT INTO meta_binds VALUES (700, 200, 'meta_target'), (701, 300, 'meta_target');

-- ==============================================
-- QUERY 1: Bipartite traversal
-- ==============================================
SELECT '--- Q1: What does Paper Published contain? ---' AS query;
SELECT src.label AS source, en.edge_type, tgt.label AS target, en.confidence
FROM entities src
JOIN connects c ON c.entity_id = src.id
JOIN edge_nodes en ON en.id = c.edge_node_id
JOIN binds b ON b.edge_node_id = en.id
JOIN entities tgt ON tgt.id = b.entity_id
WHERE src.label = 'Paper Published' AND en.edge_type = 'Contains';

-- ==============================================
-- QUERY 2: Hyperedge (multi-participant)
-- ==============================================
SELECT '--- Q2: Collaboration hyperedge ---' AS query;
SELECT src.label AS participant, c.role, c.position, en.label, tgt.label AS outcome
FROM edge_nodes en
JOIN connects c ON c.edge_node_id = en.id
JOIN entities src ON src.id = c.entity_id
JOIN binds b ON b.edge_node_id = en.id
JOIN entities tgt ON tgt.id = b.entity_id
WHERE en.id = 600
ORDER BY c.position;

-- ==============================================
-- QUERY 3: Meta-reasoning
-- ==============================================
SELECT '--- Q3: Meta-annotations on edges ---' AS query;
SELECT
    base.edge_type || ': ' || base.label AS base_edge,
    meta.edge_type || ': ' || meta.label AS meta_annotation,
    meta.properties AS details
FROM edge_nodes base
JOIN meta_connects mc ON mc.source_edge_id = base.id
JOIN edge_nodes meta ON meta.id = mc.edge_node_id;

-- ==============================================
-- QUERY 4: Recursive causal chain
-- ==============================================
SELECT '--- Q4: Causal chain to Paper Published ---' AS query;
WITH RECURSIVE causal_chain AS (
    SELECT src.id, src.label, src.type, en.edge_type, en.label AS via, en.confidence, 1 AS depth
    FROM entities tgt
    JOIN binds b ON b.entity_id = tgt.id
    JOIN edge_nodes en ON en.id = b.edge_node_id
    JOIN connects c ON c.edge_node_id = en.id
    JOIN entities src ON src.id = c.entity_id
    WHERE tgt.label = 'Paper Published' AND en.edge_type IN ('LeadsTo', 'Causes')
    UNION ALL
    SELECT src2.id, src2.label, src2.type, en2.edge_type, en2.label, en2.confidence, cc.depth + 1
    FROM causal_chain cc
    JOIN binds b2 ON b2.entity_id = cc.id
    JOIN edge_nodes en2 ON en2.id = b2.edge_node_id
    JOIN connects c2 ON c2.edge_node_id = en2.id
    JOIN entities src2 ON src2.id = c2.entity_id
    WHERE en2.edge_type IN ('Contains', 'HasProperty') AND cc.depth < 3 AND src2.id != cc.id
)
SELECT DISTINCT depth, label, type, edge_type, via, confidence
FROM causal_chain ORDER BY depth, label;

-- ==============================================
-- QUERY 5: Temporal snapshot
-- ==============================================
SELECT '--- Q5: Knowledge before March 2024 ---' AS query;
SELECT e.label, e.type, en.edge_type, en.label
FROM entities e
JOIN connects c ON c.entity_id = e.id
JOIN edge_nodes en ON en.id = c.edge_node_id
WHERE en.learned_at < '2024-03-01'
  AND (en.expired_at IS NULL OR en.expired_at > '2024-03-01')
ORDER BY en.learned_at;

-- ==============================================
-- QUERY 6: Degree centrality
-- ==============================================
SELECT '--- Q6: Entity importance ---' AS query;
SELECT e.label, e.type,
    COUNT(DISTINCT c.edge_node_id) AS outgoing,
    COUNT(DISTINCT b.edge_node_id) AS incoming,
    COUNT(DISTINCT c.edge_node_id) + COUNT(DISTINCT b.edge_node_id) AS total
FROM entities e
LEFT JOIN connects c ON c.entity_id = e.id
LEFT JOIN binds b ON b.entity_id = e.id
GROUP BY e.id, e.label, e.type
ORDER BY total DESC;

-- ==============================================
-- QUERY 7: PageRank (5 iterations)
-- ==============================================
SELECT '--- Q7: PageRank ---' AS query;

CREATE OR REPLACE VIEW flat_edges AS
SELECT c.entity_id AS src, b.entity_id AS dst
FROM connects c JOIN binds b ON b.edge_node_id = c.edge_node_id
WHERE c.entity_id != b.entity_id;

CREATE OR REPLACE TABLE pagerank AS
SELECT id, label, 1.0 / (SELECT COUNT(*) FROM entities) AS rank FROM entities;

-- 5 iterations of PageRank
.loop 5
CREATE OR REPLACE TABLE pagerank AS
WITH od AS (SELECT src, COUNT(*) AS d FROM flat_edges GROUP BY src),
     ct AS (SELECT fe.dst AS id, SUM(pr.rank/od.d) AS ir
            FROM flat_edges fe JOIN pagerank pr ON pr.id=fe.src JOIN od ON od.src=fe.src GROUP BY fe.dst)
SELECT e.id, e.label, 0.15/(SELECT COUNT(*) FROM entities)+0.85*COALESCE(ct.ir,0) AS rank
FROM entities e LEFT JOIN ct ON ct.id=e.id;
.endloop

SELECT label, ROUND(rank, 6) AS pagerank FROM pagerank ORDER BY rank DESC;

-- ==============================================
-- QUERY 8: Statistics
-- ==============================================
SELECT '--- Q8: Metagraph statistics ---' AS query;
SELECT
    (SELECT COUNT(*) FROM entities) AS entities,
    (SELECT COUNT(*) FROM edge_nodes) AS edge_nodes,
    (SELECT COUNT(*) FROM connects) AS connects,
    (SELECT COUNT(*) FROM binds) AS binds,
    (SELECT COUNT(*) FROM meta_connects) AS meta_connects,
    (SELECT COUNT(*) FROM meta_binds) AS meta_binds;

SELECT edge_type, COUNT(*) AS cnt,
       ROUND(AVG(confidence),2) AS avg_conf
FROM edge_nodes GROUP BY edge_type ORDER BY cnt DESC;

-- ==============================================
-- DuckPGQ PROPERTY GRAPH (uncomment when available)
-- ==============================================
-- INSTALL duckpgq FROM community;
-- LOAD duckpgq;
--
-- CREATE PROPERTY GRAPH metagraph
-- VERTEX TABLES (
--     entities    LABEL entity,
--     edge_nodes  LABEL edge_node
-- )
-- EDGE TABLES (
--     connects
--         SOURCE KEY (entity_id)      REFERENCES entities (id)
--         DESTINATION KEY (edge_node_id) REFERENCES edge_nodes (id)
--         LABEL connects_to,
--     binds
--         SOURCE KEY (edge_node_id)   REFERENCES edge_nodes (id)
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
--
-- -- Bipartite traversal with pattern matching
-- FROM GRAPH_TABLE (metagraph
--     MATCH (src:entity)-[:connects_to]->(en:edge_node)-[:binds_to]->(tgt:entity)
--     WHERE src.label = 'Paper Published' AND en.edge_type = 'Contains'
--     COLUMNS (src.label AS source, en.label AS via, tgt.label AS target)
-- );
--
-- -- Meta-reasoning: annotations on edges
-- FROM GRAPH_TABLE (metagraph
--     MATCH (base:edge_node)-[:meta_connects_to]->(meta:edge_node)
--                           -[:meta_binds_to]->(target:edge_node)
--     COLUMNS (base.label, meta.label AS annotation, target.label)
-- );
--
-- -- Hyperedge query
-- FROM GRAPH_TABLE (metagraph
--     MATCH (p:entity)-[c:connects_to]->(en:edge_node)-[:binds_to]->(r:entity)
--     WHERE en.edge_type = 'Causes'
--     COLUMNS (p.label AS participant, c.role, en.label, r.label AS outcome)
-- );
--
-- -- Two-hop causal path
-- FROM GRAPH_TABLE (metagraph
--     MATCH (a:entity)-[:connects_to]->(e1:edge_node)-[:binds_to]->(mid:entity)
--                     -[:connects_to]->(e2:edge_node)-[:binds_to]->(dst:entity)
--     WHERE a.label = 'Alice' AND e1.edge_type IN ('LeadsTo', 'Causes')
--     COLUMNS (a.label, e1.label AS step1, mid.label, e2.label AS step2, dst.label)
-- );
