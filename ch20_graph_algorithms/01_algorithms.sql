-- GraphDuck Chapter 20: Graph Algorithms — DuckPGQ and Onager
-- Requires: INSTALL duckpgq FROM community; LOAD duckpgq; INSTALL onager FROM community; LOAD onager;

-- ============================================================================
-- INSTALLATION AND SETUP
-- ============================================================================
-- Uncomment these lines in your DuckDB session:
-- INSTALL duckpgq FROM community;
-- LOAD duckpgq;
-- INSTALL onager FROM community;
-- LOAD onager;

-- ============================================================================
-- TEST GRAPH: Social Network
-- Nodes: people in a research network
-- ============================================================================
CREATE TABLE person (
    id    INTEGER PRIMARY KEY,
    name  VARCHAR NOT NULL,
    field VARCHAR
);

INSERT INTO person VALUES
    (1,  'Alice',   'ML'),
    (2,  'Bob',     'Databases'),
    (3,  'Carol',   'ML'),
    (4,  'Dave',    'Systems'),
    (5,  'Eve',     'Graph Theory'),
    (6,  'Frank',   'NLP'),
    (7,  'Grace',   'Security'),
    (8,  'Hank',    'Databases'),
    (9,  'Ivy',     'ML'),
    (10, 'Jack',    'Systems');

