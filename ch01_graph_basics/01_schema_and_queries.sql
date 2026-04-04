-- GraphDuck Chapter 1: The Property Graph Model

-- === Adjacency List Pattern ===
CREATE TABLE people (
  id INTEGER PRIMARY KEY,
  name VARCHAR,
  adjacent_ids INTEGER[]
);

-- === Edge Table Pattern ===
CREATE TABLE nodes (
  id INTEGER PRIMARY KEY,
  label VARCHAR,
  properties JSON
);

CREATE TABLE edges (
  id INTEGER PRIMARY KEY,
  source INTEGER,
  target INTEGER,
  type VARCHAR,
  properties JSON,
  FOREIGN KEY (source) REFERENCES nodes(id),
  FOREIGN KEY (target) REFERENCES nodes(id)
);

-- === Building a Simple Social Graph ===
CREATE TABLE nodes (
  id INTEGER PRIMARY KEY,
  label VARCHAR,
  type VARCHAR,
  properties JSON
);

CREATE TABLE edges (
  id INTEGER PRIMARY KEY,
  source INTEGER,
  target INTEGER,
  type VARCHAR,
  properties JSON,
  FOREIGN KEY (source) REFERENCES nodes(id),
  FOREIGN KEY (target) REFERENCES nodes(id)
);

-- === Inserting Sample Data ===
INSERT INTO nodes VALUES
  (1, 'Person', 'person', '{"name": "Alice", "age": 28}'),
  (2, 'Person', 'person', '{"name": "Bob", "age": 35}'),
  (3, 'Person', 'person', '{"name": "Charlie", "age": 24}'),
  (4, 'Person', 'person', '{"name": "Diana", "age": 32}');

INSERT INTO edges VALUES
  (1, 1, 2, 'FOLLOWS', '{"since": "2023-01-15"}'),
  (2, 1, 3, 'FOLLOWS', '{"since": "2023-02-20"}'),
  (3, 2, 1, 'FOLLOWS', '{"since": "2023-01-20"}'),
  (4, 2, 4, 'FOLLOWS', '{"since": "2023-03-10"}'),
  (5, 3, 4, 'FOLLOWS', '{"since": "2023-04-05"}'),
  (6, 4, 1, 'FOLLOWS', '{"since": "2023-05-12"}');

-- === Find Direct Neighbors ===
SELECT n.properties->>'name' AS person_name
FROM nodes n
JOIN edges e ON n.id = e.target
WHERE e.source = 1 AND e.type = 'FOLLOWS';

-- === Find the Degree (Out-degree) ===
SELECT
  n.properties->>'name' AS person_name,
  COUNT(e.id) AS outgoing_edges
FROM nodes n
LEFT JOIN edges e ON n.id = e.source AND e.type = 'FOLLOWS'
GROUP BY n.id, n.properties->>'name'
ORDER BY outgoing_edges DESC;

-- === Find Paths Using Recursive CTEs ===
WITH RECURSIVE reachable AS (
  -- Base case: Alice follows these people directly
  SELECT DISTINCT e.target AS person_id, 1 AS depth
  FROM edges e
  WHERE e.source = 1 AND e.type = 'FOLLOWS'

  UNION ALL

  -- Recursive case: find people reachable from previously found people
  SELECT DISTINCT e.target, r.depth + 1
  FROM reachable r
  JOIN edges e ON r.person_id = e.source AND e.type = 'FOLLOWS'
  WHERE r.depth < 3  -- limit depth to avoid infinite recursion
)
SELECT DISTINCT n.properties->>'name' AS reachable_person
FROM reachable r
JOIN nodes n ON r.person_id = n.id
ORDER BY n.properties->>'name';
