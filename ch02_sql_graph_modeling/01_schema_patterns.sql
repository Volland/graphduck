-- GraphDuck Chapter 2: Graph Modeling in Pure SQL

-- === Simple Adjacency List ===
CREATE TABLE people (
  id INTEGER PRIMARY KEY,
  name VARCHAR,
  email VARCHAR,
  created_at TIMESTAMP
);

CREATE TABLE follows (
  follower_id INTEGER,
  following_id INTEGER,
  PRIMARY KEY (follower_id, following_id),
  FOREIGN KEY (follower_id) REFERENCES people(id),
  FOREIGN KEY (following_id) REFERENCES people(id)
);

-- === Weighted Edge Table with Properties ===
DROP TABLE IF EXISTS edges;
DROP TABLE IF EXISTS nodes;

CREATE TABLE nodes (
  id INTEGER PRIMARY KEY,
  name VARCHAR,
  properties JSON
);

CREATE TABLE edges (
  id INTEGER PRIMARY KEY,
  source INTEGER NOT NULL,
  target INTEGER NOT NULL,
  type VARCHAR NOT NULL,
  weight DECIMAL(10, 4),
  properties JSON,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE(source, target, type),
  FOREIGN KEY (source) REFERENCES nodes(id),
  FOREIGN KEY (target) REFERENCES nodes(id)
);

CREATE INDEX idx_edges_source ON edges(source);
CREATE INDEX idx_edges_target ON edges(target);
CREATE INDEX idx_edges_type ON edges(type);

-- === Multi-Type Nodes with JSON Properties ===
DROP TABLE IF EXISTS edges;
DROP TABLE IF EXISTS nodes;

