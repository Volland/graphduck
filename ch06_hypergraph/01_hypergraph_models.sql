-- GraphDuck Chapter 6: Hypergraphs — Beyond Binary Relationships

-- ====================================================================
-- SECTION: Bipartite Hypergraph Schema
-- The most practical way to model hypergraphs in a relational database
-- ====================================================================

CREATE TABLE entities (
    id INTEGER PRIMARY KEY,
    label VARCHAR,
    type VARCHAR,
    properties JSON
);

CREATE TABLE hyperedges (
    id INTEGER PRIMARY KEY,
    label VARCHAR,
    type VARCHAR,
    properties JSON
);

CREATE TABLE participates (
    hyperedge_id INTEGER REFERENCES hyperedges(id),
    entity_id INTEGER REFERENCES entities(id),
    role VARCHAR,
    position INTEGER,
    PRIMARY KEY (hyperedge_id, entity_id)
);


-- ====================================================================
-- SECTION: Querying Hypergraphs - Co-Participants
-- Who participated in the same meeting as Alice?
-- ====================================================================

SELECT DISTINCT e2.label
FROM participates p1
JOIN entities e1 ON p1.entity_id = e1.id
JOIN hyperedges h ON p1.hyperedge_id = h.id
JOIN participates p2 ON h.id = p2.hyperedge_id
JOIN entities e2 ON p2.entity_id = e2.id
WHERE e1.label = 'Alice'
  AND e2.id != e1.id
  AND h.type = 'meeting';


-- ====================================================================
-- SECTION: Querying Hypergraphs - N-ary Relationships
-- What are all the hyperedges involving Alice, grouped by arity?
-- ====================================================================

SELECT h.id, h.label, h.type, COUNT(p.entity_id) as arity
FROM hyperedges h
JOIN participates p ON h.id = p.hyperedge_id
JOIN entities e ON p.entity_id = e.id
WHERE e.label = 'Alice'
GROUP BY h.id, h.label, h.type
ORDER BY arity DESC;


-- ====================================================================
-- SECTION: Querying Hypergraphs - Type Diversity
-- Find all hyperedges that connect entities from at least 3 different types
-- ====================================================================

SELECT h.id, h.label, COUNT(DISTINCT e.type) as type_diversity
FROM hyperedges h
JOIN participates p ON h.id = p.hyperedge_id
JOIN entities e ON p.entity_id = e.id
GROUP BY h.id, h.label
HAVING COUNT(DISTINCT e.type) >= 3
ORDER BY type_diversity DESC;


-- ====================================================================
-- SECTION: Undirected Hypergraph Model
-- Simple three-table model for undirected hypergraphs
-- ====================================================================

CREATE TABLE nodes (
    id     INTEGER PRIMARY KEY,
    label  VARCHAR NOT NULL
);

CREATE TABLE edges (
    id     INTEGER PRIMARY KEY,
    label  VARCHAR NOT NULL
);

CREATE TABLE edge_to_nodes (
    id      INTEGER PRIMARY KEY,
    edge_id INTEGER NOT NULL REFERENCES edges(id),
    node_id INTEGER NOT NULL REFERENCES nodes(id)
);


-- ====================================================================
-- SECTION: Directed Hypergraph Model - Approach 1: Edge-Node Relations with Direction Flag
-- Add an is_out boolean to the join table
-- ====================================================================

CREATE TABLE nodes_directed (
    id     INTEGER PRIMARY KEY,
    label  VARCHAR NOT NULL
);

CREATE TABLE edges_directed (
    id     INTEGER PRIMARY KEY,
    label  VARCHAR NOT NULL
);

CREATE TABLE edge_to_nodes_directed (
    id      INTEGER PRIMARY KEY,
    edge_id INTEGER NOT NULL REFERENCES edges_directed(id),
    node_id INTEGER NOT NULL REFERENCES nodes_directed(id),
    is_out  BOOLEAN DEFAULT FALSE  -- FALSE = source, TRUE = target
);


-- ====================================================================
-- SECTION: Directed Hypergraph Model - Approach 2: Graph of Nodesets
-- Explicit model introducing nodesets as first-class entities
-- ====================================================================

CREATE TABLE nodes_nodeset (
    id     INTEGER PRIMARY KEY,
    label  VARCHAR NOT NULL
);

CREATE TABLE nodesets (
    id INTEGER PRIMARY KEY
);

CREATE TABLE nodeset_members (
    nodeset_id INTEGER NOT NULL REFERENCES nodesets(id),
    node_id    INTEGER NOT NULL REFERENCES nodes_nodeset(id)
);

CREATE TABLE edges_nodeset (
    id         INTEGER PRIMARY KEY,
    label      VARCHAR NOT NULL,
    source_set INTEGER NOT NULL REFERENCES nodesets(id),
    target_set INTEGER NOT NULL REFERENCES nodesets(id)
);


