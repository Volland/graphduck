-- GraphDuck Chapter 13: Hybrid RAG Pipeline in DuckDB

CREATE TABLE chunks (
  id INTEGER PRIMARY KEY,
  document_id VARCHAR,
  chunk_index INTEGER,
  text TEXT,
  embedding FLOAT[384],
  token_count INTEGER,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE entities (
  id INTEGER PRIMARY KEY,
  name VARCHAR UNIQUE,
  entity_type VARCHAR,  -- 'person', 'place', 'organization', 'concept'
  embedding FLOAT[384],
  description TEXT,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE chunk_entities (
  id INTEGER PRIMARY KEY,
  chunk_id INTEGER REFERENCES chunks(id),
  entity_id INTEGER REFERENCES entities(id),
  frequency INTEGER DEFAULT 1,
  position INTEGER
);

CREATE TABLE relationships (
  id INTEGER PRIMARY KEY,
  source_entity_id INTEGER REFERENCES entities(id),
  target_entity_id INTEGER REFERENCES entities(id),
  relationship_type VARCHAR,  -- 'mentions', 'locatedIn', 'knows', 'works_for'
  weight DOUBLE DEFAULT 1.0,
  evidence_chunks JSON,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE pagerank_scores (
  entity_id INTEGER PRIMARY KEY REFERENCES entities(id),
  score DOUBLE,
  computed_at TIMESTAMP
);

CREATE TABLE communities (
  id INTEGER PRIMARY KEY,
  entity_id INTEGER REFERENCES entities(id),
  community_id INTEGER,
  confidence DOUBLE
);


-- Compute PageRank using iterative CREATE OR REPLACE TABLE
--
-- NOTE: Recursive CTEs (WITH RECURSIVE ... UNION ALL) append rows
-- rather than updating them, so they cannot correctly implement
-- iterative PageRank where scores must be updated in place each
-- round. Instead, we use a loop of CREATE OR REPLACE TABLE
-- statements. In Python, wrap this in a for-loop; in pure SQL,
-- execute each iteration as a separate statement.

-- Step 1: Initialize scores
CREATE OR REPLACE TABLE pagerank_scores AS
SELECT
    id AS entity_id,
    1.0 / (SELECT COUNT(*) FROM entities) AS score,
    CURRENT_TIMESTAMP AS computed_at
FROM entities;

-- Step 2: Run one iteration (repeat this 10-20 times)
-- Each execution reads the current scores and writes updated scores.
CREATE OR REPLACE TABLE pagerank_scores AS
SELECT
    e.id AS entity_id,
    (1 - 0.85) / (SELECT COUNT(*) FROM entities) +
    0.85 * COALESCE(SUM(pr.score / out_degree.cnt), 0) AS score,
    CURRENT_TIMESTAMP AS computed_at
FROM entities e
LEFT JOIN relationships r ON e.id = r.target_entity_id
LEFT JOIN pagerank_scores pr ON r.source_entity_id = pr.entity_id
LEFT JOIN (
    SELECT source_entity_id, COUNT(*) AS cnt
    FROM relationships
    GROUP BY source_entity_id
) out_degree ON r.source_entity_id = out_degree.source_entity_id
GROUP BY e.id;

-- In Python, the iteration loop looks like:
-- for i in range(20):
--     conn.execute("""CREATE OR REPLACE TABLE pagerank_scores AS ...""")


-- Hybrid RAG retrieval
-- Given a query embedding, retrieve chunks and entities

CREATE TEMP VIEW hybrid_retrieval AS
WITH vector_search_chunks AS (
  -- Stage 1: Vector search over chunks
  -- (In practice, use an HNSW index for efficiency)
  SELECT
    id,
    document_id,
    text,
    ROW_NUMBER() OVER (ORDER BY similarity DESC) as chunk_rank
  FROM (
    SELECT
      id,
      document_id,
      text,
      -- Compute cosine similarity (simplified)
      DOT_PRODUCT(embedding, $1::FLOAT[384]) as similarity
    FROM chunks
    ORDER BY similarity DESC
    LIMIT 20
  ) ranked_chunks
),
vector_search_entities AS (
  -- Stage 2: Vector search over entities
  SELECT
    id,
    name,
    entity_type,
    ROW_NUMBER() OVER (ORDER BY similarity DESC) as entity_rank
  FROM (
    SELECT
      id,
      name,
      entity_type,
      DOT_PRODUCT(embedding, $1::FLOAT[384]) as similarity
    FROM entities
    ORDER BY similarity DESC
    LIMIT 10
  ) ranked_entities
),
graph_expansion AS (
  -- Stage 3: Expand from seed entities via one-hop
  SELECT DISTINCT
    e.id,
    e.name,
    e.entity_type,
    'expanded' as source,
    r.relationship_type,
    pr.score as pagerank_score
  FROM vector_search_entities vse
  JOIN relationships r ON vse.id = r.source_entity_id
  JOIN entities e ON r.target_entity_id = e.id
  LEFT JOIN pagerank_scores pr ON e.id = pr.entity_id
),
seed_entities AS (
  SELECT
    id,
    name,
    entity_type,
    'seed' as source,
    NULL as relationship_type,
    COALESCE(pr.score, 0.1) as pagerank_score
  FROM vector_search_entities vse
  LEFT JOIN pagerank_scores pr ON vse.id = pr.entity_id
),
all_entities AS (
  SELECT * FROM seed_entities
  UNION ALL
  SELECT * FROM graph_expansion
),
entity_chunks AS (
  -- Associate entities with chunks
  SELECT DISTINCT
    c.id as chunk_id,
    ae.id as entity_id,
    ae.name,
    ae.pagerank_score
  FROM all_entities ae
  JOIN chunk_entities ce ON ae.id = ce.entity_id
  JOIN chunks c ON ce.chunk_id = c.id
),
rrf_ranking AS (
  -- Reciprocal Rank Fusion: merge vector and graph rankings
  SELECT
    vsc.id as chunk_id,
    vsc.text,
    (1.0 / (vsc.chunk_rank + 60)) as vector_rrf_score,
    COALESCE((1.0 / (AVG(ec.entity_id) + 60)), 0) as graph_rrf_score,
    (1.0 / (vsc.chunk_rank + 60)) + COALESCE((1.0 / (AVG(ec.entity_id) + 60)), 0) as combined_score
  FROM vector_search_chunks vsc
  LEFT JOIN entity_chunks ec ON vsc.id = ec.chunk_id
  GROUP BY vsc.id, vsc.text, vsc.chunk_rank
)
SELECT
  chunk_id,
  text,
  vector_rrf_score,
  graph_rrf_score,
  combined_score,
  ROW_NUMBER() OVER (ORDER BY combined_score DESC) as final_rank
FROM rrf_ranking
ORDER BY combined_score DESC
LIMIT 10;
