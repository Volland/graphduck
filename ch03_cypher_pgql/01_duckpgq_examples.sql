-- GraphDuck Chapter 3: From SQL to Cypher — DuckDB Graph Extensions
-- Requires: INSTALL duckpgq FROM community; LOAD duckpgq;

-- ============================================================================
-- SECTION 1: DuckPGQ Extension Setup
-- ============================================================================

-- Installing and loading DuckPGQ
INSTALL duckpgq FROM community;
LOAD duckpgq;

-- ============================================================================
-- SECTION 2: Creating Property Graphs
-- ============================================================================

-- Creating a property graph with node and edge tables
CREATE PROPERTY GRAPH social_graph AS
  NODE TABLES (
    people LABEL person PROPERTIES (id, name, age, properties),
    organizations LABEL organization PROPERTIES (id, name, industry)
  )
  EDGE TABLES (
    follows LABEL follows SOURCE KEY (source) REFERENCES people TARGET KEY (target) REFERENCES people,
    works_at LABEL works_at SOURCE KEY (person_id) REFERENCES people TARGET KEY (org_id) REFERENCES organizations
  );

-- ============================================================================
-- SECTION 3: Basic Pattern Matching with PGQL
-- ============================================================================

-- Finding patterns in property graph
GRAPH_TABLE(social_graph
  MATCH (person:person {name: 'Alice'}) -[f:follows]-> (friend:person)
  RETURN person.name as alice, friend.name as her_friend
);

-- ============================================================================
-- SECTION 4: Pure SQL Examples (Chapter 1 - Translated to DuckDB Context)
-- ============================================================================

-- Finding Direct Neighbors - Pure SQL
SELECT n.properties->>'name' AS person_name
FROM nodes n
JOIN edges e ON n.id = e.target
WHERE e.source = 1 AND e.type = 'FOLLOWS';

-- ============================================================================
-- SECTION 5: DuckPGQ Translation Examples
-- ============================================================================

-- Finding Direct Neighbors with DuckPGQ
GRAPH_TABLE(social_graph
  MATCH (alice:person {id: 1}) -[:follows]-> (person:person)
  RETURN person.name
);

-- ============================================================================
-- SECTION 6: Pure SQL Recursive CTE Examples (Chapter 2 - Translated)
-- ============================================================================

-- Finding Reachable Nodes - Pure SQL with Recursive CTE
WITH RECURSIVE reachable(node_id, path, depth) AS (
  SELECT id, ARRAY[id], 0
  FROM nodes
  WHERE id = 1
  UNION ALL
  SELECT e.target, r.path || e.target, r.depth + 1
  FROM reachable r
  JOIN edges e ON r.node_id = e.source
  WHERE r.depth < 3 AND NOT (e.target = ANY(r.path))
)
SELECT DISTINCT node_id FROM reachable;

-- Finding Shortest Path - Pure SQL BFS
WITH RECURSIVE bfs(node_id, path, distance) AS (
  SELECT id, ARRAY[id], 0
  FROM nodes
  WHERE id = ?
  UNION ALL
  SELECT e.target, b.path || e.target, b.distance + 1
  FROM bfs b
  JOIN edges e ON b.node_id = e.source
  WHERE NOT (e.target = ANY(b.path))
)
SELECT path, distance
FROM bfs
WHERE node_id = ?
LIMIT 1;

-- ============================================================================
-- SECTION 7: DuckPGQ Graph Extensions (Translations of Recursive CTEs)
-- ============================================================================

-- Finding Reachable Nodes with DuckPGQ
GRAPH_TABLE(social_graph
  MATCH (start:person {id: 1}) -[:follows*1..3]-> (reachable:person)
  RETURN DISTINCT reachable.id
);

-- Finding Shortest Path with DuckPGQ
GRAPH_TABLE(social_graph
  MATCH path = (alice:person {id: 1}) -[:follows*]-> (bob:person {id: 42})
  RETURN path, path_length(path) as distance
  ORDER BY distance
  LIMIT 1
);

-- ============================================================================
-- SECTION 8: Variable-Length Path Patterns
-- ============================================================================

-- Finding people via 1-2 hop relationships
GRAPH_TABLE(social_graph
  MATCH (a:person) -[:follows*1..2]-> (b:person)
  WHERE a.id = 1
  RETURN DISTINCT b.name
);

-- Variable-length path patterns with different ranges
-- Any length (0 or more hops)
MATCH (a:person) -[:follows*]-> (b:person);

-- Exactly 3 hops
MATCH (a:person) -[:follows*3]-> (b:person);

-- 2 or more hops
MATCH (a:person) -[:follows*2..]-> (b:person);

