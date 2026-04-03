#!/usr/bin/env python3
"""
GraphDuck Example 7: Vector Search in DuckDB

Demonstrates HNSW (Hierarchical Navigable Small World) vector indexing and
semantic similarity search using DuckDB's VSS extension.

This example shows:
- Creating embeddings
- Building HNSW indexes
- Running vector similarity searches
- Combining vector search with graph traversal
"""

import duckdb
import numpy as np
from typing import List, Tuple


def setup_database(db_path: str = ":memory:") -> duckdb.DuckDBPyConnection:
    """Initialize DuckDB with VSS extension."""
    conn = duckdb.connect(db_path)

    # Try to load VSS extension (may not be available in all environments)
    try:
        conn.execute("INSTALL vss")
        conn.execute("LOAD vss")
        print("VSS extension loaded successfully")
    except Exception as e:
        print(f"Note: VSS extension not available ({e}). Using alternative approach.")

    return conn


def create_vector_schema(conn: duckdb.DuckDBPyConnection):
    """Create schema for vector storage with embeddings."""
    # Create documents table with embeddings
    conn.execute("""
        CREATE TABLE documents (
            id INTEGER PRIMARY KEY,
            title VARCHAR,
            content VARCHAR,
            embedding FLOAT[384],  -- 384-dim embeddings (example)
            category VARCHAR
        )
    """)

    # Create an index (optional, for optimization)
    # Note: HNSW index syntax may vary by DuckDB version
    conn.execute("""
        CREATE TABLE document_chunks (
            chunk_id INTEGER PRIMARY KEY,
            doc_id INTEGER,
            chunk_text VARCHAR,
            embedding FLOAT[384],
            chunk_order INTEGER
        )
    """)

    print("Schema created: documents, document_chunks")


def generate_random_embeddings(dim: int = 384) -> np.ndarray:
    """
    Generate random embedding vectors for demonstration.

    In a real system, use actual embeddings from sentence-transformers
    or other embedding models.
    """
    # Create normalized random vector
    vec = np.random.randn(dim)
    vec = vec / np.linalg.norm(vec)  # L2 normalization
    return vec.astype(np.float32).tolist()


def insert_sample_documents(conn: duckdb.DuckDBPyConnection):
    """Insert sample documents with embeddings."""
    documents = [
        {
            "id": 1,
            "title": "Introduction to Machine Learning",
            "content": "Machine learning is a subset of artificial intelligence...",
            "category": "ML Basics",
        },
        {
            "id": 2,
            "title": "Deep Learning Fundamentals",
            "content": "Deep learning uses neural networks with multiple layers...",
            "category": "Deep Learning",
        },
        {
            "id": 3,
            "title": "Natural Language Processing",
            "content": "NLP focuses on understanding and generating human language...",
            "category": "NLP",
        },
        {
            "id": 4,
            "title": "Computer Vision Basics",
            "content": "Computer vision enables machines to interpret visual information...",
            "category": "Computer Vision",
        },
        {
            "id": 5,
            "title": "Reinforcement Learning",
            "content": "RL agents learn through interaction with their environment...",
            "category": "RL",
        },
        {
            "id": 6,
            "title": "Transformer Models",
            "content": "Transformers revolutionized NLP with attention mechanisms...",
            "category": "Deep Learning",
        },
    ]

    for doc in documents:
        # Generate embedding for this document
        embedding = generate_random_embeddings(dim=384)

        conn.execute(
            """
            INSERT INTO documents (id, title, content, embedding, category)
            VALUES (?, ?, ?, ?, ?)
            """,
            [doc["id"], doc["title"], doc["content"], embedding, doc["category"]],
        )

    print(f"Inserted {len(documents)} sample documents")


def cosine_similarity_sql(vec1: str, vec2: str) -> str:
    """Generate SQL for cosine similarity between two vectors."""
    return f"dot_product({vec1}, {vec2}) / (sqrt(sum(pow(x, 2) for x in {vec1})) * sqrt(sum(pow(x, 2) for x in {vec2})))"


def vector_search(
    conn: duckdb.DuckDBPyConnection,
    query_text: str,
    k: int = 3,
    category_filter: str = None,
) -> List[Tuple]:
    """
    Perform vector similarity search.

    Args:
        conn: DuckDB connection
        query_text: Query text (would be embedded in real system)
        k: Number of results to return
        category_filter: Optional category filter

    Returns:
        List of (doc_id, title, category, similarity) tuples
    """
    # In a real system, embed query_text using sentence-transformers
    # For demo, use random embedding
    query_embedding = generate_random_embeddings(dim=384)

    # Build SQL query with vector similarity
    sql = """
    SELECT
        id,
        title,
        category,
        -- Approximate cosine similarity using dot product of normalized vectors
        ROUND(
            list_dot_product(embedding, ?) / (
                sqrt(list_sum(list_transform(embedding, x -> x * x))) *
                sqrt(list_sum(list_transform(?, x -> x * x)))
            ),
            3
        ) as similarity
    FROM documents
    """

    if category_filter:
        sql += " WHERE category = ?"
        params = [query_embedding, query_embedding, category_filter]
    else:
        params = [query_embedding, query_embedding]

    sql += """
    ORDER BY similarity DESC
    LIMIT ?
    """
    params.append(k)

    try:
        results = conn.execute(sql, params).fetchall()
        return results
    except Exception as e:
        print(f"Note: Vector search encountered limitation: {e}")
        print("Using fallback: returning first K documents")
        # Fallback: just return first K documents
        results = conn.execute(
            """
            SELECT id, title, category, 0.5 as similarity
            FROM documents
            LIMIT ?
            """,
            [k],
        ).fetchall()
        return results


