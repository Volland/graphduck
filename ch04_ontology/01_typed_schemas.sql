-- GraphDuck Chapter 4: Typed Graphs and Ontologies

-- ============================================================================
-- SECTION 1: Single-Type Node Tables
-- ============================================================================

DROP TABLE IF EXISTS Person;
DROP TABLE IF EXISTS City;
DROP TABLE IF EXISTS Event;
DROP TABLE IF EXISTS Fact;

CREATE TABLE Person (
  id INTEGER PRIMARY KEY,
  name VARCHAR NOT NULL,
  birth_date DATE,
  country VARCHAR
);

CREATE TABLE City (
  id INTEGER PRIMARY KEY,
  name VARCHAR NOT NULL,
  population INTEGER,
  country VARCHAR NOT NULL
);

CREATE TABLE Event (
  id INTEGER PRIMARY KEY,
  name VARCHAR NOT NULL,
  start_time TIMESTAMP NOT NULL,
  end_time TIMESTAMP,
  location_id INTEGER REFERENCES City(id)
);

CREATE TABLE Fact (
  id INTEGER PRIMARY KEY,
  statement VARCHAR NOT NULL,
  confidence DOUBLE CHECK (confidence >= 0 AND confidence <= 1),
  created_date DATE NOT NULL
);

-- ============================================================================
-- SECTION 2: Adding Ontological Constraints
-- ============================================================================

DROP TABLE IF EXISTS Person;

