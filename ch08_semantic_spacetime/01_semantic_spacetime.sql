-- GraphDuck Chapter 8: Semantic Spacetime

-- ============================================================================
-- SECTION: Creating the Four Fundamental Edge Tables
-- ============================================================================

CREATE TABLE similar_edges (
    id INTEGER PRIMARY KEY,
    from_node_id INTEGER NOT NULL,
    to_node_id INTEGER NOT NULL,
    similarity DOUBLE,
    method VARCHAR,  -- 'embedding', 'edit_distance', 'manual', etc.
    learned_at TIMESTAMP,
    expired_at TIMESTAMP,
    layer VARCHAR CHECK (layer IN ('core', 'domain', 'instance', 'meta')),
    context VARCHAR,
    PRIMARY KEY (from_node_id, to_node_id)
);

CREATE TABLE contains_edges (
    id INTEGER PRIMARY KEY,
    container_id INTEGER NOT NULL,
    contained_id INTEGER NOT NULL,
    containment_type VARCHAR,  -- 'member', 'part', 'element', 'section'
    weight DOUBLE,
    learned_at TIMESTAMP,
    expired_at TIMESTAMP,
    layer VARCHAR CHECK (layer IN ('core', 'domain', 'instance', 'meta')),
    context VARCHAR,
    PRIMARY KEY (container_id, contained_id)
);

CREATE TABLE has_property_edges (
    id INTEGER PRIMARY KEY,
    subject_id INTEGER NOT NULL,
    property_name VARCHAR NOT NULL,
    property_value VARCHAR NOT NULL,
    certainty DOUBLE,  -- 0.0 to 1.0
    learned_at TIMESTAMP,
    expired_at TIMESTAMP,
    layer VARCHAR CHECK (layer IN ('core', 'domain', 'instance', 'meta')),
    context VARCHAR,
    PRIMARY KEY (subject_id, property_name)
);

CREATE TABLE leads_to_edges (
    id INTEGER PRIMARY KEY,
    source_id INTEGER NOT NULL,
    target_id INTEGER NOT NULL,
    probability DOUBLE,
    mechanism VARCHAR,  -- 'causal', 'temporal', 'functional'
    learned_at TIMESTAMP,
    expired_at TIMESTAMP,
    layer VARCHAR CHECK (layer IN ('core', 'domain', 'instance', 'meta')),
    context VARCHAR,
    PRIMARY KEY (source_id, target_id)
);

-- ============================================================================
-- SECTION: Temporal Snapshot Query
-- ============================================================================

-- To answer "What did we know as of date X?", filter on temporal bounds:

SELECT *
FROM similar_edges
WHERE learned_at <= '2026-04-01'::TIMESTAMP
  AND (expired_at IS NULL OR expired_at > '2026-04-01'::TIMESTAMP)
ORDER BY learned_at DESC;

-- ============================================================================
-- SECTION: Knowledge Decay Queries
-- ============================================================================

-- Find facts that have become stale:

SELECT *
FROM has_property_edges
WHERE expired_at IS NOT NULL
  AND expired_at <= NOW()
  AND layer = 'instance'
ORDER BY expired_at ASC;

-- Find facts with diminishing confidence:

SELECT subject_id, property_name, property_value, certainty
FROM has_property_edges
WHERE certainty < 0.5
  AND layer = 'domain'
ORDER BY certainty ASC;

-- ============================================================================
-- SECTION: Specialized Edge Tables for Causal and Temporal Relations
-- ============================================================================

CREATE TABLE causes_edges (
    id INTEGER PRIMARY KEY,
    cause_id INTEGER NOT NULL,
    effect_id INTEGER NOT NULL,
    causal_strength DOUBLE,
    learned_at TIMESTAMP,
    expired_at TIMESTAMP,
    layer VARCHAR,
    context VARCHAR
);

CREATE TABLE temporal_edges (
    id INTEGER PRIMARY KEY,
    event_id INTEGER NOT NULL,
    time_id INTEGER NOT NULL,
    relation_type VARCHAR,  -- 'Before', 'After', 'During'
    learned_at TIMESTAMP,
    expired_at TIMESTAMP,
    layer VARCHAR,
    context VARCHAR
);

CREATE TABLE valid_from_edges (
    id INTEGER PRIMARY KEY,
    entity_id INTEGER NOT NULL,
    valid_start TIMESTAMP,
    valid_end TIMESTAMP,
    learned_at TIMESTAMP,
    expired_at TIMESTAMP
);

-- ============================================================================
-- SECTION: The Time Tree
-- ============================================================================

CREATE TABLE time_year (
    id INTEGER PRIMARY KEY,
    year INTEGER UNIQUE,
    starts_at TIMESTAMP,
    ends_at TIMESTAMP
);

