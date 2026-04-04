-- GraphDuck Chapter 10: Memory Design for AI Agents

-- ============================================================================
-- Section: Universal Columns (reference documentation)
-- ============================================================================
-- Every table in the memory system shares these columns:
-- learned_at TIMESTAMP          -- when this was first known
-- expired_at TIMESTAMP          -- when this became invalid (NULL = still valid)
-- layer VARCHAR                 -- 'core', 'domain', 'instance', 'meta'
-- context VARCHAR               -- the situation where this applies
-- embedding FLOAT[384]          -- semantic embedding for similarity search
-- id INTEGER PRIMARY KEY

-- ============================================================================
-- Section: Entity Table - The Base Type
-- ============================================================================
DROP TABLE IF EXISTS entity CASCADE;
CREATE TABLE entity (
    id INTEGER PRIMARY KEY,
    label VARCHAR NOT NULL,
    type VARCHAR,              -- 'person', 'concept', 'artifact', 'event'
    embedding FLOAT[384],
    learned_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    expired_at TIMESTAMP,
    layer VARCHAR DEFAULT 'instance',
    context VARCHAR
);

-- ============================================================================
-- Section: Fact Table - Properties and Assertions
-- ============================================================================
DROP TABLE IF EXISTS fact CASCADE;
CREATE TABLE fact (
    id INTEGER PRIMARY KEY,
    entity_id INTEGER NOT NULL REFERENCES entity(id),
    predicate VARCHAR NOT NULL,        -- what is being asserted
    object VARCHAR NOT NULL,           -- the assertion value
    certainty DOUBLE,                  -- 0.0 to 1.0
    source VARCHAR,                    -- 'user_stated', 'observed', 'inferred'
    embedding FLOAT[384],
    learned_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    expired_at TIMESTAMP,
    layer VARCHAR DEFAULT 'instance',
    context VARCHAR,
    PRIMARY KEY (entity_id, predicate)
);

-- ============================================================================
-- Section: Event Table - Temporal Unfolding
-- ============================================================================
DROP TABLE IF EXISTS event CASCADE;
CREATE TABLE event (
    id INTEGER PRIMARY KEY,
    entity_id INTEGER NOT NULL REFERENCES entity(id),
    predicate VARCHAR NOT NULL,
    object VARCHAR NOT NULL,
    status VARCHAR,                    -- 'planned', 'ongoing', 'completed', 'failed'
    is_ongoing BOOLEAN DEFAULT FALSE,
    embedding FLOAT[384],
    learned_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    expired_at TIMESTAMP,
    layer VARCHAR DEFAULT 'instance',
    context VARCHAR
);

-- ============================================================================
-- Section: Memory Table - Significant Experience
-- ============================================================================
DROP TABLE IF EXISTS memory CASCADE;
CREATE TABLE memory (
    id INTEGER PRIMARY KEY,
    entity_id INTEGER NOT NULL REFERENCES entity(id),
    event_id INTEGER,                  -- optional: what event triggered this memory?
    predicate VARCHAR NOT NULL,
    object VARCHAR NOT NULL,
    significance DOUBLE,               -- 0.0 to 1.0, how important is this memory?
    emotions VARCHAR[],                -- ['surprise', 'frustration', 'success']
    reflection VARCHAR,                -- the agent's own interpretation
    embedding FLOAT[384],
    learned_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    expired_at TIMESTAMP,
    layer VARCHAR DEFAULT 'instance',
    context VARCHAR
);

-- ============================================================================
-- Section: Time Table - Temporal Anchoring
-- ============================================================================
DROP TABLE IF EXISTS time CASCADE;
CREATE TABLE time (
    id INTEGER PRIMARY KEY,
    label VARCHAR,                     -- 'Monday', '2026-04-03', 'Q2 2026'
    granularity VARCHAR,               -- 'day', 'week', 'month', 'year'
    starts_at TIMESTAMP NOT NULL,
    ends_at TIMESTAMP NOT NULL,
    UNIQUE(granularity, starts_at)
);

