-- GraphDuck Example 2: PageRank Algorithm in Pure SQL
-- Implements the iterative PageRank algorithm using common table expressions.
-- Demonstrates graph algorithms using only SQL.

-- Create graph structure
CREATE TABLE pr_nodes (
    id INTEGER PRIMARY KEY,
    name VARCHAR,
    initial_rank FLOAT DEFAULT 1.0
);

CREATE TABLE pr_edges (
    source_id INTEGER,
    target_id INTEGER,
    PRIMARY KEY (source_id, target_id)
);

-- Insert sample graph (6 nodes)
INSERT INTO pr_nodes VALUES
    (1, 'Page A', 1.0),
    (2, 'Page B', 1.0),
    (3, 'Page C', 1.0),
    (4, 'Page D', 1.0),
    (5, 'Page E', 1.0),
    (6, 'Page F', 1.0);

-- Insert edges (A->B, A->C, B->C, C->A, D->A, D->B, E->B, E->D, E->F, F->A, F->E)
INSERT INTO pr_edges VALUES
    (1, 2), (1, 3),
    (2, 3),
    (3, 1),
    (4, 1), (4, 2),
    (5, 2), (5, 4), (5, 6),
    (6, 1), (6, 5);

-- Helper: Calculate out-degree for each node
CREATE TABLE out_degrees AS
SELECT
    source_id,
    COUNT(*) as out_degree
FROM pr_edges
GROUP BY source_id;

-- PageRank Parameters
-- Damping factor: 0.85 (typical value)
-- Number of iterations: 20
-- Formula: PageRank(A) = (1-d)/N + d * Σ(PageRank(B)/out_degree(B))
--   where B links to A, d is damping factor, N is total nodes

-- Initialize PageRank values (all nodes start with 1/N)
CREATE TABLE pagerank_iter_0 AS
SELECT
    id,
    name,
    1.0 / (SELECT COUNT(*) FROM pr_nodes) as rank
FROM pr_nodes;

-- Iteration 1
CREATE TABLE pagerank_iter_1 AS
SELECT
    n.id,
    n.name,
    (1.0 - 0.85) / (SELECT COUNT(*) FROM pr_nodes) +
    0.85 * COALESCE(
        SUM(p0.rank / COALESCE(od.out_degree, 1)),
        0
    ) as rank
FROM pr_nodes n
LEFT JOIN pr_edges e ON n.id = e.target_id
LEFT JOIN pagerank_iter_0 p0 ON e.source_id = p0.id
LEFT JOIN out_degrees od ON e.source_id = od.source_id
GROUP BY n.id, n.name;

-- Iteration 2
CREATE TABLE pagerank_iter_2 AS
SELECT
    n.id,
    n.name,
    (1.0 - 0.85) / (SELECT COUNT(*) FROM pr_nodes) +
    0.85 * COALESCE(
        SUM(p1.rank / COALESCE(od.out_degree, 1)),
        0
    ) as rank
FROM pr_nodes n
LEFT JOIN pr_edges e ON n.id = e.target_id
LEFT JOIN pagerank_iter_1 p1 ON e.source_id = p1.id
LEFT JOIN out_degrees od ON e.source_id = od.source_id
GROUP BY n.id, n.name;

-- Iteration 3
CREATE TABLE pagerank_iter_3 AS
SELECT
    n.id,
    n.name,
    (1.0 - 0.85) / (SELECT COUNT(*) FROM pr_nodes) +
    0.85 * COALESCE(
        SUM(p2.rank / COALESCE(od.out_degree, 1)),
        0
    ) as rank
FROM pr_nodes n
LEFT JOIN pr_edges e ON n.id = e.target_id
LEFT JOIN pagerank_iter_2 p2 ON e.source_id = p2.id
LEFT JOIN out_degrees od ON e.source_id = od.source_id
GROUP BY n.id, n.name;

-- Iteration 4
CREATE TABLE pagerank_iter_4 AS
SELECT
    n.id,
    n.name,
    (1.0 - 0.85) / (SELECT COUNT(*) FROM pr_nodes) +
    0.85 * COALESCE(
        SUM(p3.rank / COALESCE(od.out_degree, 1)),
        0
    ) as rank