CREATE TABLE Person (
  id INTEGER PRIMARY KEY GENERATED ALWAYS AS IDENTITY,
  name VARCHAR NOT NULL CHECK (LENGTH(name) > 0),
  email VARCHAR UNIQUE,
  birth_date DATE CHECK (birth_date <= CURRENT_DATE),
  gender VARCHAR CHECK (gender IN ('M', 'F', 'Other', 'Unknown')),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- SECTION 3: Homogeneous Edges - Single Edge Type per Table
-- ============================================================================

DROP TABLE IF EXISTS KNOWS;
DROP TABLE IF EXISTS LIVES_IN;
DROP TABLE IF EXISTS ATTENDS;

CREATE TABLE KNOWS (
  source_id INTEGER NOT NULL REFERENCES Person(id),
  target_id INTEGER NOT NULL REFERENCES Person(id),
  strength DOUBLE CHECK (strength >= 0 AND strength <= 1),
  since DATE,
  PRIMARY KEY (source_id, target_id)
);

CREATE TABLE LIVES_IN (
  person_id INTEGER NOT NULL REFERENCES Person(id),
  city_id INTEGER NOT NULL REFERENCES City(id),
  from_date DATE,
  to_date DATE,
  PRIMARY KEY (person_id, city_id, from_date)
);

CREATE TABLE ATTENDS (
  person_id INTEGER NOT NULL REFERENCES Person(id),
  event_id INTEGER NOT NULL REFERENCES Event(id),
  role VARCHAR,
  PRIMARY KEY (person_id, event_id)
);

-- ============================================================================
-- SECTION 4: Polymorphic Edges - Single Table for Multiple Relationship Types
-- ============================================================================

DROP TABLE IF EXISTS RelatedTo;

CREATE TABLE RelatedTo (
  source_id INTEGER NOT NULL,
  source_type VARCHAR NOT NULL,
  target_id INTEGER NOT NULL,
  target_type VARCHAR NOT NULL,
  relationship_type VARCHAR NOT NULL,
  properties JSON,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (source_id, source_type, target_id, target_type, relationship_type)
);

-- Enforce that only allowed relationship types exist
ALTER TABLE RelatedTo ADD CONSTRAINT valid_relationship
  CHECK (relationship_type IN ('KNOWS', 'AUTHORED', 'CAUSED', 'SIMILAR_TO', 'LEADS_TO'));

-- ============================================================================
-- SECTION 5: Polymorphic Edges with Type Constraints
-- ============================================================================

DROP TABLE IF EXISTS EdgeConstraints;

CREATE TABLE EdgeConstraints (
  relationship_type VARCHAR PRIMARY KEY,
  allowed_source_types VARCHAR[],
  allowed_target_types VARCHAR[]
);

INSERT INTO EdgeConstraints VALUES
  ('KNOWS', ['Person'], ['Person']),
  ('AUTHORED', ['Person'], ['Fact']),
  ('CAUSED', ['Event'], ['Fact']),
  ('SIMILAR_TO', ['Fact', 'Event'], ['Fact', 'Event']),
  ('LEADS_TO', ['Event'], ['Event']);

-- ============================================================================
-- SECTION 6: ENUM Types for Controlled Vocabularies
-- ============================================================================

DROP TYPE IF EXISTS node_label;
DROP TYPE IF EXISTS edge_label;
DROP TYPE IF EXISTS layer_type;

CREATE TYPE node_label AS ENUM ('Person', 'City', 'Event', 'Fact', 'Concept');
CREATE TYPE edge_label AS ENUM ('KNOWS', 'LIVES_IN', 'ATTENDS', 'AUTHORED', 'CAUSED', 'SIMILAR_TO', 'LEADS_TO');
CREATE TYPE layer_type AS ENUM ('core', 'domain', 'instance', 'meta');

DROP TABLE IF EXISTS Person;
DROP TABLE IF EXISTS RelatedTo;

CREATE TABLE Person (
  id INTEGER PRIMARY KEY,
  name VARCHAR NOT NULL,
  label node_label NOT NULL DEFAULT 'Person',
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE RelatedTo (
  source_id INTEGER NOT NULL,
  target_id INTEGER NOT NULL,
  relationship_type edge_label NOT NULL,
  layer layer_type DEFAULT 'instance',
  properties JSON
);

-- ============================================================================
-- SECTION 7: ENUM Mutable approach during prototyping
-- ============================================================================

DROP TABLE IF EXISTS edges;

CREATE TABLE edges (
  relationship_type VARCHAR NOT NULL CHECK (relationship_type IN ('KNOWS', 'AUTHORED', 'CAUSED'))
);

-- Convert to ENUM once stable
DROP TYPE IF EXISTS edge_label;
CREATE TYPE edge_label AS ENUM ('KNOWS', 'AUTHORED', 'CAUSED');
ALTER TABLE edges ALTER COLUMN relationship_type TYPE edge_label;

-- ============================================================================
-- SECTION 8: STRUCT Types for Typed Nested Properties
-- ============================================================================

DROP TABLE IF EXISTS Event;

CREATE TABLE Event (
  id INTEGER PRIMARY KEY,
  name VARCHAR NOT NULL,
  time_range STRUCT(start_time TIMESTAMP, end_time TIMESTAMP),
  location STRUCT(
    city VARCHAR,
    coordinates STRUCT(lat DOUBLE, lon DOUBLE)
  ),
  metadata JSON  -- truly dynamic properties still use JSON
);

-- Insert using struct literals
INSERT INTO Event VALUES (
  1,
  'SIGMOD 2025',
  {start_time: TIMESTAMP '2025-06-22 09:00:00', end_time: TIMESTAMP '2025-06-27 17:00:00'},
  {city: 'Berlin', coordinates: {lat: 52.5200, lon: 13.4050}},
  '{"track": "graph databases"}'
);

-- Access struct fields with dot notation
SELECT
  name,
  time_range.start_time,
  location.city,
  location.coordinates.lat
FROM Event
WHERE location.city = 'Berlin';

-- ============================================================================
-- SECTION 9: STRUCT Before (JSON property bag) vs. After (STRUCT)
-- ============================================================================

DROP TABLE IF EXISTS nodes;

-- BEFORE: JSON property bag (common in Chapters 1-3)
CREATE TABLE nodes (
  id INTEGER PRIMARY KEY,
  label VARCHAR,
  properties JSON  -- '{"name": "Alice", "age": 28, "email": "alice@example.com"}'
);

-- Accessing requires JSON extraction: properties->>'name'
-- No type checking, no compression, no predicate pushdown

-- AFTER: STRUCT replaces the fixed-shape portion
DROP TABLE IF EXISTS nodes;

CREATE TABLE nodes (
  id INTEGER PRIMARY KEY,
  label VARCHAR,
  core_props STRUCT(name VARCHAR, age INTEGER, email VARCHAR),
  extra JSON  -- only truly dynamic properties remain in JSON
);

-- Accessing is native: core_props.name
-- Type-checked, compressed, predicate pushdown works

-- ============================================================================
-- SECTION 10: STRUCT Value creation in a query
-- ============================================================================

DROP TABLE IF EXISTS t;

-- Type declaration in CREATE TABLE: use STRUCT(...)
CREATE TABLE t (col STRUCT(x INTEGER, y INTEGER));

-- Value creation in a query: use struct_pack() or literal syntax
INSERT INTO t VALUES ({x: 1, y: 2});
INSERT INTO t VALUES (struct_pack(x := 1, y := 2));  -- equivalent

-- ============================================================================
-- SECTION 11: MAP Types for Dynamic Key-Value Properties
-- ============================================================================

DROP TABLE IF EXISTS Fact;

CREATE TABLE Fact (
  id INTEGER PRIMARY KEY,
  statement VARCHAR NOT NULL,
  tags MAP(VARCHAR, VARCHAR),
  metrics MAP(VARCHAR, DOUBLE),
  confidence DOUBLE
);

INSERT INTO Fact VALUES (
  1,
  'DuckDB supports graph modeling',
  MAP {'source': 'observation', 'domain': 'databases', 'author': 'Alice'},
  MAP {'certainty': 0.95, 'relevance': 0.88},
  0.95
);

-- Access by key
SELECT
  statement,
  tags['source'] AS source,
  metrics['certainty'] AS certainty
FROM Fact
WHERE tags['domain'] = 'databases';

-- ============================================================================
-- SECTION 12: UNION Types for Polymorphic Nodes
-- ============================================================================

DROP TABLE IF EXISTS graph_nodes;

CREATE TABLE graph_nodes (
  id INTEGER PRIMARY KEY,
  label VARCHAR NOT NULL,
  properties UNION(
    person STRUCT(name VARCHAR, age INTEGER, email VARCHAR),
    city STRUCT(name VARCHAR, population INTEGER, country VARCHAR),
    event STRUCT(name VARCHAR, start_time TIMESTAMP, end_time TIMESTAMP),
    fact STRUCT(statement VARCHAR, confidence DOUBLE)
  )
);

-- Insert different node types into the same table
INSERT INTO graph_nodes VALUES
  (1, 'Person', union_value(person := {name: 'Alice', age: 28, email: 'alice@example.com'})),
  (2, 'City',   union_value(city := {name: 'Berlin', population: 3748148, country: 'Germany'})),
  (3, 'Event',  union_value(event := {name: 'SIGMOD 2025', start_time: TIMESTAMP '2025-06-22', end_time: TIMESTAMP '2025-06-27'})),
  (4, 'Fact',   union_value(fact := {statement: 'Graphs are relational', confidence: 0.99}));

-- Access the active variant
SELECT
  id,
  label,
  union_tag(properties) AS active_type,
  -- Extract specific variant (returns NULL if wrong type)
  properties.person.name AS person_name,
  properties.city.population AS city_pop,
  properties.fact.confidence AS fact_conf
FROM graph_nodes;

-- Filter to specific type
SELECT id, properties.person.name, properties.person.age
FROM graph_nodes
WHERE union_tag(properties) = 'person';

-- ============================================================================
-- SECTION 13: Performance Benchmark - JSON vs. Native Column Access
-- ============================================================================

DROP TABLE IF EXISTS nodes_json;
DROP TABLE IF EXISTS nodes_typed;

-- JSON approach
CREATE TABLE nodes_json AS
SELECT
  i AS id,
  json_object('name', 'person_' || i, 'age', (i % 80) + 18, 'score', random()) AS properties
FROM generate_series(1, 1000000) t(i);

-- Native column approach
CREATE TABLE nodes_typed AS
SELECT
  i AS id,
  'person_' || i AS name,
  (i % 80) + 18 AS age,
  random() AS score
FROM generate_series(1, 1000000) t(i);

-- Query 1: Filter + aggregate (JSON)
SELECT COUNT(*), AVG(CAST(properties->>'age' AS INTEGER))
FROM nodes_json
WHERE CAST(properties->>'age' AS INTEGER) > 50;
-- Requires: JSON parse → string extraction → cast → comparison, per row

-- Query 2: Same query (native columns)
SELECT COUNT(*), AVG(age)
FROM nodes_typed
WHERE age > 50;
-- Requires: integer comparison, columnar scan, SIMD-accelerated aggregation

-- ============================================================================
-- SECTION 14: Wiring Matrix - Allowed Connections
-- ============================================================================

DROP TABLE IF EXISTS WiringMatrix;

CREATE TABLE WiringMatrix (
  relationship VARCHAR NOT NULL,
  source_type VARCHAR NOT NULL,
  target_type VARCHAR NOT NULL,
  PRIMARY KEY (relationship, source_type, target_type)
);

INSERT INTO WiringMatrix VALUES
  ('KNOWS', 'Person', 'Person'),
  ('LIVES_IN', 'Person', 'City'),
  ('ATTENDS', 'Person', 'Event'),
  ('AUTHORED', 'Person', 'Fact'),
  ('CAUSED', 'Event', 'Fact'),
  ('SIMILAR_TO', 'Fact', 'Fact'),
  ('LEADS_TO', 'Event', 'Event');

-- ============================================================================
-- SECTION 15: Validate at insert time using a subquery (wiring matrix)
-- ============================================================================

-- Insert only if the edge respects the wiring matrix
INSERT INTO RelatedTo (source_id, source_type, target_id, target_type, relationship_type, properties)
SELECT ?, ?, ?, ?, ?, ?
WHERE EXISTS (
    SELECT 1 FROM WiringMatrix
    WHERE relationship = ?
    AND source_type = ?
    AND target_type = ?
);

-- ============================================================================
-- SECTION 16: Validate at query time with CTEs
-- ============================================================================

WITH valid_edges AS (
  SELECT * FROM RelatedTo
  WHERE EXISTS (
    SELECT 1 FROM WiringMatrix w
    WHERE w.relationship = RelatedTo.relationship_type
    AND w.source_type = RelatedTo.source_type
    AND w.target_type = RelatedTo.target_type
  )
)
SELECT * FROM valid_edges;

-- ============================================================================
-- SECTION 17: Complete Knowledge Graph Ontology
-- ============================================================================

DROP TABLE IF EXISTS Person;
DROP TABLE IF EXISTS City;
DROP TABLE IF EXISTS TimeNode;
DROP TABLE IF EXISTS Fact;
DROP TABLE IF EXISTS Event;
DROP TABLE IF EXISTS Contains;
DROP TABLE IF EXISTS LeadsTo;
DROP TABLE IF EXISTS Similar;
DROP TABLE IF EXISTS OccursAt;

-- Entity types
CREATE TABLE Person (
  id INTEGER PRIMARY KEY,
  name VARCHAR NOT NULL,
  birth_date DATE CHECK (birth_date <= CURRENT_DATE)
);

CREATE TABLE City (
  id INTEGER PRIMARY KEY,
  name VARCHAR NOT NULL,
  country VARCHAR NOT NULL
);

CREATE TABLE TimeNode (
  id INTEGER PRIMARY KEY,
  time_type VARCHAR CHECK (time_type IN ('Year', 'Month', 'Day', 'Instant')),
  year INTEGER,
  month INTEGER CHECK (month BETWEEN 1 AND 12),
  day INTEGER CHECK (day BETWEEN 1 AND 31),
  timestamp TIMESTAMP
);

-- Fact and Event entities
CREATE TABLE Fact (
  id INTEGER PRIMARY KEY,
  statement VARCHAR NOT NULL,
  confidence DOUBLE CHECK (confidence BETWEEN 0 AND 1)
);

CREATE TABLE Event (
  id INTEGER PRIMARY KEY,
  name VARCHAR NOT NULL,
  description VARCHAR
);

-- Relationships
CREATE TABLE Contains (
  source_id INTEGER NOT NULL,
  source_type VARCHAR NOT NULL,
  target_id INTEGER NOT NULL,
  target_type VARCHAR NOT NULL
);

CREATE TABLE LeadsTo (
  source_id INTEGER NOT NULL,
  target_id INTEGER NOT NULL,
  event_id INTEGER NOT NULL REFERENCES Event(id)
);

CREATE TABLE Similar (
  fact_id_1 INTEGER NOT NULL REFERENCES Fact(id),
  fact_id_2 INTEGER NOT NULL REFERENCES Fact(id),
  similarity_score DOUBLE CHECK (similarity_score BETWEEN 0 AND 1)
);

CREATE TABLE OccursAt (
  event_id INTEGER NOT NULL REFERENCES Event(id),
  time_id INTEGER NOT NULL REFERENCES TimeNode(id),
  PRIMARY KEY (event_id, time_id)
);