-- Up to 5 hops
MATCH (a:person) -[:follows*..5]-> (b:person);

-- ============================================================================
-- SECTION 9: Shortest Path Queries
-- ============================================================================

-- Finding shortest path between two people
GRAPH_TABLE(social_graph
  MATCH shortest_path = (alice:person {name: 'Alice'}) -[:follows]-> (bob:person {name: 'Bob'})
  RETURN shortest_path
);

-- Shortest path with weighted edges
GRAPH_TABLE(social_graph
  MATCH shortest_path = (a:person {id: 1}) -[e:follows]-> (b:person {id: 42})
  WHERE weight(e) > 0
  RETURN shortest_path, sum_weight(shortest_path) as total_distance
);

-- ============================================================================
-- SECTION 10: Complex Query Examples - Side-by-Side Comparisons
-- ============================================================================

-- Query 1: Find All Friends-of-Friends
-- Pure SQL Version
WITH RECURSIVE fof AS (
  -- Friends of the target person
  SELECT DISTINCT e1.target as friend_id, 1 as hop
  FROM edges e1
  WHERE e1.source = 1 AND e1.type = 'FOLLOWS'

  UNION

  -- Friends of those friends
  SELECT DISTINCT e2.target, fof.hop + 1
  FROM fof
  JOIN edges e2 ON fof.friend_id = e2.source
  WHERE fof.hop = 1 AND e2.type = 'FOLLOWS'
)
SELECT DISTINCT f.name
FROM fof
JOIN nodes f ON fof.friend_id = f.id
ORDER BY f.name;

-- Query 1: Friends-of-Friends with DuckPGQ
GRAPH_TABLE(social_graph
  MATCH (alice:person {id: 1}) -[:follows*2]-> (fof:person)
  RETURN fof.name
  ORDER BY fof.name
);

-- ============================================================================
-- Query 2: Find People Within 3 Hops
-- Pure SQL Version
WITH RECURSIVE reachable(node_id, hop, path) AS (
  SELECT id, 0, ARRAY[id]
  FROM nodes
  WHERE id = 1

  UNION ALL

  SELECT e.target, r.hop + 1, r.path || e.target
  FROM reachable r
  JOIN edges e ON r.node_id = e.source
  WHERE r.hop < 3
    AND e.type = 'FOLLOWS'
    AND NOT (e.target = ANY(r.path))
)
SELECT DISTINCT n.name, r.hop
FROM reachable r
JOIN nodes n ON r.node_id = n.id
WHERE r.hop > 0
ORDER BY r.hop, n.name;

-- Query 2: People Within 3 Hops with DuckPGQ
GRAPH_TABLE(social_graph
  MATCH (alice:person {id: 1}) -[:follows*1..3]-> (reachable:person)
  RETURN reachable.name, path_length(path) as hop
  ORDER BY hop, reachable.name
);

-- ============================================================================
-- Query 3: Find Shortest Path Between Two People
-- Pure SQL Version
WITH RECURSIVE bfs(node_id, target_id, path, distance, visited) AS (
  SELECT id, ?, ARRAY[id], 0, ARRAY[id]
  FROM nodes
  WHERE id = ?

  UNION ALL

  SELECT e.target, bfs.target_id, bfs.path || e.target, bfs.distance + 1,
         bfs.visited || e.target
  FROM bfs
  JOIN edges e ON bfs.node_id = e.source
  WHERE bfs.distance < 20
    AND NOT (e.target = ANY(bfs.visited))
    AND e.type = 'FOLLOWS'
)
SELECT path, distance
FROM bfs
WHERE node_id = ?
ORDER BY distance
LIMIT 1;

-- Query 3: Shortest Path with DuckPGQ
GRAPH_TABLE(social_graph
  MATCH shortest_path = (a:person {id: 1}) -[:follows]-> (b:person {id: 42})
  RETURN shortest_path, path_length(shortest_path) as distance
);

-- ============================================================================
-- SECTION 11: Hybrid Approach - Combining Graph Extensions with SQL
-- ============================================================================

-- Using PGQL for graph matching and SQL for aggregation
WITH matched_paths AS (
  SELECT * FROM
  GRAPH_TABLE(social_graph
    MATCH (a:person) -[:follows*1..3]-> (b:person)
    WHERE a.id = 1
    RETURN b.id, count(*) as path_count
  )
)
-- Use SQL for aggregation and analysis
SELECT
  matched_paths.id,
  COUNT(*) as total_paths,
  AVG(path_count) as avg_paths_per_person
FROM matched_paths
JOIN people p ON matched_paths.id = p.id
GROUP BY matched_paths.id
ORDER BY total_paths DESC;
