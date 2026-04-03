-- GraphDuck Example 8: Agent Memory Ontology
-- Complete DDL for a comprehensive agent memory system.
-- Supports entities, facts, events, memories, and all edge types.

-- Core Entity Types
CREATE TABLE Entity (
    id INTEGER PRIMARY KEY,
    name VARCHAR,
    entity_type VARCHAR,  -- 'person', 'place', 'concept', 'object', 'event'
    description VARCHAR,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    last_updated TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE Fact (
    id INTEGER PRIMARY KEY,
    subject_id INTEGER,
    predicate VARCHAR,
    object_id INTEGER,
    certainty FLOAT DEFAULT 1.0,  -- 0-1 confidence
    source VARCHAR,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (subject_id) REFERENCES Entity(id),
    FOREIGN KEY (object_id) REFERENCES Entity(id)
);

CREATE TABLE Event (
    id INTEGER PRIMARY KEY,
    name VARCHAR,
    description VARCHAR,
    timestamp TIMESTAMP,
    location_id INTEGER,
    entities TEXT,  -- JSON array of entity IDs involved
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (location_id) REFERENCES Entity(id)
);

CREATE TABLE Memory (
    id INTEGER PRIMARY KEY,
    event_id INTEGER,
    event_type VARCHAR,  -- 'episodic', 'semantic', 'procedural'
    significance FLOAT DEFAULT 0.5,  -- 0-1 importance score
    emotional_valence FLOAT DEFAULT 0.0,  -- -1 to 1 (negative to positive)
    emotions TEXT,  -- JSON array of emotion labels
    retention_decay FLOAT DEFAULT 1.0,  -- Decreases over time
    last_recalled TIMESTAMP,
    recall_count INTEGER DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (event_id) REFERENCES Event(id)
);

-- Time System
CREATE TABLE Time (
    id INTEGER PRIMARY KEY,
    timestamp TIMESTAMP UNIQUE,
    year INTEGER,
    month INTEGER,
    day INTEGER,
    hour INTEGER,
    minute INTEGER,
    second INTEGER,
    day_of_week VARCHAR,
    is_abstract BOOLEAN DEFAULT FALSE  -- Abstract times for qualitative reasoning
);

-- Edge-based relationships (Metagraph structure)
CREATE TABLE EdgeNode (
    id INTEGER PRIMARY KEY,
    type VARCHAR,  -- 'Similar', 'Contains', 'HasProperty', 'LeadsTo', 'Contradicts'
    source_type VARCHAR,
    target_type VARCHAR,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Participation tables (hypergraph connections)
CREATE TABLE EntityParticipation (
    edge_id INTEGER,
    entity_id INTEGER,
    role VARCHAR,
    position INTEGER DEFAULT 0,
    PRIMARY KEY (edge_id, entity_id),
    FOREIGN KEY (edge_id) REFERENCES EdgeNode(id),
    FOREIGN KEY (entity_id) REFERENCES Entity(id)
);

CREATE TABLE FactParticipation (
    edge_id INTEGER,
    fact_id INTEGER,
    role VARCHAR,
    PRIMARY KEY (edge_id, fact_id),
    FOREIGN KEY (edge_id) REFERENCES EdgeNode(id),
    FOREIGN KEY (fact_id) REFERENCES Fact(id)
);

CREATE TABLE EventParticipation (
    edge_id INTEGER,
    event_id INTEGER,
    role VARCHAR,
    PRIMARY KEY (edge_id, event_id),
    FOREIGN KEY (edge_id) REFERENCES EdgeNode(id),
    FOREIGN KEY (event_id) REFERENCES Event(id)
);

-- Wiring/Connection tables
CREATE TABLE EntityToEntity (
    edge_id INTEGER PRIMARY KEY,
    source_id INTEGER,
    target_id INTEGER,
    FOREIGN KEY (edge_id) REFERENCES EdgeNode(id),
    FOREIGN KEY (source_id) REFERENCES Entity(id),
    FOREIGN KEY (target_id) REFERENCES Entity(id)
);

CREATE TABLE FactToFact (
    edge_id INTEGER PRIMARY KEY,
    source_id INTEGER,
    target_id INTEGER,
    FOREIGN KEY (edge_id) REFERENCES EdgeNode(id),
    FOREIGN KEY (source_id) REFERENCES Fact(id),
    FOREIGN KEY (target_id) REFERENCES Fact(id)
);

CREATE TABLE EventToEvent (
    edge_id INTEGER PRIMARY KEY,
    source_id INTEGER,
    target_id INTEGER,
    FOREIGN KEY (edge_id) REFERENCES EdgeNode(id),
    FOREIGN KEY (source_id) REFERENCES Event(id),
    FOREIGN KEY (target_id) REFERENCES Event(id)
);

CREATE TABLE MemoryToMemory (
    edge_id INTEGER PRIMARY KEY,
    source_id INTEGER,
    target_id INTEGER,
    FOREIGN KEY (edge_id) REFERENCES EdgeNode(id),
    FOREIGN KEY (source_id) REFERENCES Memory(id),
    FOREIGN KEY (target_id) REFERENCES Memory(id)
);

-- Cross-type connections
CREATE TABLE EntityToFact (
    edge_id INTEGER PRIMARY KEY,
    entity_id INTEGER,
    fact_id INTEGER,
    FOREIGN KEY (edge_id) REFERENCES EdgeNode(id),
    FOREIGN KEY (entity_id) REFERENCES Entity(id),
    FOREIGN KEY (fact_id) REFERENCES Fact(id)
);

CREATE TABLE EventToMemory (
    edge_id INTEGER PRIMARY KEY,
    event_id INTEGER,
    memory_id INTEGER,
    FOREIGN KEY (edge_id) REFERENCES EdgeNode(id),
    FOREIGN KEY (event_id) REFERENCES Event(id),
    FOREIGN KEY (memory_id) REFERENCES Memory(id)
);

-- Temporal connections
CREATE TABLE TimelineNode (
    time_id INTEGER PRIMARY KEY,
    entity_id INTEGER,
    timestamp TIMESTAMP,
    event_description VARCHAR,
    FOREIGN KEY (time_id) REFERENCES Time(id),
    FOREIGN KEY (entity_id) REFERENCES Entity(id)
);

-- Vector embeddings for semantic search
CREATE TABLE EntityEmbedding (
    entity_id INTEGER PRIMARY KEY,
    embedding FLOAT[384],
    embedding_timestamp TIMESTAMP,
    FOREIGN KEY (entity_id) REFERENCES Entity(id)
);

CREATE TABLE FactEmbedding (
    fact_id INTEGER PRIMARY KEY,
    embedding FLOAT[384],
    embedding_timestamp TIMESTAMP,
    FOREIGN KEY (fact_id) REFERENCES Fact(id)
);

-- Create indexes for performance
CREATE INDEX idx_entity_type ON Entity(entity_type);
CREATE INDEX idx_fact_subject ON Fact(subject_id);
CREATE INDEX idx_fact_object ON Fact(object_id);
CREATE INDEX idx_event_timestamp ON Event(timestamp);
CREATE INDEX idx_memory_significance ON Memory(significance);
CREATE INDEX idx_memory_event ON Memory(event_id);
CREATE INDEX idx_time_timestamp ON Time(timestamp);
CREATE INDEX idx_edgenode_type ON EdgeNode(type);

-- Generate time tree (abstract time nodes)
-- Create temporal nodes for demonstration
INSERT INTO Time
SELECT
    ROW_NUMBER() OVER (ORDER BY t.day) as id,
    t.timestamp,
    YEAR(t.timestamp) as year,
    MONTH(t.timestamp) as month,
    DAY(t.timestamp) as day,
    HOUR(t.timestamp) as hour,
    MINUTE(t.timestamp) as minute,
    SECOND(t.timestamp) as second,
    DAYOFWEEKNAME(t.timestamp) as day_of_week,
    FALSE as is_abstract
FROM (
    SELECT * FROM (
        SELECT CAST(CURRENT_TIMESTAMP - INTERVAL (i) DAY as TIMESTAMP) as timestamp
        FROM generate_series(0, 30) as gs(i)
    )
) t
ON CONFLICT DO NOTHING;

-- Sample data: Create entities for a simple agent memory scenario
INSERT INTO Entity VALUES
    (1, 'Alice', 'person', 'A colleague'),
    (2, 'Bob', 'person', 'A project lead'),
    (3, 'Project X', 'object', 'New product initiative'),
    (4, 'Meeting Room A', 'place', 'Office meeting space'),
    (5, 'Deadline', 'concept', 'Project completion date');

-- Sample facts
INSERT INTO Fact VALUES
    (1, 1, 'name', 1, 1.0, 'agent_observation', CURRENT_TIMESTAMP),
    (2, 3, 'status', 3, 0.95, 'team_communication', CURRENT_TIMESTAMP),
    (3, 2, 'role', 2, 1.0, 'organization_data', CURRENT_TIMESTAMP);

-- Sample events
INSERT INTO Event VALUES
    (1, 'Team Meeting', 'Discussed Project X timeline', CURRENT_TIMESTAMP - INTERVAL 1 DAY, 4, '[1, 2, 3]'),
    (2, 'Status Update', 'Project X milestone completed', CURRENT_TIMESTAMP, NULL, '[3]');

-- Sample memories
INSERT INTO Memory VALUES
    (1, 1, 'episodic', 0.8, 0.5, '["positive", "informative"]', 0.95, NULL, 0),
    (2, 2, 'semantic', 0.9, 0.3, '["neutral"]', 0.98, NULL, 0);

-- Insert edge nodes
INSERT INTO EdgeNode VALUES
    (1, 'Similar', 'entity', 'entity', CURRENT_TIMESTAMP),
    (2, 'Contains', 'entity', 'entity', CURRENT_TIMESTAMP),
    (3, 'HasProperty', 'entity', 'concept', CURRENT_TIMESTAMP),
    (4, 'LeadsTo', 'event', 'event', CURRENT_TIMESTAMP);

-- Sample entity relationships
INSERT INTO EntityToEntity VALUES
    (1, 1, 2);  -- Alice is similar to Bob (both colleagues)

-- Display ontology structure
SELECT 'Agent Memory Ontology DDL Created' as status;
SELECT '';
SELECT 'Entity count:' as metric;
SELECT COUNT(*) FROM Entity;

SELECT '';
SELECT 'Fact count:' as metric;
SELECT COUNT(*) FROM Fact;

SELECT '';
SELECT 'Event count:' as metric;
SELECT COUNT(*) FROM Event;

SELECT '';
SELECT 'Memory count:' as metric;
SELECT COUNT(*) FROM Memory;

SELECT '';
SELECT 'Edge types available:' as info;
SELECT DISTINCT type FROM EdgeNode;

SELECT '';
SELECT 'Sample entities:' as data;
SELECT id, name, entity_type FROM Entity ORDER BY id;

SELECT '';
SELECT 'Sample facts:' as data;
SELECT id, subject_id, predicate, object_id, certainty FROM Fact;

SELECT '';
SELECT 'Sample events:' as data;
SELECT id, name, timestamp FROM Event;

SELECT '';
SELECT 'Sample memories:' as data;
SELECT id, event_id, event_type, significance, emotional_valence FROM Memory;

SELECT '';
SELECT 'Ontology Statistics:' as stats;
SELECT
    'Total Entity Records' as metric,
    COUNT(*) as value
FROM Entity
UNION ALL
SELECT 'Total Fact Records', COUNT(*) FROM Fact
UNION ALL
SELECT 'Total Event Records', COUNT(*) FROM Event
UNION ALL
SELECT 'Total Memory Records', COUNT(*) FROM Memory
UNION ALL
SELECT 'Total Edge Types', COUNT(DISTINCT type) FROM EdgeNode
UNION ALL
SELECT 'Total Time Records', COUNT(*) FROM Time
UNION ALL
SELECT 'Date Range (days)', DATE_DIFF('day', MIN(timestamp), MAX(timestamp)) FROM Time;