-- Edges: who knows whom (directed — "A knows B" doesn't imply "B knows A")
CREATE TABLE knows (
    src    INTEGER NOT NULL REFERENCES person(id),
    dst    INTEGER NOT NULL REFERENCES person(id),
    weight DOUBLE DEFAULT 1.0,
    since  DATE
);

INSERT INTO knows VALUES
    (1, 2, 1.0, '2020-01-15'),
    (1, 3, 0.9, '2019-06-01'),
    (2, 4, 0.8, '2021-03-10'),
    (2, 5, 1.0, '2020-07-22'),
    (3, 1, 0.7, '2019-06-01'),
    (3, 6, 0.6, '2022-01-05'),
    (4, 7, 0.9, '2021-08-14'),
    (5, 3, 1.0, '2020-11-30'),
    (5, 8, 0.8, '2023-02-18'),
    (6, 9, 0.7, '2022-05-09'),
    (7, 10, 1.0, '2021-12-01'),
    (8, 2, 0.9, '2023-02-18'),
    (9, 1, 0.6, '2022-09-11'),
    (10, 4, 0.8, '2022-03-30'),
    (1, 5, 0.5, '2023-01-01'),
    (3, 5, 0.7, '2023-04-15'),
    (5, 6, 0.4, '2023-06-20'),
    (6, 1, 0.3, '2023-07-01');

-- ============================================================================
-- DUCKPGQ: PROPERTY GRAPH DECLARATION
-- ============================================================================
CREATE PROPERTY GRAPH social_network
VERTEX TABLES (
    person LABEL person
)
EDGE TABLES (
    knows
        SOURCE KEY (src) REFERENCES person (id)
        DESTINATION KEY (dst) REFERENCES person (id)
        LABEL knows
);

-- ============================================================================
-- DUCKPGQ GRAPH ALGORITHM 1: PageRank
-- ============================================================================
-- PageRank ranks nodes by structural importance: a node is important if important nodes link to it.
-- SELECT *
-- FROM pagerank(social_network, person, knows)
-- ORDER BY pagerank DESC;

-- ============================================================================
-- DUCKPGQ GRAPH ALGORITHM 2: Weakly Connected Components
-- ============================================================================
-- WCC identifies groups of nodes where any two nodes are connected by a path,
-- regardless of edge direction.
-- SELECT *
-- FROM weakly_connected_component(social_network, person, knows);

-- ============================================================================
-- DUCKPGQ GRAPH ALGORITHM 3: Local Clustering Coefficient
-- ============================================================================
-- The clustering coefficient measures how close a node's neighbors are to being
-- a complete subgraph. Treated as undirected.
-- SELECT *
-- FROM local_clustering_coefficient(social_network, person, knows);

-- ============================================================================
-- DUCKPGQ PATTERN MATCHING: Friends of Friends
-- ============================================================================
-- Who does Alice know through one intermediate person?
-- FROM GRAPH_TABLE (social_network
--     MATCH (a:person)-[k1:knows]->(mid:person)-[k2:knows]->(fof:person)
--     WHERE a.name = 'Alice' AND fof.name != 'Alice'
--     COLUMNS (a.name AS person, mid.name AS through, fof.name AS friend_of_friend)
-- );

-- ============================================================================
-- DUCKPGQ PATTERN MATCHING: Shortest Path
-- ============================================================================
-- How is Alice connected to Grace?
-- FROM GRAPH_TABLE (social_network
--     MATCH p = ANY SHORTEST (a:person)-[k:knows]->{1,5}(b:person)
--     WHERE a.name = 'Alice' AND b.name = 'Grace'
--     COLUMNS (a.name AS start, b.name AS finish, path_length(p) AS hops)
-- );

-- ============================================================================
-- ONAGER CENTRALITY ALGORITHM 1: PageRank
-- ============================================================================
-- Onager PageRank over weighted edges
-- SELECT * FROM onager_ctr_pagerank(
--     (SELECT src, dst, weight FROM knows)
-- );

-- ============================================================================
-- ONAGER CENTRALITY ALGORITHM 2: Betweenness Centrality
-- ============================================================================
-- Betweenness measures how often a node sits on the shortest path between other nodes.
-- High betweenness means the node is a critical bridge.
-- SELECT * FROM onager_ctr_betweenness(
--     (SELECT src, dst FROM knows)
-- );

-- ============================================================================
-- ONAGER CENTRALITY ALGORITHM 3: Closeness Centrality
-- ============================================================================
-- How quickly can a node reach everyone else?
-- SELECT * FROM onager_ctr_closeness(
--     (SELECT src, dst FROM knows)
-- );

-- ============================================================================
-- ONAGER CENTRALITY ALGORITHM 4: Eigenvector Centrality
-- ============================================================================
-- A node is important if it's connected to other important nodes.
-- SELECT * FROM onager_ctr_eigenvector(
--     (SELECT src, dst FROM knows)
-- );

-- ============================================================================
-- ONAGER CENTRALITY ALGORITHM 5: Katz Centrality
-- ============================================================================
-- Counts all paths from a node, with longer paths discounted exponentially.
-- SELECT * FROM onager_ctr_katz(
--     (SELECT src, dst FROM knows)
-- );

-- ============================================================================
-- ONAGER CENTRALITY ALGORITHM 6: Degree Centrality
-- ============================================================================
-- In-degree, out-degree
-- SELECT * FROM onager_ctr_degree(
--     (SELECT src, dst FROM knows)
-- );

-- ============================================================================
-- ONAGER CENTRALITY ALGORITHM 7: Harmonic Centrality
-- ============================================================================
-- A variant of closeness that handles disconnected graphs gracefully.
-- SELECT * FROM onager_ctr_harmonic(
--     (SELECT src, dst FROM knows)
-- );

-- ============================================================================
-- ONAGER COMMUNITY DETECTION 1: Louvain Modularity
-- ============================================================================
-- Louvain optimizes modularity — a measure of how densely connected a
-- community is compared to random expectations.
-- SELECT * FROM onager_cmm_louvain(
--     (SELECT src, dst, weight FROM knows)
-- );

-- ============================================================================
-- ONAGER COMMUNITY DETECTION 2: Label Propagation
-- ============================================================================
-- Faster but less precise alternative to Louvain.
-- SELECT * FROM onager_cmm_label_propagation(
--     (SELECT src, dst FROM knows)
-- );

-- ============================================================================
-- ONAGER COMMUNITY DETECTION 3: Connected Components
-- ============================================================================
-- Identifies disconnected subgraphs.
-- SELECT * FROM onager_cmm_connected_components(
--     (SELECT src, dst FROM knows)
-- );

-- ============================================================================
-- ONAGER COMMUNITY DETECTION 4: Girvan-Newman
-- ============================================================================
-- Community detection by progressive edge removal.
-- SELECT * FROM onager_cmm_girvan_newman(
--     (SELECT src, dst FROM knows)
-- );

-- ============================================================================
-- ONAGER PATHFINDING 1: Dijkstra's Algorithm
-- ============================================================================
-- Weighted shortest paths between nodes.
-- Shortest weighted path from Alice (1) to Grace (7)
-- SELECT * FROM onager_pth_dijkstra(
--     (SELECT src, dst, weight FROM knows),
--     1,  -- source node
--     7   -- target node
-- );

-- ============================================================================
-- ONAGER PATHFINDING 2: Bellman-Ford
-- ============================================================================
-- Handles negative weights (Dijkstra cannot).
-- SELECT * FROM onager_pth_bellman_ford(
--     (SELECT src, dst, weight FROM knows),
--     1,  -- source
--     7   -- target
-- );

-- ============================================================================
-- ONAGER PATHFINDING 3: BFS Traversal
-- ============================================================================
-- Breadth-first traversal from a starting node: visit order and distances
-- SELECT * FROM onager_pth_bfs(
--     (SELECT src, dst FROM knows),
--     1   -- start from Alice
-- );

-- ============================================================================
-- ONAGER PATHFINDING 4: DFS Traversal
-- ============================================================================
-- Depth-first traversal from a starting node: visit order and discovery/finish times
-- SELECT * FROM onager_pth_dfs(
--     (SELECT src, dst FROM knows),
--     1
-- );

-- ============================================================================
-- ONAGER GRAPH METRICS 1: Diameter
-- ============================================================================
-- How many hops across the longest shortest path?
-- SELECT * FROM onager_met_diameter(
--     (SELECT src, dst FROM knows)
-- );

-- ============================================================================
-- ONAGER GRAPH METRICS 2: Average Clustering Coefficient
-- ============================================================================
-- Average clustering coefficient across all nodes
-- SELECT * FROM onager_met_avg_clustering(
--     (SELECT src, dst FROM knows)
-- );

-- ============================================================================
-- ONAGER GRAPH METRICS 3: Triangle Count
-- ============================================================================
-- Count triangles per node — indicator of community density
-- SELECT * FROM onager_met_triangle_count(
--     (SELECT src, dst FROM knows)
-- );

-- ============================================================================
-- ONAGER GRAPH METRICS 4: Density
-- ============================================================================
-- Ratio of actual edges to possible edges
-- SELECT * FROM onager_met_density(
--     (SELECT src, dst FROM knows)
-- );

-- ============================================================================
-- ONAGER GRAPH METRICS 5: Average Path Length
-- ============================================================================
-- Average path length between all reachable pairs
-- SELECT * FROM onager_met_avg_path_length(
--     (SELECT src, dst FROM knows)
-- );

-- ============================================================================
-- ONAGER LINK PREDICTION 1: Jaccard Coefficient
-- ============================================================================
-- Overlap of neighbor sets
-- SELECT * FROM onager_lnk_jaccard(
--     (SELECT src, dst FROM knows)
-- );

-- ============================================================================
-- ONAGER LINK PREDICTION 2: Adamic-Adar
-- ============================================================================
-- Weighted by inverse log-degree of common neighbors
-- SELECT * FROM onager_lnk_adamic_adar(
--     (SELECT src, dst FROM knows)
-- );

-- ============================================================================
-- ONAGER LINK PREDICTION 3: Preferential Attachment
-- ============================================================================
-- Product of degree of both nodes
-- SELECT * FROM onager_lnk_preferential_attachment(
--     (SELECT src, dst FROM knows)
-- );

-- ============================================================================
-- ONAGER LINK PREDICTION 4: Common Neighbors
-- ============================================================================
-- Count of shared connections
-- SELECT * FROM onager_lnk_common_neighbors(
--     (SELECT src, dst FROM knows)
-- );

-- ============================================================================
-- ONAGER MINIMUM SPANNING TREE 1: Kruskal's MST
-- ============================================================================
-- Find the minimum-weight set of edges that connects all nodes.
-- SELECT * FROM onager_mst_kruskal(
--     (SELECT src, dst, weight FROM knows)
-- );

-- ============================================================================
-- ONAGER MINIMUM SPANNING TREE 2: Prim's MST
-- ============================================================================
-- SELECT * FROM onager_mst_prim(
--     (SELECT src, dst, weight FROM knows)
-- );

-- ============================================================================
-- ONAGER GRAPH GENERATORS 1: Erdos-Renyi Random Graph
-- ============================================================================
-- 100 nodes, edge probability 0.05
-- SELECT * FROM onager_gen_erdos_renyi(100, 0.05);

-- ============================================================================
-- ONAGER GRAPH GENERATORS 2: Barabasi-Albert Scale-Free Network
-- ============================================================================
-- 100 nodes, 3 edges per new node
-- SELECT * FROM onager_gen_barabasi_albert(100, 3);

-- ============================================================================
-- ONAGER GRAPH GENERATORS 3: Watts-Strogatz Small-World
-- ============================================================================
-- 100 nodes, 4 nearest neighbors, 0.3 rewiring probability
-- SELECT * FROM onager_gen_watts_strogatz(100, 4, 0.3);

-- ============================================================================
-- APPLYING ALGORITHMS TO METAGRAPHS
-- ============================================================================
-- Note: Requires metagraph tables from Chapter 7 (connects, edge_nodes, binds, entities)
-- Uncomment after setting up your metagraph

-- Flatten the metagraph into entity-to-entity edges
-- CREATE OR REPLACE VIEW metagraph_flat_edges AS
-- SELECT c.entity_id AS src, b.entity_id AS dst, en.weight
-- FROM connects c
-- JOIN edge_nodes en ON en.id = c.edge_node_id
-- JOIN binds b ON b.edge_node_id = en.id
-- WHERE c.entity_id != b.entity_id;

-- Community detection on the metagraph
-- SELECT e.label, e.type, communities.community_id
-- FROM onager_cmm_louvain(
--     (SELECT src, dst, weight FROM metagraph_flat_edges)
-- ) communities
-- JOIN entities e ON e.id = communities.node_id
-- ORDER BY communities.community_id, e.label;

-- Betweenness centrality on the metagraph — which concepts are bridges?
-- SELECT e.label, e.type, bc.centrality
-- FROM onager_ctr_betweenness(
--     (SELECT src, dst FROM metagraph_flat_edges)
-- ) bc
-- JOIN entities e ON e.id = bc.node_id
-- ORDER BY bc.centrality DESC;

-- Link prediction — what connections should exist but don't?
-- SELECT e1.label AS from_entity, e2.label AS to_entity, lp.score
-- FROM onager_lnk_adamic_adar(
--     (SELECT src, dst FROM metagraph_flat_edges)
-- ) lp
-- JOIN entities e1 ON e1.id = lp.node1
-- JOIN entities e2 ON e2.id = lp.node2
-- ORDER BY lp.score DESC
-- LIMIT 10;

-- ============================================================================
-- APPLYING ALGORITHMS TO HYPERGRAPHS
-- ============================================================================
-- Note: Requires hypergraph tables from Chapter 6 (participates, hyperedges, entities)
-- Uncomment after setting up your hypergraph

-- Flatten hypergraph: co-participation creates entity-to-entity edges
-- CREATE OR REPLACE VIEW hypergraph_flat_edges AS
-- SELECT p1.entity_id AS src, p2.entity_id AS dst, COUNT(*) AS weight
-- FROM participates p1
-- JOIN participates p2
--   ON p1.hyperedge_id = p2.hyperedge_id
--   AND p1.entity_id < p2.entity_id
-- GROUP BY p1.entity_id, p2.entity_id;

-- PageRank over the hypergraph
-- SELECT * FROM onager_ctr_pagerank(
--     (SELECT src, dst, weight FROM hypergraph_flat_edges)
-- );

-- ============================================================================
-- COMBINED WORKFLOWS: DuckPGQ + Onager
-- ============================================================================
-- The most powerful approach uses both extensions together.
-- DuckPGQ handles structural queries and pattern matching; Onager handles analytics.

-- Step 1: Use DuckPGQ to find all 2-hop neighborhoods
-- Step 2: Use Onager to analyze the subgraph

-- Find Alice's 2-hop neighborhood with DuckPGQ
-- CREATE OR REPLACE TABLE alice_neighborhood AS
-- FROM GRAPH_TABLE (social_network
--     MATCH (a:person)-[k:knows]->{1,2}(b:person)
--     WHERE a.name = 'Alice'
--     COLUMNS (a.id AS src_id, b.id AS dst_id)
-- );

-- Run community detection on just Alice's neighborhood
-- SELECT * FROM onager_cmm_louvain(
--     (SELECT k.src, k.dst, k.weight
--      FROM knows k
--      WHERE k.src IN (SELECT dst_id FROM alice_neighborhood)
--        AND k.dst IN (SELECT dst_id FROM alice_neighborhood))
-- );

-- ============================================================================
-- PARALLEL EXECUTION VARIANTS
-- ============================================================================
-- For graphs with millions of edges, use parallel variants

-- Parallel PageRank — leverages multiple cores
-- SELECT * FROM onager_par_pagerank(
--     (SELECT src, dst, weight FROM knows)
-- );

-- Parallel BFS
-- SELECT * FROM onager_par_bfs(
--     (SELECT src, dst FROM knows),
--     1
-- );

-- Parallel connected components
-- SELECT * FROM onager_par_connected_components(
--     (SELECT src, dst FROM knows)
-- );
