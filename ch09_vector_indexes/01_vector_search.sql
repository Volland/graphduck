-- GraphDuck Chapter 9: Vector Indexes in DuckDB
-- Requires: INSTALL vss; LOAD vss;

-- ============================================================================
-- SECTION: Enable Vector Similarity Search Extension
-- ============================================================================

INSTALL vss;
LOAD vss;

-- ============================================================================
-- SECTION: Storing Embeddings - Fixed Size Vectors
-- ============================================================================

CREATE TABLE node_embeddings (
    node_id INTEGER PRIMARY KEY,
    label VARCHAR,
    embedding FLOAT[384],  -- 384-dimensional MiniLM embeddings
    embedding_model VARCHAR,  -- 'MiniLM', 'BGE-base', 'OpenAI-3-small'
    learned_at TIMESTAMP,
    FOREIGN KEY (node_id) REFERENCES nodes(id)
);

-- ============================================================================
-- SECTION: Storing Embeddings - Variable Size Vectors
-- ============================================================================

CREATE TABLE node_embeddings_var (
    node_id INTEGER PRIMARY KEY,
    label VARCHAR,
    embedding FLOAT[],  -- variable-length array
    embedding_dimension INTEGER,
    embedding_model VARCHAR,
    learned_at TIMESTAMP
);

-- ============================================================================
-- SECTION: Storing Embeddings - Dense Binary Format
-- ============================================================================

CREATE TABLE node_embeddings_binary (
    node_id INTEGER PRIMARY KEY,
    embedding_blob BLOB,  -- raw binary data
    embedding_dimension INTEGER,
    embedding_model VARCHAR,
    embedding_format VARCHAR,  -- 'float32_le', etc.
    learned_at TIMESTAMP
);

-- ============================================================================
-- SECTION: Creating HNSW Vector Index
-- ============================================================================

CREATE INDEX idx_node_embedding_hnsw
ON node_embeddings USING HNSW (embedding)
WITH (metric = 'cosine', ef_construction = 128, ef_search = 16, M = 8);

-- ============================================================================
-- SECTION: Vector Search - Cosine Similarity
-- ============================================================================

-- Using array_cosine_similarity (returns similarity, not distance)
SELECT
    node_id,
    label,
    array_cosine_similarity(embedding, $1) AS similarity
FROM node_embeddings
ORDER BY similarity DESC
LIMIT 10;

-- ============================================================================
-- SECTION: Vector Search - Euclidean Distance
-- ============================================================================

SELECT
    node_id,
    label,
    array_distance(embedding, $1) AS distance
FROM node_embeddings
WHERE embedding IS NOT NULL
ORDER BY distance ASC
LIMIT 10;

-- ============================================================================
-- SECTION: Vector Search + Graph Traversal Pipeline
-- ============================================================================

-- Step 1: Find semantically similar nodes via vector search
-- Step 2: Expand via graph edges (one hop)
-- Step 3: Rank by combined similarity + graph importance

WITH seed_nodes AS (
    SELECT
        node_id,
        label,
        array_cosine_similarity(embedding, $1::FLOAT[384]) AS similarity
    FROM node_embeddings
    WHERE embedding IS NOT NULL
    ORDER BY similarity DESC
    LIMIT 5
),
expanded AS (
    SELECT DISTINCT
        n2.node_id,
        n2.label,
        s.similarity,
        'vector_seed' AS discovery_method
    FROM seed_nodes s
    JOIN nodes n2 ON n2.id = s.node_id

    UNION ALL

    SELECT DISTINCT
        le.to_node_id,
        n2.label,
        s.similarity * 0.8 AS similarity,  -- decay similarity through edges
        'graph_expand' AS discovery_method
    FROM seed_nodes s
    JOIN similar_edges le ON le.from_node_id = s.node_id
    JOIN nodes n2 ON n2.id = le.to_node_id
),
ranked AS (
    SELECT
        node_id,
        label,
        similarity,
        discovery_method,
        ROW_NUMBER() OVER (PARTITION BY node_id ORDER BY similarity DESC) AS rn
    FROM expanded
)
SELECT node_id, label, similarity, discovery_method
FROM ranked
WHERE rn = 1
ORDER BY similarity DESC
LIMIT 20;

-- ============================================================================
-- SECTION: Filtering Which Nodes Get Embeddings
-- ============================================================================

-- Only embed content-rich nodes
INSERT INTO node_embeddings (node_id, label, embedding, embedding_model)
SELECT
    id,
    label,
    $1::FLOAT[384],  -- placeholder for embedding API result
    'MiniLM-L6-v2'
FROM nodes
WHERE layer IN ('domain', 'instance')
  AND label IS NOT NULL
  AND LENGTH(label) > 3;

-- ============================================================================
-- SECTION: Enable httpfs for Embedding API Calls
-- ============================================================================

INSTALL httpfs;
LOAD httpfs;

-- ============================================================================
-- SECTION: Create Macro to Fetch Embeddings from API
-- ============================================================================

-- Note: DuckDB scalar macros use this syntax.
-- For production use, consider using Python UDFs via the
-- duckdb Python API instead, which gives you full control
-- over HTTP requests, batching, and error handling.
CREATE OR REPLACE MACRO get_embedding(text_input) AS (
    json_extract(
        http_get(
            'https://api.embedding-service.com/embed?text=' || url_encode(text_input)
        ),
        '$.embedding'
    )::FLOAT[]
);

