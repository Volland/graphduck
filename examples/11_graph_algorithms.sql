-- ============================================================
-- GraphDuck: Graph Algorithms with DuckPGQ and Onager
-- Chapter 20 companion code
-- ============================================================

-- ============================================================
-- SETUP: Install extensions (requires network access)
-- ============================================================
-- INSTALL duckpgq FROM community;
-- LOAD duckpgq;
-- INSTALL onager FROM community;
-- LOAD onager;

-- ============================================================
-- TEST GRAPH: Research collaboration network
-- ============================================================
CREATE OR REPLACE TABLE person (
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

CREATE OR REPLACE TABLE knows (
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

-- ============================================================
-- DUCKPGQ: Property Graph Declaration
-- ============================================================
-- CREATE PROPERTY GRAPH social_network
-- VERTEX TABLES (
--     person LABEL person
-- )
-- EDGE TABLES (
--     knows
--         SOURCE KEY (src) REFERENCES person (id)
--         DESTINATION KEY (dst) REFERENCES person (id)
--         LABEL knows
-- );

-- ============================================================
-- DUCKPGQ: PageRank
-- ============================================================
-- SELECT * FROM pagerank(social_network, person, knows)
-- ORDER BY pagerank DESC;

-- ============================================================
-- DUCKPGQ: Weakly Connected Components
-- ============================================================
-- SELECT * FROM weakly_connected_component(social_network, person, knows);

-- ============================================================
-- DUCKPGQ: Local Clustering Coefficient
-- ============================================================
-- SELECT * FROM local_clustering_coefficient(social_network, person, knows);

-- ============================================================
-- DUCKPGQ: Pattern Matching — Friends of Friends
-- ============================================================
-- FROM GRAPH_TABLE (social_network
--     MATCH (a:person)-[k1:knows]->(mid:person)-[k2:knows]->(fof:person)
--     WHERE a.name = 'Alice' AND fof.name != 'Alice'
--     COLUMNS (a.name AS person, mid.name AS through, fof.name AS friend_of_friend)
-- );

-- ============================================================
-- DUCKPGQ: Shortest Path
-- ============================================================
-- FROM GRAPH_TABLE (social_network
--     MATCH p = ANY SHORTEST (a:person)-[k:knows]->{1,5}(b:person)
--     WHERE a.name = 'Alice' AND b.name = 'Grace'
--     COLUMNS (a.name AS start, b.name AS finish, path_length(p) AS hops)
-- );

-- ============================================================
-- ONAGER: Centrality Algorithms
-- ============================================================
-- PageRank (weighted)
-- SELECT * FROM onager_ctr_pagerank((SELECT src, dst, weight FROM knows));

-- Betweenness centrality
-- SELECT * FROM onager_ctr_betweenness((SELECT src, dst FROM knows));

-- Closeness centrality
-- SELECT * FROM onager_ctr_closeness((SELECT src, dst FROM knows));

-- Eigenvector centrality
-- SELECT * FROM onager_ctr_eigenvector((SELECT src, dst FROM knows));

-- Katz centrality
-- SELECT * FROM onager_ctr_katz((SELECT src, dst FROM knows));

-- Degree centrality
-- SELECT * FROM onager_ctr_degree((SELECT src, dst FROM knows));

-- Harmonic centrality
-- SELECT * FROM onager_ctr_harmonic((SELECT src, dst FROM knows));

-- ============================================================
-- ONAGER: Community Detection
-- ============================================================
-- Louvain modularity
-- SELECT * FROM onager_cmm_louvain((SELECT src, dst, weight FROM knows));

-- Label propagation
-- SELECT * FROM onager_cmm_label_propagation((SELECT src, dst FROM knows));

-- Connected components
-- SELECT * FROM onager_cmm_connected_components((SELECT src, dst FROM knows));

-- Girvan-Newman
-- SELECT * FROM onager_cmm_girvan_newman((SELECT src, dst FROM knows));

-- ============================================================
-- ONAGER: Pathfinding
-- ============================================================
-- Dijkstra shortest path: Alice(1) → Grace(7)
-- SELECT * FROM onager_pth_dijkstra((SELECT src, dst, weight FROM knows), 1, 7);

-- Bellman-Ford
-- SELECT * FROM onager_pth_bellman_ford((SELECT src, dst, weight FROM knows), 1, 7);

-- BFS from Alice
-- SELECT * FROM onager_pth_bfs((SELECT src, dst FROM knows), 1);

-- DFS from Alice
-- SELECT * FROM onager_pth_dfs((SELECT src, dst FROM knows), 1);

-- ============================================================
-- ONAGER: Graph Metrics
-- ============================================================
-- SELECT * FROM onager_met_diameter((SELECT src, dst FROM knows));
-- SELECT * FROM onager_met_avg_clustering((SELECT src, dst FROM knows));
-- SELECT * FROM onager_met_triangle_count((SELECT src, dst FROM knows));
-- SELECT * FROM onager_met_density((SELECT src, dst FROM knows));
-- SELECT * FROM onager_met_avg_path_length((SELECT src, dst FROM knows));

-- ============================================================
-- ONAGER: Link Prediction
-- ============================================================
-- SELECT * FROM onager_lnk_jaccard((SELECT src, dst FROM knows));
-- SELECT * FROM onager_lnk_adamic_adar((SELECT src, dst FROM knows));
-- SELECT * FROM onager_lnk_preferential_attachment((SELECT src, dst FROM knows));
-- SELECT * FROM onager_lnk_common_neighbors((SELECT src, dst FROM knows));

-- ============================================================
-- ONAGER: Minimum Spanning Tree
-- ============================================================
-- SELECT * FROM onager_mst_kruskal((SELECT src, dst, weight FROM knows));
-- SELECT * FROM onager_mst_prim((SELECT src, dst, weight FROM knows));

-- ============================================================
-- ONAGER: Graph Generators
-- ============================================================
-- Erdos-Renyi random graph: 100 nodes, 5% edge probability
-- SELECT * FROM onager_gen_erdos_renyi(100, 0.05);

-- Barabasi-Albert scale-free: 100 nodes, 3 edges per new node
-- SELECT * FROM onager_gen_barabasi_albert(100, 3);

-- Watts-Strogatz small-world: 100 nodes, 4 neighbors, 0.3 rewiring
-- SELECT * FROM onager_gen_watts_strogatz(100, 4, 0.3);

-- ============================================================
-- PURE SQL FALLBACK: PageRank without extensions
-- ============================================================

-- Flatten to edge view
CREATE OR REPLACE VIEW flat_edges AS
SELECT src, dst FROM knows;

-- Initialize
CREATE OR REPLACE TABLE pr AS
SELECT id, name, 1.0 / (SELECT COUNT(*) FROM person) AS rank
FROM person;

-- Iterate (run 10-20x for convergence)
CREATE OR REPLACE TABLE pr AS
WITH out_deg AS (
    SELECT src, COUNT(*) AS degree FROM flat_edges GROUP BY src
),
contrib AS (
    SELECT fe.dst AS id, SUM(pr.rank / od.degree) AS incoming
    FROM flat_edges fe
    JOIN pr ON pr.id = fe.src
    JOIN out_deg od ON od.src = fe.src
    GROUP BY fe.dst
)
SELECT p.id, p.name,
    0.15 / (SELECT COUNT(*) FROM person) + 0.85 * COALESCE(c.incoming, 0) AS rank
FROM person p
LEFT JOIN contrib c ON c.id = p.id;

-- Repeat the above CREATE OR REPLACE TABLE statement 9 more times...

-- Results
SELECT name, ROUND(rank, 6) AS pagerank FROM pr ORDER BY rank DESC;

-- ============================================================
-- METAGRAPH INTEGRATION: Flatten and analyze
-- ============================================================
-- (Requires metagraph tables from Chapter 7)

-- CREATE OR REPLACE VIEW metagraph_flat_edges AS
-- SELECT c.entity_id AS src, b.entity_id AS dst, en.weight
-- FROM connects c
-- JOIN edge_nodes en ON en.id = c.edge_node_id
-- JOIN binds b ON b.edge_node_id = en.id
-- WHERE c.entity_id != b.entity_id;

-- Community detection on metagraph
-- SELECT e.label, e.type, cm.community_id
-- FROM onager_cmm_louvain((SELECT src, dst, weight FROM metagraph_flat_edges)) cm
-- JOIN entities e ON e.id = cm.node_id
-- ORDER BY cm.community_id, e.label;

-- Betweenness on metagraph — find bridge concepts
-- SELECT e.label, e.type, bc.centrality
-- FROM onager_ctr_betweenness((SELECT src, dst FROM metagraph_flat_edges)) bc
-- JOIN entities e ON e.id = bc.node_id
-- ORDER BY bc.centrality DESC;

-- Link prediction on metagraph — what connections are missing?
-- SELECT e1.label, e2.label, lp.score
-- FROM onager_lnk_adamic_adar((SELECT src, dst FROM metagraph_flat_edges)) lp
-- JOIN entities e1 ON e1.id = lp.node1
-- JOIN entities e2 ON e2.id = lp.node2
-- ORDER BY lp.score DESC LIMIT 10;
