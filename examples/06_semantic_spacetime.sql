-- GraphDuck Example 6: Semantic Spacetime
-- Extends metagraphs with temporal dimensions for modeling knowledge with time.
-- Supports temporal snapshots, knowledge decay, and causality tracking.

-- Time tree: efficient temporal indexing
CREATE TABLE time_nodes (
    id INTEGER PRIMARY KEY,
    timestamp TIMESTAMP,
    year INTEGER,
    month INTEGER,
    day INTEGER,
    abstraction_level VARCHAR  -- 'second', 'minute', 'hour', 'day', 'week', 'month', 'year'
);

-- Core semantic entities
CREATE TABLE concepts (
    id INTEGER PRIMARY KEY,
    name VARCHAR,
    definition VARCHAR,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Semantic edges (relationships between concepts)
CREATE TABLE semantic_relations (
    id INTEGER PRIMARY KEY,
    type VARCHAR,  -- 'causes', 'relates_to', 'refines', 'contradicts', 'improves'
    source_id INTEGER,
    target_id INTEGER,
    strength FLOAT,  -- 0-1 confidence
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Temporal anchoring: connects semantic relations to time nodes
CREATE TABLE temporal_anchors (
    relation_id INTEGER,
    time_node_id INTEGER,
    observation_count INTEGER DEFAULT 1,
    validity_start TIMESTAMP,
    validity_end TIMESTAMP,
    PRIMARY KEY (relation_id, time_node_id)
);

-- Abstract time nodes for qualitative reasoning
CREATE TABLE abstract_time_nodes (
    id INTEGER PRIMARY KEY,
    name VARCHAR,
    description VARCHAR,
    timestamp TIMESTAMP
);

-- Insert time nodes for year 2024
INSERT INTO time_nodes VALUES
    (1, '2024-01-01 00:00:00', 2024, 1, 1, 'day'),
    (2, '2024-02-01 00:00:00', 2024, 2, 1, 'day'),
    (3, '2024-03-01 00:00:00', 2024, 3, 1, 'day'),
    (4, '2024-04-01 00:00:00', 2024, 4, 1, 'day'),
    (5, '2024-05-01 00:00:00', 2024, 5, 1, 'day'),
    (6, '2024-06-01 00:00:00', 2024, 6, 1, 'day');

-- Insert concepts representing AI/ML evolution
INSERT INTO concepts VALUES
    (1, 'Transformer Architecture', 'Attention-based neural network architecture'),
    (2, 'Large Language Models', 'Models trained on vast text corpora'),
    (3, 'Multimodal AI', 'Models processing multiple data types'),
    (4, 'Retrieval Augmented Generation', 'Combining retrieval with generation'),
    (5, 'In-context Learning', 'Learning from prompt examples'),
    (6, 'Prompt Engineering', 'Techniques for effective prompting'),
    (7, 'Fine-tuning', 'Adapting pretrained models'),
    (8, 'Knowledge Graphs', 'Structured knowledge representation');

-- Insert semantic relations (the relationships between concepts)
INSERT INTO semantic_relations VALUES
    (1, 'causes', 1, 2, 0.95, '2023-11-01 00:00:00'),  -- Transformers lead to LLMs
    (2, 'relates_to', 2, 3, 0.85, '2024-01-15 00:00:00'),  -- LLMs relate to Multimodal
    (3, 'improves', 4, 2, 0.80, '2024-02-01 00:00:00'),  -- RAG improves LLMs
    (4, 'refines', 5, 6, 0.75, '2024-01-20 00:00:00'),  -- In-context learning refines prompting
    (5, 'relates_to', 4, 8, 0.70, '2024-03-01 00:00:00'),  -- RAG relates to KGs
    (6, 'improves', 7, 2, 0.82, '2024-02-15 00:00:00'),  -- Fine-tuning improves LLMs
    (7, 'contradicts', 5, 7, 0.60, '2024-01-01 00:00:00');  -- In-context vs fine-tuning

-- Insert abstract time nodes for qualitative temporal reasoning
INSERT INTO abstract_time_nodes VALUES
    (100, 'Pre-Transformer Era', 'Before transformer architecture adoption', '2017-01-01 00:00:00'),
    (101, 'Transformer Explosion', 'Massive adoption of transformer models', '2018-01-01 00:00:00'),
    (102, 'LLM Renaissance', 'Large language models becoming mainstream', '2022-11-01 00:00:00'),
    (103, 'Multimodal Era', 'Integration of multiple modalities', '2024-01-01 00:00:00');

-- Temporal anchoring: specify when relations were valid/observed
INSERT INTO temporal_anchors VALUES
    (1, 1, 10, '2024-01-01 00:00:00', NULL),   -- Transformers->LLMs valid in Jan
    (1, 2, 12, '2024-02-01 00:00:00', NULL),   -- Still valid in Feb
    (2, 1, 5, '2024-01-15 00:00:00', NULL),    -- LLMs->Multimodal in Jan
    (3, 2, 8, '2024-02-01 00:00:00', NULL),    -- RAG->LLMs in Feb
    (4, 1, 15, '2024-01-20 00:00:00', NULL),   -- In-context in Jan
    (5, 3, 6, '2024-03-01 00:00:00', NULL),    -- RAG->KG in March
    (6, 2, 9, '2024-02-15 00:00:00', NULL);    -- Fine-tuning in Feb

-- Query 1: Show semantic spacetime graph
SELECT 'Semantic Relations over Time:' as query_type;
SELECT
    sr.type as relation_type,
    c1.name as source_concept,
    c2.name as target_concept,
    sr.strength as relation_strength,
    tn.timestamp as observed_at,
    ta.observation_count
FROM semantic_relations sr
JOIN concepts c1 ON sr.source_id = c1.id
JOIN concepts c2 ON sr.target_id = c2.id
JOIN temporal_anchors ta ON sr.id = ta.relation_id
JOIN time_nodes tn ON ta.time_node_id = tn.id
ORDER BY tn.timestamp DESC, sr.type;

-- Query 2: Temporal snapshot - what was true at a specific time
SELECT '';
SELECT 'Semantic snapshot at March 2024:' as query_type;
SELECT
    sr.type as relationship,
    c1.name as from_concept,
    c2.name as to_concept,
    sr.strength as strength
FROM semantic_relations sr
JOIN concepts c1 ON sr.source_id = c1.id
JOIN concepts c2 ON sr.target_id = c2.id
JOIN temporal_anchors ta ON sr.id = ta.relation_id
WHERE ta.validity_start <= '2024-03-01 00:00:00'
    AND (ta.validity_end IS NULL OR ta.validity_end >= '2024-03-01 00:00:00')
ORDER BY sr.type, c1.name;

-- Query 3: Knowledge decay - which relations are becoming less certain
SELECT '';
SELECT 'Relation observation frequency over time (knowledge decay):' as query_type;
SELECT
    c1.name as source,
    sr.type as relation_type,
    c2.name as target,
    tn.year,
    tn.month,
    ta.observation_count,
    ROUND(sr.strength, 2) as base_strength,
    ROUND(sr.strength * EXP(-0.1 * (DATE_DIFF('day', sr.created_at, tn.timestamp) / 365.0)), 3) as decayed_strength
FROM semantic_relations sr
JOIN concepts c1 ON sr.source_id = c1.id
JOIN concepts c2 ON sr.target_id = c2.id
JOIN temporal_anchors ta ON sr.id = ta.relation_id
JOIN time_nodes tn ON ta.time_node_id = tn.id
ORDER BY tn.timestamp DESC, decayed_strength DESC;

-- Query 4: Temporal chains - causality chains over time
SELECT '';
SELECT 'Causal chains:' as query_type;
WITH causal_chains AS (
    SELECT
        sr1.source_id,
        sr1.target_id,
        sr2.target_id as final_target,
        c1.name as first_concept,
        c2.name as middle_concept,
        c3.name as last_concept,
        sr1.type as first_relation,
        sr2.type as second_relation,
        ROUND(sr1.strength * sr2.strength, 3) as combined_strength
    FROM semantic_relations sr1
    JOIN semantic_relations sr2 ON sr1.target_id = sr2.source_id
    JOIN concepts c1 ON sr1.source_id = c1.id
    JOIN concepts c2 ON sr1.target_id = c2.id
    JOIN concepts c3 ON sr2.target_id = c3.id
    WHERE sr1.type = 'causes' AND sr2.type = 'causes'
)
SELECT * FROM causal_chains
ORDER BY combined_strength DESC;

-- Query 5: Temporal relationship strength evolution
SELECT '';
SELECT 'Evolution of specific relationships:' as query_type;
WITH relation_evolution AS (
    SELECT
        CONCAT(c1.name, ' -[', sr.type, ']-> ', c2.name) as relationship,
        tn.year,
        tn.month,
        ta.observation_count,
        ROUND(sr.strength, 3) as strength
    FROM semantic_relations sr
    JOIN concepts c1 ON sr.source_id = c1.id
    JOIN concepts c2 ON sr.target_id = c2.id
    JOIN temporal_anchors ta ON sr.id = ta.relation_id
    JOIN time_nodes tn ON ta.time_node_id = tn.id
)
SELECT
    relationship,
    year,
    month,
    observation_count,
    strength
FROM relation_evolution
WHERE relationship LIKE '%LLM%'
ORDER BY year, month;

-- Query 6: Find all related concepts at a given time (transitive closure with time)
SELECT '';
SELECT 'Concepts related to Transformers (Jan 2024):' as query_type;
WITH related_concepts AS (
    -- Direct relations
    SELECT
        sr.target_id as concept_id,
        c.name,
        sr.type as relation_type,
        1 as hops,
        sr.strength
    FROM semantic_relations sr
    JOIN concepts c ON sr.target_id = c.id
    JOIN temporal_anchors ta ON sr.id = ta.relation_id
    WHERE sr.source_id = 1  -- Transformers
        AND ta.validity_start <= '2024-01-31 00:00:00'
        AND (ta.validity_end IS NULL OR ta.validity_end >= '2024-01-01 00:00:00')

    UNION ALL

    -- 2-hop relations
    SELECT
        sr2.target_id,
        c.name,
        CONCAT(sr1.type, ' -> ', sr2.type),
        2,
        ROUND(sr1.strength * sr2.strength, 3)
    FROM semantic_relations sr1
    JOIN semantic_relations sr2 ON sr1.target_id = sr2.source_id
    JOIN concepts c ON sr2.target_id = c.id
    JOIN temporal_anchors ta1 ON sr1.id = ta1.relation_id
    JOIN temporal_anchors ta2 ON sr2.id = ta2.relation_id
    WHERE sr1.source_id = 1
        AND ta1.validity_start <= '2024-01-31 00:00:00'
        AND (ta1.validity_end IS NULL OR ta1.validity_end >= '2024-01-01 00:00:00')
        AND ta2.validity_start <= '2024-01-31 00:00:00'
        AND (ta2.validity_end IS NULL OR ta2.validity_end >= '2024-01-01 00:00:00')
)
SELECT DISTINCT
    name as related_concept,
    relation_type,
    hops,
    strength
FROM related_concepts
WHERE concept_id != 1
ORDER BY hops, strength DESC;

-- Query 7: Time tree aggregation - relations by temporal level
SELECT '';
SELECT 'Observations by month:' as query_type;
SELECT
    tn.year,
    tn.month,
    COUNT(DISTINCT sr.id) as num_relations,
    SUM(ta.observation_count) as total_observations,
    ROUND(AVG(sr.strength), 3) as avg_strength
FROM time_nodes tn
JOIN temporal_anchors ta ON tn.id = ta.time_node_id
JOIN semantic_relations sr ON ta.relation_id = sr.id
GROUP BY tn.year, tn.month
ORDER BY tn.year, tn.month;

-- Query 8: Compare two time periods
SELECT '';
SELECT 'Relation strength comparison (Early vs Late 2024):' as query_type;
WITH early_2024 AS (
    SELECT sr.id, ROUND(AVG(sr.strength), 3) as early_strength
    FROM semantic_relations sr
    JOIN temporal_anchors ta ON sr.id = ta.relation_id
    WHERE ta.validity_start <= '2024-02-28 00:00:00'
    GROUP BY sr.id
),
late_2024 AS (
    SELECT sr.id, ROUND(AVG(sr.strength), 3) as late_strength
    FROM semantic_relations sr
    JOIN temporal_anchors ta ON sr.id = ta.relation_id
    WHERE ta.validity_start >= '2024-04-01 00:00:00'
    GROUP BY sr.id
)
SELECT
    CONCAT(c1.name, ' -> ', c2.name) as relation,
    e.early_strength,
    l.late_strength,
    ROUND(l.late_strength - e.early_strength, 3) as change
FROM semantic_relations sr
JOIN concepts c1 ON sr.source_id = c1.id
JOIN concepts c2 ON sr.target_id = c2.id
LEFT JOIN early_2024 e ON sr.id = e.id
LEFT JOIN late_2024 l ON sr.id = l.id
WHERE e.id IS NOT NULL AND l.id IS NOT NULL
ORDER BY ABS(l.late_strength - e.early_strength) DESC;

-- Query 9: Abstract time reasoning
SELECT '';
SELECT 'Eras and their associated concepts:' as query_type;
SELECT
    atn.name as era,
    atn.description,
    COUNT(DISTINCT sr.id) as relations_in_era,
    ROUND(AVG(sr.strength), 3) as avg_strength
FROM abstract_time_nodes atn
LEFT JOIN semantic_relations sr ON sr.created_at >= atn.timestamp
GROUP BY atn.id, atn.name, atn.description
ORDER BY atn.timestamp;

-- Query 10: Spacetime statistics
SELECT '';
SELECT 'Semantic Spacetime Summary:' as stats;
SELECT
    'Total Time Nodes' as metric,
    COUNT(*) as value
FROM time_nodes
UNION ALL
SELECT 'Total Concepts', COUNT(*) FROM concepts
UNION ALL
SELECT 'Total Semantic Relations', COUNT(*) FROM semantic_relations
UNION ALL
SELECT 'Total Temporal Anchors', COUNT(*) FROM temporal_anchors
UNION ALL
SELECT 'Relation Types', COUNT(DISTINCT type) FROM semantic_relations
UNION ALL
SELECT 'Avg Observations per Relation', ROUND(
    (SELECT SUM(observation_count) FROM temporal_anchors) /
    (SELECT COUNT(*) FROM temporal_anchors), 2
)
UNION ALL
SELECT 'Date Range Span (days)', DATE_DIFF('day',
    (SELECT MIN(timestamp) FROM time_nodes),
    (SELECT MAX(timestamp) FROM time_nodes)
);
