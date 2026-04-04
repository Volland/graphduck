-- GraphDuck Chapter 16: Triple Stores in DuckDB

-- ============================================================================
-- Section: RDF Triples Data Model - Simple Triple Table
-- ============================================================================

DROP TABLE IF EXISTS triples CASCADE;
CREATE TABLE triples (
  id INTEGER PRIMARY KEY,
  subject VARCHAR NOT NULL,
  predicate VARCHAR NOT NULL,
  object VARCHAR NOT NULL,
  object_type VARCHAR DEFAULT 'uri',  -- 'uri', 'literal_string', 'literal_int', 'literal_double'
  graph_name VARCHAR DEFAULT 'default',
  confidence DOUBLE DEFAULT 1.0,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (subject, predicate, object, graph_name)
);

CREATE INDEX idx_subject ON triples(subject);
CREATE INDEX idx_predicate ON triples(predicate);
CREATE INDEX idx_object ON triples(object);

-- ============================================================================
-- Section: Insert RDF Triples
-- ============================================================================

INSERT INTO triples (subject, predicate, object, object_type) VALUES
('http://example.com/alice', 'http://schema.org/name', 'Alice Smith', 'literal_string'),
('http://example.com/alice', 'http://schema.org/worksAt', 'http://example.com/acme', 'uri'),
('http://example.com/acme', 'http://schema.org/name', 'Acme Corporation', 'literal_string'),
('http://example.com/acme', 'http://schema.org/location', 'New York', 'literal_string'),
('http://example.com/alice', 'http://schema.org/age', '30', 'literal_int');

-- ============================================================================
-- Section: SPARQL Pattern 1 - Simple Triple Match
-- ============================================================================
-- SPARQL: Find all objects where subject is X and predicate is Y.
-- SELECT ?object WHERE {
--   ?x ?p "Alice" .
-- }

-- SQL:
-- SELECT object
-- FROM triples
-- WHERE subject = 'http://example.com/alice'
--   AND predicate = 'http://schema.org/name';

-- ============================================================================
-- Section: SPARQL Pattern 2 - Multiple Triple Patterns (JOIN)
-- ============================================================================
-- SPARQL: Find the location of places where Alice works.
-- SELECT ?location WHERE {
--   <http://example.com/alice> <http://schema.org/worksAt> ?workplace .
--   ?workplace <http://schema.org/location> ?location .
-- }

-- SQL:
-- SELECT t2.object as location
-- FROM triples t1
-- JOIN triples t2 ON t1.object = t2.subject
-- WHERE t1.subject = 'http://example.com/alice'
--   AND t1.predicate = 'http://schema.org/worksAt'
--   AND t2.predicate = 'http://schema.org/location';

-- ============================================================================
-- Section: SPARQL Pattern 3 - Path Queries (Recursive CTE)
-- ============================================================================
-- SPARQL: Find all entities connected to Alice within 2 hops (any predicate).
-- SELECT ?entity WHERE {
--   <http://example.com/alice> ?p1 ?intermediate .
--   ?intermediate ?p2 ?entity .
-- }

-- SQL:
-- WITH RECURSIVE path AS (
--   -- Base: neighbors of Alice
--   SELECT object as entity, 1 as hops
--   FROM triples
--   WHERE subject = 'http://example.com/alice'
--
--   UNION ALL
--
--   -- Recursive: neighbors of neighbors
--   SELECT t.object, path.hops + 1
--   FROM path
--   JOIN triples t ON path.entity = t.subject
--   WHERE path.hops < 2
-- )
-- SELECT DISTINCT entity, hops
-- FROM path
-- ORDER BY hops;

-- ============================================================================
-- Section: SPARQL Pattern 4 - Pattern Matching
-- ============================================================================
-- SPARQL: Find all subjects and objects connected by a "knows" predicate.
-- SELECT ?person1 ?person2 WHERE {
--   ?person1 <http://schema.org/knows> ?person2 .
-- }

-- SQL:
-- SELECT subject as person1, object as person2
-- FROM triples
-- WHERE predicate = 'http://schema.org/knows';

-- ============================================================================
-- Section: SPARQL Pattern 5 - Filtering by Type
-- ============================================================================
-- SPARQL: Find all entities of type Person.
-- SELECT ?person WHERE {
--   ?person a <http://schema.org/Person> .
-- }

-- SQL:
-- SELECT subject as person
-- FROM triples
-- WHERE predicate = 'http://www.w3.org/1999/02/22-rdf-syntax-ns#type'
--   AND object = 'http://schema.org/Person';

-- ============================================================================
-- Section: Named Graphs - Query only trusted triples
-- ============================================================================

-- SELECT subject, predicate, object
-- FROM triples
-- WHERE graph_name = 'trusted'
--   AND predicate = 'http://schema.org/name';

-- -- Combine multiple graphs
-- SELECT subject, predicate, object
-- FROM triples
-- WHERE graph_name IN ('trusted', 'high_confidence')
-- ORDER BY confidence DESC;

-- ============================================================================
-- Section: Resource Table (Alternative Approach 2)
-- ============================================================================