CREATE TABLE nodes (
  id INTEGER PRIMARY KEY,
  node_type VARCHAR NOT NULL,
  labels VARCHAR[] DEFAULT [],
  properties JSON NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE edges (
  id INTEGER PRIMARY KEY,
  source INTEGER NOT NULL,
  target INTEGER NOT NULL,
  edge_type VARCHAR NOT NULL,
  properties JSON,
  FOREIGN KEY (source) REFERENCES nodes(id),
  FOREIGN KEY (target) REFERENCES nodes(id)
);

CREATE INDEX idx_nodes_type ON nodes(node_type);
CREATE INDEX idx_edges_source_type ON edges(source, edge_type);
CREATE INDEX idx_edges_target_type ON edges(target, edge_type);

-- === Separate Tables Per Node Type ===
DROP TABLE IF EXISTS relationships;
DROP TABLE IF EXISTS organizations;
DROP TABLE IF EXISTS people;

CREATE TABLE people (
  id INTEGER PRIMARY KEY,
  name VARCHAR NOT NULL,
  email VARCHAR,
  age INTEGER
);

CREATE TABLE organizations (
  id INTEGER PRIMARY KEY,
  name VARCHAR NOT NULL,
  industry VARCHAR,
  founded_year INTEGER
);

CREATE TABLE relationships (
  id INTEGER PRIMARY KEY,
  source_id INTEGER NOT NULL,
  source_type VARCHAR NOT NULL,
  target_id INTEGER NOT NULL,
  target_type VARCHAR NOT NULL,
  relationship_type VARCHAR NOT NULL,
  properties JSON,
  CHECK (source_type IN ('person', 'organization')),
  CHECK (target_type IN ('person', 'organization'))
);

-- === Finding All Reachable Nodes (Transitive Closure) ===
DROP TABLE IF EXISTS edges;
DROP TABLE IF EXISTS nodes;

CREATE TABLE nodes (
  id INTEGER PRIMARY KEY,
  name VARCHAR
);

CREATE TABLE edges (
  source INTEGER NOT NULL,
  target INTEGER NOT NULL,
  FOREIGN KEY (source) REFERENCES nodes(id),
  FOREIGN KEY (target) REFERENCES nodes(id)
);

-- Insert sample data for reachability query
INSERT INTO nodes VALUES (1, 'Node 1'), (2, 'Node 2'), (3, 'Node 3'), (4, 'Node 4'), (5, 'Node 5');
INSERT INTO edges VALUES (1, 2), (2, 3), (3, 4), (1, 5);

-- Query: Find all reachable nodes from node 1
WITH RECURSIVE reachable(node_id, path, depth) AS (
  -- Base case: start node with empty path
  SELECT id, ARRAY[id], 0
  FROM nodes
  WHERE id = 1

  UNION ALL

  -- Recursive case: expand to neighbors
  SELECT e.target, r.path || e.target, r.depth + 1
  FROM reachable r
  JOIN edges e ON r.node_id = e.source
  WHERE r.depth < 10  -- limit search depth
    AND NOT (e.target = ANY(r.path))  -- avoid cycles
)
SELECT DISTINCT node_id FROM reachable;

-- === Shortest Path via BFS with Recursive CTE ===
-- Query: Find shortest path between two nodes
WITH RECURSIVE bfs(node_id, path, distance) AS (
  -- Base case: start node
  SELECT id, ARRAY[id], 0
  FROM nodes
  WHERE id = 1

  UNION ALL

  -- Recursive case: expand to unvisited neighbors
  SELECT e.target, b.path || e.target, b.distance + 1
  FROM bfs b
  JOIN edges e ON b.node_id = e.source
  WHERE NOT (e.target = ANY(b.path))  -- visited check
    AND b.distance < 100  -- safety limit
)
SELECT path, distance
FROM bfs
WHERE node_id = 4
LIMIT 1;

-- === Depth-Limited Traversal ===
-- Query: Find all neighbors within N hops
WITH RECURSIVE neighborhood(node_id, depth, parent_id) AS (
  -- Base case: target node
  SELECT id, 0, NULL
  FROM nodes
  WHERE id = 1

  UNION ALL

  -- Recursive case: all neighbors within depth limit
  SELECT e.target, n.depth + 1, n.node_id
  FROM neighborhood n
  JOIN edges e ON n.node_id = e.source
  WHERE n.depth < 2
)
SELECT DISTINCT node_id, depth
FROM neighborhood
ORDER BY depth, node_id;

-- === Cycle Detection ===
-- Query: Identify nodes that are part of cycles
WITH RECURSIVE path_search(source, current, path, has_cycle) AS (
  -- Base case: start from each edge
  SELECT e.source, e.target, ARRAY[e.source, e.target], FALSE
  FROM edges e

  UNION ALL

  -- Recursive case: extend paths and check for cycles
  SELECT ps.source, e.target, ps.path || e.target,
    (e.target = ANY(ps.path))  -- cycle found if target in path
  FROM path_search ps
  JOIN edges e ON ps.current = e.source
  WHERE NOT ps.has_cycle
    AND ps.source != e.target  -- skip self-loops
    AND ARRAY_LENGTH(ps.path, 1) < 100  -- depth limit
)
SELECT DISTINCT source
FROM path_search
WHERE has_cycle;

-- === PageRank in Pure SQL ===
DROP TABLE IF EXISTS pr_nodes;

CREATE TABLE pr_nodes (
  id INTEGER PRIMARY KEY,
  page_rank DECIMAL(10, 6) DEFAULT 1.0
);

-- Insert sample nodes
INSERT INTO pr_nodes (id)
SELECT DISTINCT source FROM edges
UNION
SELECT DISTINCT target FROM edges;

-- Initialize all nodes with equal rank
UPDATE pr_nodes SET page_rank = 1.0 / (SELECT COUNT(*) FROM pr_nodes);

-- Iterative rank calculation (repeat 10-20 times)
WITH ranked_in_edges AS (
  SELECT
    e.target,
    COUNT(*) as in_count
  FROM edges e
  GROUP BY e.target
),
rank_calculation AS (
  SELECT
    n.id,
    0.15 / (SELECT COUNT(*) FROM pr_nodes) +
    0.85 * COALESCE(
      SUM(n_source.page_rank / COALESCE(out_count.out_degree, 1)),
      0
    ) as new_rank
  FROM pr_nodes n
  LEFT JOIN edges e ON n.id = e.target
  LEFT JOIN pr_nodes n_source ON e.source = n_source.id
  LEFT JOIN (
    SELECT source, COUNT(*) as out_degree
    FROM edges
    GROUP BY source
  ) out_count ON e.source = out_count.source
  GROUP BY n.id
)
UPDATE pr_nodes n
SET page_rank = rc.new_rank
FROM rank_calculation rc
WHERE n.id = rc.id;

-- === Community Detection Approximation ===
-- Query: Label propagation for community detection
WITH RECURSIVE label_prop AS (
  -- Initialize each node with its own ID as label
  SELECT id, id as community_label, 1 as iteration
  FROM pr_nodes

  UNION ALL

  -- Propagate most common label from neighbors
  SELECT
    n.id,
    (
      SELECT lp.community_label
      FROM label_prop lp
      WHERE lp.id IN (
        SELECT source FROM edges WHERE target = n.id
        UNION
        SELECT target FROM edges WHERE source = n.id
      )
      AND lp.iteration = (SELECT MAX(iteration) FROM label_prop)
      GROUP BY lp.community_label
      ORDER BY COUNT(*) DESC
      LIMIT 1
    ),
    (SELECT MAX(iteration) FROM label_prop) + 1
  FROM pr_nodes n
  WHERE (SELECT MAX(iteration) FROM label_prop) < 10  -- max iterations
)
SELECT DISTINCT id, community_label
FROM label_prop
WHERE iteration = (SELECT MAX(iteration) FROM label_prop)
ORDER BY community_label, id;

-- === Building a Knowledge Graph ===
DROP TABLE IF EXISTS facts;
DROP TABLE IF EXISTS entities;

CREATE TABLE entities (
  id INTEGER PRIMARY KEY,
  entity_type VARCHAR NOT NULL,
  name VARCHAR NOT NULL,
  description TEXT,
  properties JSON
);

CREATE TABLE facts (
  id INTEGER PRIMARY KEY,
  subject_id INTEGER NOT NULL,
  predicate VARCHAR NOT NULL,
  object_id INTEGER NOT NULL,
  confidence DECIMAL(3, 2),
  created_at TIMESTAMP,
  FOREIGN KEY (subject_id) REFERENCES entities(id),
  FOREIGN KEY (object_id) REFERENCES entities(id)
);

CREATE INDEX idx_facts_subject ON facts(subject_id);
CREATE INDEX idx_facts_object ON facts(object_id);
CREATE INDEX idx_facts_predicate ON facts(predicate);

-- === Populate Knowledge Graph ===
INSERT INTO entities VALUES
  (1, 'Person', 'Alice', 'Lead Engineer', '{"skills": ["Rust", "Python"]}'),
  (2, 'Person', 'Bob', 'Data Scientist', '{"skills": ["Python", "SQL"]}'),
  (3, 'Project', 'DataPipe', 'ETL Framework', '{"language": "Rust"}'),
  (4, 'Technology', 'Rust', 'Programming Language', NULL),
  (5, 'Technology', 'Python', 'Programming Language', NULL);

INSERT INTO facts VALUES
  (1, 1, 'works_on', 3, 0.95, CURRENT_TIMESTAMP),
  (2, 1, 'knows', 4, 0.9, CURRENT_TIMESTAMP),
  (3, 2, 'knows', 5, 0.88, CURRENT_TIMESTAMP),
  (4, 3, 'uses_technology', 4, 0.99, CURRENT_TIMESTAMP),
  (5, 2, 'works_on', 3, 0.92, CURRENT_TIMESTAMP);

-- === Query Knowledge Graph ===
-- Find all technologies used in projects Alice works on
SELECT DISTINCT t.name
FROM facts f1
JOIN entities proj ON f1.object_id = proj.id
JOIN facts f2 ON f2.subject_id = proj.id AND f2.predicate = 'uses_technology'
JOIN entities t ON f2.object_id = t.id
WHERE f1.subject_id = 1 AND f1.predicate = 'works_on'
  AND proj.entity_type = 'Project'
  AND t.entity_type = 'Technology';

-- === Indexing Strategies for Graph Queries ===
DROP TABLE IF EXISTS indexed_edges;

CREATE TABLE indexed_edges (
  id INTEGER PRIMARY KEY,
  source INTEGER NOT NULL,
  target INTEGER NOT NULL,
  edge_type VARCHAR NOT NULL
);

CREATE INDEX idx_edges_src_tgt_type ON indexed_edges(source, target, edge_type);
CREATE INDEX idx_edges_type_hash ON indexed_edges USING HASH (edge_type);
CREATE INDEX idx_edges_composite ON indexed_edges(source, target);

-- === More Indexing for Knowledge Graph ===
CREATE INDEX idx_facts_s_p_o ON facts(subject_id, predicate, object_id);
CREATE INDEX idx_facts_type ON entities(entity_type);

-- === DuckDB-Specific Optimizations ===
-- Good: filter early and specifically
SELECT n.name
FROM nodes n
JOIN edges e ON n.id = e.target
WHERE e.source = 1 AND e.edge_type = 'FOLLOWS'
  AND n.properties->>'active' = 'true';

-- === Complete Working Example: Software Project Knowledge Graph ===
DROP TABLE IF EXISTS relationships;
DROP TABLE IF EXISTS entities;

-- Schema
CREATE TABLE entities (
  id INTEGER PRIMARY KEY,
  entity_type VARCHAR,
  name VARCHAR,
  properties JSON
);

CREATE TABLE relationships (
  source_id INTEGER,
  relationship_type VARCHAR,
  target_id INTEGER,
  properties JSON,
  PRIMARY KEY (source_id, relationship_type, target_id),
  FOREIGN KEY (source_id) REFERENCES entities(id),
  FOREIGN KEY (target_id) REFERENCES entities(id)
);

-- Data
INSERT INTO entities VALUES
  (1, 'Person', 'Alice', '{"role": "maintainer"}'),
  (2, 'Person', 'Bob', '{"role": "contributor"}'),
  (3, 'Project', 'DuckDB', '{"language": "C++"}'),
  (4, 'Component', 'Parser', '{"lines_of_code": 5000}'),
  (5, 'Component', 'Optimizer', '{"lines_of_code": 8000}'),
  (6, 'Issue', '#1234', '{"status": "open"}');

INSERT INTO relationships VALUES
  (1, 'maintains', 3, '{"since": "2020"}'),
  (2, 'contributes_to', 3, NULL),
  (3, 'contains', 4, NULL),
  (3, 'contains', 5, NULL),
  (2, 'reported', 6, NULL),
  (4, 'related_to', 6, '{"confidence": 0.8}');

-- Query: find all people contributing to or maintaining DuckDB components
WITH RECURSIVE contributors AS (
  SELECT r1.source_id
  FROM relationships r1
  WHERE r1.target_id = 3  -- DuckDB
    AND r1.relationship_type IN ('maintains', 'contributes_to')

  UNION

  SELECT r2.source_id
  FROM relationships r2
  JOIN relationships r3 ON r2.target_id = r3.target_id
  WHERE r3.target_id = 3
    AND r2.relationship_type = 'reported'
)
SELECT DISTINCT e.name, e.properties->>'role' as role
FROM contributors c
JOIN entities e ON c.source_id = e.id
WHERE e.entity_type = 'Person';
