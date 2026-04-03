-- GraphDuck Example 1: Basic Graph Modeling
-- Demonstrates fundamental graph operations: node/edge creation, neighbor queries,
-- recursive path finding, and degree centrality calculations.

-- Create nodes table
CREATE TABLE nodes (
    id INTEGER PRIMARY KEY,
    name VARCHAR,
    type VARCHAR
);

-- Create edges table (directed)
CREATE TABLE edges (
    source_id INTEGER,
    target_id INTEGER,
    weight FLOAT DEFAULT 1.0,
    type VARCHAR,
    PRIMARY KEY (source_id, target_id)
);

-- Insert sample social network: 5 people with follower relationships
INSERT INTO nodes VALUES
    (1, 'Alice', 'person'),
    (2, 'Bob', 'person'),
    (3, 'Carol', 'person'),
    (4, 'David', 'person'),
    (5, 'Eve', 'person');

-- Insert follows edges (directed: A follows B means edge A->B)
INSERT INTO edges VALUES
    (1, 2, 1.0, 'follows'),      -- Alice follows Bob
    (1, 3, 1.0, 'follows'),      -- Alice follows Carol
    (2, 3, 1.0, 'follows'),      -- Bob follows Carol
    (2, 4, 1.0, 'follows'),      -- Bob follows David
    (3, 5, 1.0, 'follows'),      -- Carol follows Eve
    (4, 5, 1.0, 'follows'),      -- David follows Eve
    (5, 1, 1.0, 'follows');      -- Eve follows Alice

-- Query 1: Show the graph structure
SELECT 'Graph Nodes' as query_type;
SELECT * FROM nodes ORDER BY id;

SELECT '';
SELECT 'Graph Edges' as query_type;
SELECT n1.name as source, n2.name as target, e.weight
FROM edges e
JOIN nodes n1 ON e.source_id = n1.id
JOIN nodes n2 ON e.target_id = n2.id
ORDER BY n1.name, n2.name;

-- Query 2: Find direct neighbors (out-neighbors) of each node
SELECT '';
SELECT 'Out-neighbors (who each person follows):' as query_type;
SELECT
    n.name as person,
    GROUP_CONCAT(DISTINCT n2.name, ', ') as follows
FROM nodes n
LEFT JOIN edges e ON n.id = e.source_id
LEFT JOIN nodes n2 ON e.target_id = n2.id
GROUP BY n.id, n.name
ORDER BY n.name;

-- Query 3: Find in-neighbors (followers) of each node
SELECT '';
SELECT 'In-neighbors (followers):' as query_type;
SELECT
    n.name as person,
    GROUP_CONCAT(DISTINCT n2.name, ', ') as followed_by
FROM nodes n
LEFT JOIN edges e ON n.id = e.target_id
LEFT JOIN nodes n2 ON e.source_id = n2.id
GROUP BY n.id, n.name
ORDER BY n.name;

-- Query 4: Find all paths from one node to another using recursive CTE
SELECT '';
SELECT 'Recursive paths from Alice to Eve:' as query_type;
WITH RECURSIVE paths AS (
    -- Base case: start from Alice (id=1)
    SELECT
        source_id,
        target_id,
        [source_id, target_id] as path,
        1 as depth
    FROM edges
    WHERE source_id = 1

    UNION ALL

    -- Recursive case: extend path by following edges
    SELECT
        p.source_id,
        e.target_id,
        list_append(p.path, e.target_id),
        p.depth + 1
    FROM paths p
    JOIN edges e ON p.target_id = e.source_id
    WHERE p.depth < 5  -- Limit recursion depth to prevent infinite loops
        AND NOT list_contains(p.path, e.target_id)  -- Avoid cycles
)
SELECT
    LIST_TRANSFORM(path, pid -> (SELECT name FROM nodes WHERE id = pid)) as node_names,
    depth
FROM paths
WHERE target_id = 5  -- Eve's id
ORDER BY depth;

-- Query 5: Calculate in-degree and out-degree for each node (degree centrality)
SELECT '';
SELECT 'Node degree centrality:' as query_type;
SELECT
    n.name,
    COALESCE((SELECT COUNT(*) FROM edges e WHERE e.source_id = n.id), 0) as out_degree,
    COALESCE((SELECT COUNT(*) FROM edges e WHERE e.target_id = n.id), 0) as in_degree,
    COALESCE((SELECT COUNT(*) FROM edges e WHERE e.source_id = n.id), 0) +
    COALESCE((SELECT COUNT(*) FROM edges e WHERE e.target_id = n.id), 0) as total_degree
FROM nodes n
ORDER BY total_degree DESC, n.name;

-- Query 6: Find common neighbors between pairs of nodes
SELECT '';
SELECT 'Common out-neighbors (shared follows):' as query_type;
SELECT
    n1.name as person1,
    n2.name as person2,
    GROUP_CONCAT(DISTINCT n3.name, ', ') as common_follows
FROM nodes n1
CROSS JOIN nodes n2
LEFT JOIN edges e1 ON n1.id = e1.source_id
LEFT JOIN edges e2 ON n2.id = e2.source_id AND e1.target_id = e2.target_id
LEFT JOIN nodes n3 ON e1.target_id = n3.id
WHERE n1.id < n2.id  -- Avoid duplicates
GROUP BY n1.id, n1.name, n2.id, n2.name
HAVING COUNT(DISTINCT n3.id) > 0
ORDER BY n1.name, n2.name;

-- Query 7: Strongly connected components - find mutual followers
SELECT '';
SELECT 'Mutual followers (reciprocal relationships):' as query_type;
SELECT
    n1.name as person1,
    n2.name as person2
FROM edges e1
JOIN edges e2 ON e1.source_id = e2.target_id AND e1.target_id = e2.source_id
JOIN nodes n1 ON e1.source_id = n1.id
JOIN nodes n2 ON e1.target_id = n2.id
WHERE n1.id < n2.id
ORDER BY n1.name, n2.name;

-- Query 8: Shortest path using breadth-first search (iterative approach)
SELECT '';
SELECT 'BFS shortest path from Alice (1) to any reachable node:' as query_type;
WITH RECURSIVE bfs AS (
    -- Start from Alice
    SELECT
        1 as start_id,
        source_id,
        target_id,
        [source_id, target_id] as path,
        1 as distance
    FROM edges
    WHERE source_id = 1

    UNION ALL

    -- Extend BFS one level at a time
    SELECT
        b.start_id,
        b.source_id,
        e.target_id,
        list_append(b.path, e.target_id),
        b.distance + 1
    FROM bfs b
    JOIN edges e ON b.target_id = e.source_id
    WHERE b.distance < 5
        AND NOT list_contains(b.path, e.target_id)
)
SELECT
    distance,
    LIST_TRANSFORM(path, pid -> (SELECT name FROM nodes WHERE id = pid)) as path,
    (SELECT name FROM nodes WHERE id = target_id) as destination
FROM bfs
ORDER BY distance, destination;

PRAGMA print_memory;