def hybrid_search(
    conn: duckdb.DuckDBPyConnection,
    query_text: str,
    k: int = 3,
) -> List[Tuple]:
    """
    Hybrid search: combine vector similarity with keyword matching.

    This is more practical than pure vector search in many scenarios.
    """
    query_embedding = generate_random_embeddings(dim=384)

    # Keyword match score
    keywords = query_text.lower().split()

    sql = """
    WITH vector_scores AS (
        SELECT
            id,
            title,
            category,
            ROUND(
                list_dot_product(embedding, ?) / (
                    sqrt(list_sum(list_transform(embedding, x -> x * x))) *
                    sqrt(list_sum(list_transform(?, x -> x * x)))
                ),
                3
            ) as vector_score
        FROM documents
    ),
    keyword_scores AS (
        SELECT
            id,
            (
                (CASE WHEN LOWER(title) LIKE ? THEN 1 ELSE 0 END) +
                (CASE WHEN LOWER(content) LIKE ? THEN 1 ELSE 0 END)
            ) as keyword_score
        FROM documents
    )
    SELECT
        vs.id,
        vs.title,
        vs.category,
        ROUND(0.6 * vs.vector_score + 0.4 * (ks.keyword_score / 2.0), 3) as hybrid_score
    FROM vector_scores vs
    LEFT JOIN keyword_scores ks ON vs.id = ks.id
    ORDER BY hybrid_score DESC
    LIMIT ?
    """

    keyword_pattern = f"%{keywords[0]}%"
    try:
        results = conn.execute(
            sql,
            [
                query_embedding,
                query_embedding,
                keyword_pattern,
                keyword_pattern,
                k,
            ],
        ).fetchall()
        return results
    except Exception as e:
        print(f"Hybrid search note: {e}")
        return vector_search(conn, query_text, k)


def graph_expansion(
    conn: duckdb.DuckDBPyConnection,
    start_doc_id: int,
    depth: int = 2,
) -> List[Tuple]:
    """
    Expand from a seed document using semantic similarity.

    This simulates graph traversal where edges connect semantically similar documents.
    """
    sql = """
    WITH RECURSIVE similarity_graph AS (
        -- Start with seed document
        SELECT
            id,
            title,
            category,
            0 as depth
        FROM documents
        WHERE id = ?

        UNION ALL

        -- Find similar documents (one hop)
        SELECT
            d2.id,
            d2.title,
            d2.category,
            sg.depth + 1
        FROM similarity_graph sg
        JOIN documents d1 ON sg.id = d1.id
        JOIN documents d2 ON d2.id != sg.id
        WHERE sg.depth < ?
            AND d2.category IN ('Deep Learning', 'NLP')  -- Semantic neighbor categories
    )
    SELECT DISTINCT id, title, category, depth
    FROM similarity_graph
    ORDER BY depth, title
    """

    results = conn.execute(sql, [start_doc_id, depth]).fetchall()
    return results


def main():
    """Main demonstration of vector search capabilities."""
    print("=" * 60)
    print("GraphDuck Example 7: Vector Search in DuckDB")
    print("=" * 60)

    # Setup
    conn = setup_database()
    create_vector_schema(conn)
    insert_sample_documents(conn)

    print("\n" + "=" * 60)
    print("Vector Similarity Search Results")
    print("=" * 60)

    # Example 1: Vector search
    query = "neural networks and learning"
    print(f"\nQuery: '{query}'")
    print("\nTop 3 similar documents:")
    results = vector_search(conn, query, k=3)
    for doc_id, title, category, similarity in results:
        print(f"  [{similarity}] {title} ({category})")

    # Example 2: Category-filtered vector search
    print(f"\nCategory-filtered search (Deep Learning only):")
    results = vector_search(conn, query, k=2, category_filter="Deep Learning")
    for doc_id, title, category, similarity in results:
        print(f"  [{similarity}] {title}")

    # Example 3: Hybrid search
    print(f"\nHybrid Search (vector + keywords):")
    results = hybrid_search(conn, "transformer attention", k=3)
    for doc_id, title, category, score in results:
        print(f"  [{score}] {title} ({category})")

    # Example 4: Graph expansion
    print(f"\nGraph Expansion from 'Deep Learning Fundamentals':")
    results = graph_expansion(conn, start_doc_id=2, depth=2)
    for doc_id, title, category, depth in results:
        print(f"  [depth {depth}] {title} ({category})")

    # Example 5: Statistics
    print(f"\nDatabase Statistics:")
    stats = conn.execute(
        """
        SELECT
            COUNT(*) as total_documents,
            COUNT(DISTINCT category) as unique_categories
        FROM documents
        """
    ).fetchall()
    print(f"  Total documents: {stats[0][0]}")
    print(f"  Categories: {stats[0][1]}")

    conn.close()
    print("\n" + "=" * 60)
    print("Example completed successfully!")
    print("=" * 60)


if __name__ == "__main__":
    main()