DROP TABLE IF EXISTS resource CASCADE;
CREATE TABLE resource (
  id INTEGER PRIMARY KEY,
  uri VARCHAR UNIQUE NOT NULL,
  type VARCHAR,  -- 'entity', 'class', 'property'
  label VARCHAR,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

DROP TABLE IF EXISTS triple CASCADE;
CREATE TABLE triple (
  id INTEGER PRIMARY KEY,
  subject_id INTEGER NOT NULL REFERENCES resource(id),
  predicate_id INTEGER NOT NULL REFERENCES resource(id),
  object_id INTEGER REFERENCES resource(id),
  object_literal VARCHAR,
  object_type VARCHAR,  -- 'uri', 'literal_string', 'literal_int'
  graph_name VARCHAR DEFAULT 'default',
  confidence DOUBLE DEFAULT 1.0,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_subject_id ON triple(subject_id);
CREATE INDEX idx_predicate_id ON triple(predicate_id);
CREATE INDEX idx_object_id ON triple(object_id);

-- ============================================================================
-- Section: Converting Property Graph Nodes to RDF Triples
-- ============================================================================

-- CREATE TABLE nodes (
--   id INTEGER,
--   node_type VARCHAR,
--   properties MAP(VARCHAR, VARCHAR)
-- );

-- -- Convert property graph nodes to RDF triples (rdf:type)
-- INSERT INTO triples (subject, predicate, object, object_type)
-- SELECT
--   'http://example.com/node_' || id,
--   'http://www.w3.org/1999/02/22-rdf-syntax-ns#type',
--   'http://schema.org/' || node_type,
--   'uri'
-- FROM nodes;

-- -- Convert node properties to RDF triples
-- INSERT INTO triples (subject, predicate, object, object_type)
-- SELECT
--   'http://example.com/node_' || n.id,
--   'http://schema.org/' || key,
--   value,
--   'literal_string'
-- FROM nodes n,
--   LATERAL FLATTEN(n.properties) AS kv(key, value)
-- WHERE key IS NOT NULL;

-- -- Convert edges to RDF triples
-- INSERT INTO triples (subject, predicate, object, object_type)
-- SELECT
--   'http://example.com/node_' || source_id,
--   'http://schema.org/' || relationship_type,
--   'http://example.com/node_' || target_id,
--   'uri'
-- FROM edges;

-- ============================================================================
-- Section: Converting RDF to Property Graph
-- ============================================================================

-- -- Extract nodes from RDF (subjects and objects that are URIs)
-- CREATE TABLE nodes AS
-- WITH all_entities AS (
--   SELECT DISTINCT subject as uri FROM triples
--   UNION
--   SELECT DISTINCT object as uri FROM triples WHERE object_type = 'uri'
-- )
-- SELECT
--   ROW_NUMBER() OVER () as id,
--   ae.uri,
--   (SELECT object FROM triples WHERE subject = ae.uri AND predicate LIKE '%rdf-syntax-ns#type') as node_type
-- FROM all_entities ae;

-- -- Extract edges from RDF
-- CREATE TABLE edges AS
-- SELECT
--   n1.id as source_id,
--   n2.id as target_id,
--   t.predicate as relationship_type,
--   t.confidence as weight
-- FROM triples t
-- JOIN nodes n1 ON t.subject = n1.uri
-- JOIN nodes n2 ON t.object = n2.uri
-- WHERE t.object_type = 'uri';

-- -- Extract properties from RDF literals
-- CREATE TABLE node_properties AS
-- SELECT
--   n.id as node_id,
--   t.predicate as property_name,
--   t.object as property_value
-- FROM triples t
-- JOIN nodes n ON t.subject = n.uri
-- WHERE t.object_type IN ('literal_string', 'literal_int', 'literal_double');

-- ============================================================================
-- Section: Complete Example - Importing an Ontology
-- ============================================================================

-- Create triples table (already created above)

-- Seed ontology
INSERT INTO triples (subject, predicate, object, object_type) VALUES
-- Class hierarchy
('http://schema.org/Person', 'http://www.w3.org/2000/01/rdf-schema#subClassOf', 'http://schema.org/Thing', 'uri'),
('http://schema.org/Organization', 'http://www.w3.org/2000/01/rdf-schema#subClassOf', 'http://schema.org/Thing', 'uri'),

-- Properties
('http://schema.org/name', 'http://www.w3.org/1999/02/22-rdf-syntax-ns#type', 'http://www.w3.org/1999/02/22-rdf-syntax-ns#Property', 'uri'),
('http://schema.org/worksAt', 'http://www.w3.org/1999/02/22-rdf-syntax-ns#type', 'http://www.w3.org/1999/02/22-rdf-syntax-ns#Property', 'uri'),

-- Data instances
('http://example.com/alice', 'http://www.w3.org/1999/02/22-rdf-syntax-ns#type', 'http://schema.org/Person', 'uri'),
('http://example.com/alice', 'http://schema.org/name', 'Alice', 'literal_string'),
('http://example.com/alice', 'http://schema.org/worksAt', 'http://example.com/acme', 'uri'),
('http://example.com/acme', 'http://www.w3.org/1999/02/22-rdf-syntax-ns#type', 'http://schema.org/Organization', 'uri'),
('http://example.com/acme', 'http://schema.org/name', 'Acme Corp', 'literal_string');

-- ============================================================================
-- Section: Example Queries
-- ============================================================================

-- Query 1: Find all people
SELECT DISTINCT subject as person
FROM triples
WHERE predicate = 'http://www.w3.org/1999/02/22-rdf-syntax-ns#type'
  AND object = 'http://schema.org/Person';

-- Query 2: Find where Alice works
SELECT t2.object as workplace
FROM triples t1
JOIN triples t2 ON t1.object = t2.subject
WHERE t1.subject = 'http://example.com/alice'
  AND t1.predicate = 'http://schema.org/worksAt'
  AND t2.predicate = 'http://schema.org/name';

-- Query 3: Ontology - what properties apply to Person?
SELECT DISTINCT p.subject as property
FROM triples p
WHERE p.predicate = 'http://www.w3.org/2000/01/rdf-schema#domain'
  AND p.object = 'http://schema.org/Person';