-- ====================================================================
-- SECTION: Hypergraph with Edges as Nodes
-- The most flexible variant treats edges and nodes as the same kind of thing
-- ====================================================================

CREATE TABLE resources (
    id     INTEGER PRIMARY KEY,
    label  VARCHAR NOT NULL
);

CREATE TABLE relations (
    id         INTEGER PRIMARY KEY,
    resource   INTEGER NOT NULL REFERENCES resources(id),
    contained  INTEGER NOT NULL REFERENCES resources(id)
);


-- ====================================================================
-- SECTION: Complete Research Collaboration Example
-- Papers, authors, institutions, and funding agencies
-- ====================================================================

-- Reset: Create fresh schema for the example
DROP TABLE IF EXISTS participates CASCADE;
DROP TABLE IF EXISTS hyperedges CASCADE;
DROP TABLE IF EXISTS entities CASCADE;

CREATE TABLE entities (
    id INTEGER PRIMARY KEY,
    label VARCHAR,
    type VARCHAR,
    properties JSON
);

CREATE TABLE hyperedges (
    id INTEGER PRIMARY KEY,
    label VARCHAR,
    type VARCHAR,
    properties JSON
);

CREATE TABLE participates (
    hyperedge_id INTEGER REFERENCES hyperedges(id),
    entity_id INTEGER REFERENCES entities(id),
    role VARCHAR,
    position INTEGER,
    PRIMARY KEY (hyperedge_id, entity_id)
);

-- Insert authors
INSERT INTO entities VALUES
    (1, 'Alice Chen', 'researcher', '{"field": "ML"}'),
    (2, 'Bob Smith', 'researcher', '{"field": "Databases"}'),
    (3, 'Carol Johnson', 'researcher', '{"field": "ML"}');

-- Insert institutions
INSERT INTO entities VALUES
    (101, 'MIT', 'institution', '{"country": "USA"}'),
    (102, 'Stanford', 'institution', '{"country": "USA"}');

-- Insert funding agencies
INSERT INTO entities VALUES
    (201, 'NSF', 'funder', '{"type": "government"}'),
    (202, 'DARPA', 'funder', '{"type": "government"}');

-- Insert a paper hyperedge
INSERT INTO hyperedges VALUES
    (1001, 'Graph Hyperedges in Databases', 'paper',
     '{"year": 2024, "venue": "SIGMOD", "doi": "10.1145/..."}');

-- Record participation
INSERT INTO participates VALUES
    (1001, 1, 'author', 1),
    (1001, 2, 'author', 2),
    (1001, 3, 'author', 3),
    (1001, 101, 'affiliation', NULL),
    (1001, 102, 'affiliation', NULL),
    (1001, 201, 'funder', NULL),
    (1001, 202, 'funder', NULL);

-- Query: All people affiliated with institutions that funded this paper
SELECT DISTINCT e_researcher.label as researcher
FROM hyperedges h
JOIN participates p_author ON h.id = p_author.hyperedge_id
JOIN entities e_researcher ON p_author.entity_id = e_researcher.id
JOIN participates p_inst ON h.id = p_inst.hyperedge_id
JOIN entities e_inst ON p_inst.entity_id = e_inst.id
JOIN participates p_fund ON h.id = p_fund.hyperedge_id
JOIN entities e_fund ON p_fund.entity_id = e_fund.id
WHERE h.label = 'Graph Hyperedges in Databases'
  AND p_author.role = 'author'
  AND p_inst.role = 'affiliation'
  AND p_fund.role = 'funder'
  AND e_researcher.type = 'researcher'
  AND e_inst.type = 'institution'
  AND e_fund.type = 'funder';


-- ====================================================================
-- SECTION: DuckPGQ Property Graph Modeling (Requires DuckPGQ Extension)
-- Note: Uncomment and run only if DuckPGQ is installed
-- ====================================================================

-- In DuckPGQ, a hyperedge becomes a special node type
-- CREATE TABLE nodes_pgq (
--     id INTEGER PRIMARY KEY,
--     label VARCHAR,
--     node_type VARCHAR,  -- 'entity' or 'hyperedge'
--     properties JSON
-- );

-- CREATE TABLE edges_pgq (
--     source_id INTEGER REFERENCES nodes_pgq(id),
--     target_id INTEGER REFERENCES nodes_pgq(id),
--     edge_type VARCHAR,  -- 'participates' or other relationship
--     role VARCHAR,
--     position INTEGER
-- );

-- DuckPGQ patterns can then match participation paths:
-- SELECT e1.label, e2.label
-- FROM nodes e1, nodes e2, nodes h
-- WHERE h.node_type = 'hyperedge'
--   AND h.id = e1->participates->REVERT->e2;