CREATE TABLE time_month (
    id INTEGER PRIMARY KEY,
    year_id INTEGER REFERENCES time_year(id),
    month INTEGER,
    starts_at TIMESTAMP,
    ends_at TIMESTAMP
);

CREATE TABLE time_week (
    id INTEGER PRIMARY KEY,
    year_id INTEGER REFERENCES time_year(id),
    week_of_year INTEGER,
    starts_at TIMESTAMP,
    ends_at TIMESTAMP
);

CREATE TABLE time_day (
    id INTEGER PRIMARY KEY,
    year_id INTEGER REFERENCES time_year(id),
    date DATE UNIQUE,
    starts_at TIMESTAMP,
    ends_at TIMESTAMP
);

CREATE TABLE contains_edges_time (
    container_id INTEGER NOT NULL,  -- year, month, week, or day
    contained_id INTEGER NOT NULL,  -- the finer granularity
    container_type VARCHAR NOT NULL CHECK (container_type IN ('year', 'month', 'week', 'day')),
    -- A single column cannot reference multiple tables via FK.
    -- Instead, use a discriminator column (container_type) and
    -- validate referential integrity in application code or via
    -- CHECK constraints. The container_type tells you which
    -- time table to join against.
    PRIMARY KEY (container_id, contained_id, container_type)
);

-- ============================================================================
-- SECTION: Abstract Time Nodes
-- ============================================================================

INSERT INTO nodes (id, label, layer) VALUES
    (999001, 'future', 'meta'),
    (999002, 'soon', 'meta'),
    (999003, 'now', 'meta'),
    (999004, 'long_ago', 'meta'),
    (999005, 'never', 'meta');

INSERT INTO leads_to_edges (source_id, target_id, mechanism)
VALUES (1, 999002, 'temporal');  -- Event 1 is happening soon

-- ============================================================================
-- SECTION: Complete Semantic Spacetime DDL
-- ============================================================================

CREATE TABLE nodes (
    id INTEGER PRIMARY KEY,
    label VARCHAR NOT NULL,
    layer VARCHAR NOT NULL CHECK (layer IN ('core', 'domain', 'instance', 'meta')),
    learned_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    expired_at TIMESTAMP,
    context VARCHAR
);

-- Core edge tables (the four fundamental relations)

CREATE TABLE similar_edges (
    id INTEGER PRIMARY KEY,
    from_node_id INTEGER NOT NULL REFERENCES nodes(id),
    to_node_id INTEGER NOT NULL REFERENCES nodes(id),
    similarity DOUBLE,
    method VARCHAR,
    learned_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    expired_at TIMESTAMP,
    layer VARCHAR CHECK (layer IN ('core', 'domain', 'instance', 'meta')),
    context VARCHAR
);

CREATE TABLE contains_edges (
    id INTEGER PRIMARY KEY,
    container_id INTEGER NOT NULL REFERENCES nodes(id),
    contained_id INTEGER NOT NULL REFERENCES nodes(id),
    containment_type VARCHAR,
    weight DOUBLE,
    learned_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    expired_at TIMESTAMP,
    layer VARCHAR CHECK (layer IN ('core', 'domain', 'instance', 'meta')),
    context VARCHAR
);

CREATE TABLE has_property_edges (
    id INTEGER PRIMARY KEY,
    subject_id INTEGER NOT NULL REFERENCES nodes(id),
    property_name VARCHAR NOT NULL,
    property_value VARCHAR NOT NULL,
    certainty DOUBLE,
    learned_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    expired_at TIMESTAMP,
    layer VARCHAR CHECK (layer IN ('core', 'domain', 'instance', 'meta')),
    context VARCHAR
);

CREATE TABLE leads_to_edges (
    id INTEGER PRIMARY KEY,
    source_id INTEGER NOT NULL REFERENCES nodes(id),
    target_id INTEGER NOT NULL REFERENCES nodes(id),
    probability DOUBLE,
    mechanism VARCHAR,
    learned_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    expired_at TIMESTAMP,
    layer VARCHAR CHECK (layer IN ('core', 'domain', 'instance', 'meta')),
    context VARCHAR
);

-- Time tree

CREATE TABLE time_granule (
    id INTEGER PRIMARY KEY,
    label VARCHAR,
    granularity VARCHAR,
    starts_at TIMESTAMP,
    ends_at TIMESTAMP
);

-- ============================================================================
-- SECTION: Temporal Indexing of Semantic Space
-- ============================================================================

CREATE INDEX idx_similar_learned ON similar_edges(learned_at);
CREATE INDEX idx_contains_learned ON contains_edges(learned_at);
CREATE INDEX idx_property_learned ON has_property_edges(learned_at);
CREATE INDEX idx_leads_to_learned ON leads_to_edges(learned_at);