-- ============================================================================
-- SECTION: Apply Embeddings to All Unembedded Nodes
-- ============================================================================

INSERT INTO node_embeddings (node_id, label, embedding, embedding_model, learned_at)
SELECT
    n.id,
    n.label,
    get_embedding(n.label),
    'external-api',
    NOW()
FROM nodes n
LEFT JOIN node_embeddings ne ON n.id = ne.node_id
WHERE ne.node_id IS NULL
  AND n.layer IN ('domain', 'instance');

-- ============================================================================
-- SECTION: Batch Embedding Updates
-- ============================================================================

CREATE TABLE pending_embeddings AS
SELECT id, label
FROM nodes
WHERE id NOT IN (SELECT node_id FROM node_embeddings)
  AND layer IN ('domain', 'instance')
LIMIT 100;

-- Call API with batch, then insert results
INSERT INTO node_embeddings (node_id, label, embedding, embedding_model)
SELECT
    pe.id,
    pe.label,
    get_batch_embeddings(pe.label),
    'batch-api'
FROM pending_embeddings pe;

-- ============================================================================
-- SECTION: Enable Full-Text Search Extension
-- ============================================================================

INSTALL fts;
LOAD fts;

-- ============================================================================
-- SECTION: Create Full-Text Search Index
-- ============================================================================

-- DuckDB uses PRAGMA to create FTS indexes (not SQLite's CREATE VIRTUAL TABLE)
PRAGMA create_fts_index('nodes', 'id', 'label');

-- ============================================================================
-- SECTION: Hybrid Search - Vector + Full-Text (BM25)
-- ============================================================================

-- fts_main_nodes is the FTS index table created by the PRAGMA above
WITH fts_results AS (
    SELECT id, fts_main_nodes.match_bm25(id, $2::VARCHAR) AS bm25_score
    FROM nodes
    WHERE bm25_score IS NOT NULL
)
SELECT
    n.id,
    n.label,
    array_cosine_similarity(ne.embedding, $1::FLOAT[384]) AS vector_score,
    COALESCE(fts.bm25_score, 0) AS bm25_score,
    (0.4 * array_cosine_similarity(ne.embedding, $1::FLOAT[384]) +
     0.6 * COALESCE(fts.bm25_score, 0) / 100) AS combined_score
FROM nodes n
JOIN node_embeddings ne ON n.id = ne.node_id
LEFT JOIN fts_results fts ON n.id = fts.id
WHERE ne.embedding IS NOT NULL
ORDER BY combined_score DESC
LIMIT 20;

-- ============================================================================
-- SECTION: Complete Example - Semantic Search Over Knowledge Graph
-- ============================================================================

-- Setup
INSTALL vss;
LOAD vss;

-- Create schema
CREATE TABLE nodes (
    id INTEGER PRIMARY KEY,
    label VARCHAR,
    layer VARCHAR,
    learned_at TIMESTAMP
);

CREATE TABLE node_embeddings (
    node_id INTEGER PRIMARY KEY,
    label VARCHAR,
    embedding FLOAT[384],
    embedding_model VARCHAR,
    FOREIGN KEY (node_id) REFERENCES nodes(id)
);

CREATE TABLE similar_edges (
    from_node_id INTEGER NOT NULL,
    to_node_id INTEGER NOT NULL,
    similarity DOUBLE,
    PRIMARY KEY (from_node_id, to_node_id)
);

CREATE INDEX idx_node_embedding_hnsw
ON node_embeddings USING HNSW (embedding)
WITH (metric = 'cosine');

-- Insert sample nodes
INSERT INTO nodes VALUES
    (1, 'Distributed consensus algorithms', 'domain', NOW()),
    (2, 'Raft protocol', 'domain', NOW()),
    (3, 'Byzantine fault tolerance', 'domain', NOW()),
    (4, 'Merkle trees', 'domain', NOW()),
    (5, 'Blockchain', 'instance', NOW());

-- Sample edges (these would normally be learned from data)
INSERT INTO similar_edges VALUES
    (2, 3, 0.85),
    (2, 4, 0.72),
    (1, 5, 0.65);

-- Semantic search with graph expansion
PREPARE semantic_graph_search AS
WITH seed_nodes AS (
    SELECT
        node_id,
        label,
        array_cosine_similarity(embedding, $1::FLOAT[384]) AS similarity
    FROM node_embeddings
    ORDER BY similarity DESC
    LIMIT 3
),
expanded AS (
    SELECT DISTINCT node_id, label, similarity, 'seed' AS source
    FROM seed_nodes
    UNION ALL
    SELECT DISTINCT
        se.to_node_id AS node_id,
        ne2.label,
        s.similarity * se.similarity AS similarity,
        'expanded' AS source
    FROM seed_nodes s
    JOIN similar_edges se ON se.from_node_id = s.node_id
    JOIN node_embeddings ne2 ON ne2.node_id = se.to_node_id
)
SELECT node_id, label, similarity, source
FROM expanded
ORDER BY similarity DESC
LIMIT 10;

-- Usage (with actual embedding vector):
-- EXECUTE semantic_graph_search USING [0.1, -0.2, 0.3, ...];