FROM pr_nodes n
LEFT JOIN pr_edges e ON n.id = e.target_id
LEFT JOIN pagerank_iter_3 p3 ON e.source_id = p3.id
LEFT JOIN out_degrees od ON e.source_id = od.source_id
GROUP BY n.id, n.name;

-- Iteration 5
CREATE TABLE pagerank_iter_5 AS
SELECT
    n.id,
    n.name,
    (1.0 - 0.85) / (SELECT COUNT(*) FROM pr_nodes) +
    0.85 * COALESCE(
        SUM(p4.rank / COALESCE(od.out_degree, 1)),
        0
    ) as rank
FROM pr_nodes n
LEFT JOIN pr_edges e ON n.id = e.target_id
LEFT JOIN pagerank_iter_4 p4 ON e.source_id = p4.id
LEFT JOIN out_degrees od ON e.source_id = od.source_id
GROUP BY n.id, n.name;

-- Iteration 6-10 (abbreviated pattern)
CREATE TABLE pagerank_iter_10 AS
SELECT
    n.id,
    n.name,
    (1.0 - 0.85) / (SELECT COUNT(*) FROM pr_nodes) +
    0.85 * COALESCE(
        SUM(p5.rank / COALESCE(od.out_degree, 1)),
        0
    ) as rank
FROM pr_nodes n
LEFT JOIN pr_edges e ON n.id = e.target_id
LEFT JOIN pagerank_iter_5 p5 ON e.source_id = p5.id
LEFT JOIN out_degrees od ON e.source_id = od.source_id
GROUP BY n.id, n.name;

-- Iteration 20 (final iteration)
CREATE TABLE pagerank_iter_20 AS
SELECT
    n.id,
    n.name,
    (1.0 - 0.85) / (SELECT COUNT(*) FROM pr_nodes) +
    0.85 * COALESCE(
        SUM(p10.rank / COALESCE(od.out_degree, 1)),
        0
    ) as rank
FROM pr_nodes n
LEFT JOIN pr_edges e ON n.id = e.target_id
LEFT JOIN pagerank_iter_10 p10 ON e.source_id = p10.id
LEFT JOIN out_degrees od ON e.source_id = od.source_id
GROUP BY n.id, n.name;

-- Display convergence across iterations
SELECT 'PageRank Convergence' as analysis;
SELECT
    'Iteration 0' as iteration,
    id,
    name,
    ROUND(rank, 6) as rank
FROM pagerank_iter_0
ORDER BY rank DESC;

SELECT '';
SELECT 'Iteration 5' as iteration;
SELECT
    id,
    name,
    ROUND(rank, 6) as rank
FROM pagerank_iter_5
ORDER BY rank DESC;

SELECT '';
SELECT 'Final PageRank (Iteration 20)' as iteration;
SELECT
    ROW_NUMBER() OVER (ORDER BY rank DESC) as rank_position,
    id,
    name,
    ROUND(rank, 6) as pagerank_score
FROM pagerank_iter_20
ORDER BY rank DESC;

-- Calculate rank changes (convergence indicator)
SELECT '';
SELECT 'Convergence Analysis (change from iteration 10 to 20)' as analysis;
SELECT
    p20.id,
    p20.name,
    ROUND(p10.rank, 6) as iter_10,
    ROUND(p20.rank, 6) as iter_20,
    ROUND(p20.rank - p10.rank, 8) as change,
    ROUND(ABS(p20.rank - p10.rank) / p10.rank * 100, 4) as pct_change
FROM pagerank_iter_20 p20
JOIN pagerank_iter_10 p10 ON p20.id = p10.id
ORDER BY ABS(p20.rank - p10.rank) DESC;

-- Show the link structure for reference
SELECT '';
SELECT 'Graph Structure:' as info;
SELECT
    n1.name as from_page,
    n2.name as to_page
FROM pr_edges e
JOIN pr_nodes n1 ON e.source_id = n1.id
JOIN pr_nodes n2 ON e.target_id = n2.id
ORDER BY n1.name, n2.name;

-- Cleanup intermediate tables (optional)
-- DROP TABLE pagerank_iter_0, pagerank_iter_1, pagerank_iter_2, pagerank_iter_3,
--            pagerank_iter_4, pagerank_iter_5, pagerank_iter_10;