-- ============================================================================
-- Section: Edge Tables - Fundamental Relations
-- ============================================================================

DROP TABLE IF EXISTS edge_similar CASCADE;
CREATE TABLE edge_similar (
    from_id INTEGER NOT NULL REFERENCES entity(id),
    to_id INTEGER NOT NULL REFERENCES entity(id),
    similarity DOUBLE,
    method VARCHAR,
    PRIMARY KEY (from_id, to_id)
);

DROP TABLE IF EXISTS edge_contains CASCADE;
CREATE TABLE edge_contains (
    container_id INTEGER NOT NULL REFERENCES entity(id),
    contained_id INTEGER NOT NULL REFERENCES entity(id),
    containment_type VARCHAR,
    PRIMARY KEY (container_id, contained_id)
);

DROP TABLE IF EXISTS edge_has_property CASCADE;
CREATE TABLE edge_has_property (
    subject_id INTEGER NOT NULL REFERENCES entity(id),
    property_name VARCHAR NOT NULL,
    property_value VARCHAR NOT NULL,
    certainty DOUBLE,
    PRIMARY KEY (subject_id, property_name)
);

DROP TABLE IF EXISTS edge_leads_to CASCADE;
CREATE TABLE edge_leads_to (
    source_id INTEGER NOT NULL REFERENCES entity(id),
    target_id INTEGER NOT NULL REFERENCES entity(id),
    probability DOUBLE,
    mechanism VARCHAR,
    PRIMARY KEY (source_id, target_id)
);

-- ============================================================================
-- Section: Causal Relations
-- ============================================================================

DROP TABLE IF EXISTS edge_causes CASCADE;
CREATE TABLE edge_causes (
    cause_id INTEGER NOT NULL REFERENCES entity(id),
    effect_id INTEGER NOT NULL REFERENCES entity(id),
    strength DOUBLE,
    PRIMARY KEY (cause_id, effect_id)
);

DROP TABLE IF EXISTS edge_because_of CASCADE;
CREATE TABLE edge_because_of (
    effect_id INTEGER NOT NULL REFERENCES entity(id),
    cause_id INTEGER NOT NULL REFERENCES entity(id),
    strength DOUBLE,
    PRIMARY KEY (effect_id, cause_id)
);

-- ============================================================================
-- Section: Temporal Relations
-- ============================================================================

DROP TABLE IF EXISTS edge_temporal CASCADE;
CREATE TABLE edge_temporal (
    event_id INTEGER NOT NULL REFERENCES event(id),
    time_id INTEGER NOT NULL REFERENCES time(id),
    relation_type VARCHAR,    -- 'before', 'after', 'during', 'valid_from'
    PRIMARY KEY (event_id, time_id, relation_type)
);

-- ============================================================================
-- Section: Participation Table - Connecting Entities to Events
-- ============================================================================

DROP TABLE IF EXISTS participation CASCADE;
CREATE TABLE participation (
    entity_id INTEGER NOT NULL REFERENCES entity(id),
    event_id INTEGER NOT NULL REFERENCES event(id),
    role VARCHAR,             -- 'actor', 'recipient', 'observer', 'facilitator'
    PRIMARY KEY (entity_id, event_id, role)
);

-- ============================================================================
-- Section: Indexes for Fast Retrieval
-- ============================================================================

CREATE INDEX idx_entity_embedding ON entity USING HNSW (embedding) WITH (metric = 'cosine');
CREATE INDEX idx_memory_embedding ON memory USING HNSW (embedding) WITH (metric = 'cosine');
CREATE INDEX idx_fact_entity ON fact(entity_id);
CREATE INDEX idx_event_entity ON event(entity_id);
CREATE INDEX idx_event_ongoing ON event(is_ongoing);
CREATE INDEX idx_participation_entity ON participation(entity_id);
CREATE INDEX idx_participation_event ON participation(event_id);

-- ============================================================================
-- Section: Time Tree Initialization
-- ============================================================================

-- Generate days for 2026
INSERT INTO time (granularity, starts_at, ends_at, label)
SELECT
    'day' AS granularity,
    date_trunc('day', d) AS starts_at,
    date_trunc('day', d) + INTERVAL 1 DAY - INTERVAL 1 MICROSECOND AS ends_at,
    strftime(d, '%Y-%m-%d') AS label
FROM (
    SELECT * FROM generate_series('2026-01-01'::TIMESTAMP, '2026-12-31'::TIMESTAMP, INTERVAL 1 DAY) AS t(d)
);

-- Generate weeks
INSERT INTO time (granularity, starts_at, ends_at, label)
SELECT
    'week' AS granularity,
    date_trunc('week', d) AS starts_at,
    date_trunc('week', d) + INTERVAL 7 DAY - INTERVAL 1 MICROSECOND AS ends_at,
    strftime(d, 'Week %V of %Y') AS label
FROM (
    SELECT DISTINCT date_trunc('week', date_trunc('day', t)) AS d
    FROM generate_series('2026-01-01'::TIMESTAMP, '2026-12-31'::TIMESTAMP, INTERVAL 1 DAY) t
);

-- Generate months
INSERT INTO time (granularity, starts_at, ends_at, label)
SELECT
    'month' AS granularity,
    date_trunc('month', d) AS starts_at,
    date_trunc('month', d) + INTERVAL 1 MONTH - INTERVAL 1 MICROSECOND AS ends_at,
    strftime(d, '%Y-%m') AS label
FROM (
    SELECT DISTINCT date_trunc('month', date_trunc('day', t)) AS d
    FROM generate_series('2026-01-01'::TIMESTAMP, '2026-12-31'::TIMESTAMP, INTERVAL 1 DAY) t
);

-- Generate years
INSERT INTO time (granularity, starts_at, ends_at, label)
SELECT
    'year' AS granularity,
    date_trunc('year', d) AS starts_at,
    date_trunc('year', d) + INTERVAL 1 YEAR - INTERVAL 1 MICROSECOND AS ends_at,
    strftime(d, '%Y') AS label
FROM (
    SELECT DISTINCT date_trunc('year', date_trunc('day', t)) AS d
    FROM generate_series('2026-01-01'::TIMESTAMP, '2026-12-31'::TIMESTAMP, INTERVAL 1 DAY) t
);

-- ============================================================================
-- Section: Query Pattern 1 - "What do I remember?"
-- ============================================================================
-- Vector search over the memory table:

-- SELECT
--     m.id,
--     m.predicate,
--     m.object,
--     m.significance,
--     m.emotions,
--     m.reflection,
--     array_cosine_similarity(m.embedding, $1::FLOAT[384]) AS relevance
-- FROM memory m
-- WHERE m.expired_at IS NULL
--   AND array_cosine_similarity(m.embedding, $1::FLOAT[384]) > 0.7
-- ORDER BY relevance DESC
-- LIMIT 10;

-- ============================================================================
-- Section: Query Pattern 2 - "What happened when?"
-- ============================================================================

-- What happened in the second week of March 2026?
-- SELECT
--     e.predicate,
--     e.object,
--     e.status,
--     string_agg(DISTINCT p.entity_id::VARCHAR, ', ') AS participants,
--     t.label
-- FROM event e
-- JOIN edge_temporal et ON e.id = et.event_id
-- JOIN time t ON et.time_id = t.id
-- JOIN participation p ON e.id = p.event_id
-- WHERE t.label = 'Week 10 of 2026'
-- GROUP BY e.id, t.id;

-- Or find ongoing events:

-- SELECT
--     e.predicate,
--     e.object,
--     string_agg(DISTINCT p.entity_id::VARCHAR, ', ') AS participants
-- FROM event e
-- JOIN participation p ON e.id = p.event_id
-- WHERE e.is_ongoing = TRUE
--   AND e.expired_at IS NULL;

-- ============================================================================
-- Section: Query Pattern 3 - "Why did this happen?"
-- ============================================================================
-- Traverse causal chains:

-- WITH RECURSIVE cause_chain AS (
--     -- Base case: the initial effect
--     SELECT
--         e.effect_id,
--         e.cause_id,
--         e.strength,
--         1 AS depth,
--         CAST([e.cause_id] AS INTEGER[]) AS chain
--     FROM edge_because_of e
--     WHERE e.effect_id = $1
--
--     UNION ALL
--
--     -- Recursive case: find causes of causes
--     SELECT
--         e.effect_id,
--         e.cause_id,
--         cc.strength * e.strength,
--         cc.depth + 1,
--         array_append(cc.chain, e.cause_id)
--     FROM edge_because_of e
--     JOIN cause_chain cc ON e.effect_id = cc.cause_id
--     WHERE cc.depth < 5  -- limit recursion depth
-- )
-- SELECT
--     cause_id,
--     strength,
--     depth,
--     chain
-- FROM cause_chain
-- ORDER BY depth ASC, strength DESC;

-- ============================================================================
-- Section: Query Pattern 4 - "What is similar to this?"
-- ============================================================================
-- Vector search plus graph expansion:

-- WITH seed_entities AS (
--     SELECT
--         e.id,
--         e.label,
--         array_cosine_similarity(e.embedding, $1::FLOAT[384]) AS similarity
--     FROM entity e
--     WHERE e.expired_at IS NULL
--       AND array_cosine_similarity(e.embedding, $1::FLOAT[384]) > 0.7
--     ORDER BY similarity DESC
--     LIMIT 5
-- ),
-- related AS (
--     SELECT DISTINCT
--         es.id,
--         es.label,
--         es.similarity,
--         'seed' AS source
--     FROM seed_entities es
--
--     UNION ALL
--
--     SELECT DISTINCT
--         es2.to_id,
--         e2.label,
--         se.similarity * ec.similarity AS similarity,
--         'similar_edge' AS source
--     FROM seed_entities se
--     JOIN edge_similar ec ON se.id = ec.from_id
--     JOIN entity e2 ON ec.to_id = e2.id
--     WHERE e2.expired_at IS NULL
--
--     UNION ALL
--
--     SELECT DISTINCT
--         ec2.contained_id,
--         e3.label,
--         se.similarity * 0.8 AS similarity,
--         'contained_by' AS source
--     FROM seed_entities se
--     JOIN edge_contains ec2 ON se.id = ec2.container_id
--     JOIN entity e3 ON ec2.contained_id = e3.id
--     WHERE e3.expired_at IS NULL
-- )
-- SELECT id, label, similarity, source
-- FROM related
-- ORDER BY similarity DESC
-- LIMIT 20;

-- ============================================================================
-- Section: Example - A Memory in Action
-- ============================================================================

-- An entity: a user named Alice
INSERT INTO entity (id, label, type, layer) VALUES
    (1, 'Alice', 'person', 'instance');

-- An event: Alice asked a technical question
INSERT INTO event (id, entity_id, predicate, object, status) VALUES
    (100, 1, 'asked', 'question about DuckDB performance', 'completed');

-- Temporal anchoring: the event happened on 2026-04-03
INSERT INTO edge_temporal (event_id, time_id, relation_type)
SELECT 100, t.id, 'during'
FROM time t
WHERE t.granularity = 'day' AND t.label = '2026-04-03';

-- Participation: who was involved?
INSERT INTO participation VALUES
    (1, 100, 'questioner'),
    (2, 100, 'answerer');  -- entity 2 is the agent itself

-- Reflection: the agent learns from the interaction
INSERT INTO memory (entity_id, event_id, predicate, object, significance, emotions, reflection)
VALUES (1, 100, 'technical_knowledge', 'Alice is interested in query optimization',
        0.85, ARRAY['engagement', 'success'],
        'Alice responds well to detailed explanations with examples');

-- Now the agent can recall this memory in future interactions
SELECT m.predicate, m.object, m.reflection
FROM memory m
WHERE m.entity_id = 1 AND m.expired_at IS NULL
  AND m.significance > 0.8;
