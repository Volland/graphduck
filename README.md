# GraphDuck - Graph Modeling in DuckDB

Companion code project for the book *"GraphDuck: Modeling Graphs, Metagraphs and Hypergraphs in DuckDB"*.

This repository contains runnable examples demonstrating how to model and query various graph structures using DuckDB's SQL capabilities and extensions.

## Project Overview

GraphDuck provides a comprehensive toolkit for:
- **Basic Graph Modeling**: Creating nodes, edges, and performing graph traversals
- **Advanced Graph Queries**: PageRank, shortest paths, and recursive queries
- **Hypergraphs**: N-ary relationships and higher-order connections
- **Metagraphs**: Edge-as-node models for complex relationships
- **Semantic Spacetime**: Temporal graphs with semantic annotations
- **Vector Search**: Embedding-based similarity and hybrid retrieval
- **Agent Memory Ontology**: Complete schema for AI agent memory systems
- **Promise Graphs**: Tracking agent commitments and outcomes
- **Semantic Web**: Triple stores and RDF-like data structures
- **Hybrid Graph RAG**: Combining vector search with graph traversal for retrieval-augmented generation

## Prerequisites

- Python 3.9 or higher
- pip package manager
- 2GB disk space for DuckDB databases

## Installation

### Quick Start

```bash
pip install duckdb sentence-transformers
```

### Full Installation

```bash
pip install -r requirements.txt
```

## Project Structure

```
graphduck-code/
├── README.md                          # This file
├── requirements.txt                   # Python dependencies
├── examples/
│   ├── 01_basic_graph.sql            # Basic graph modeling (nodes, edges, queries)
│   ├── 02_sql_pagerank.sql           # PageRank algorithm in pure SQL
│   ├── 03_duckpgq_graph.sql          # DuckPGQ extension examples
│   ├── 04_hypergraph.sql             # Hypergraph modeling (n-ary relationships)
│   ├── 05_metagraph.sql              # Metagraph modeling (edge-as-node)
│   ├── 06_semantic_spacetime.sql     # Temporal graphs with semantics
│   ├── 07_vector_search.py           # Vector similarity search
│   ├── 08_memory_ontology.sql        # Agent memory system schema
│   ├── 09_promise_graph.sql          # Agent commitment tracking
│   └── 10_triple_store.sql           # RDF-like triple store
├── hybrid_graph_rag.py                # Hybrid retrieval system (vectors + graphs)
└── graphduck_memory.py                # Reusable agent memory class
```

## How to Run

### SQL Examples

Each SQL example file is self-contained and can be run directly with DuckDB:

```bash
# Using DuckDB CLI
duckdb < examples/01_basic_graph.sql

# Using Python
python -c "import duckdb; duckdb.execute(open('examples/01_basic_graph.sql').read())"
```

**Example 1: Basic Graph Modeling**
```bash
duckdb < examples/01_basic_graph.sql
```
Creates a social network graph, demonstrates neighbor queries, path finding with recursive CTEs, and degree counting.

**Example 2: PageRank Algorithm**
```bash
duckdb < examples/02_sql_pagerank.sql
```
Implements PageRank using 20 iterations of SQL common table expressions.

**Example 3: DuckPGQ Extension**
```bash
duckdb < examples/03_duckpgq_graph.sql
```
Uses DuckDB's property graph extension for MATCH patterns and path queries.

**Example 4: Hypergraphs**
```bash
duckdb < examples/04_hypergraph.sql
```
Models research collaboration hypergraphs with n-ary relationships.

**Example 5: Metagraphs**
```bash
duckdb < examples/05_metagraph.sql
```
Demonstrates edge-as-node patterns for provenance tracking.

**Example 6: Semantic Spacetime**
```bash
duckdb < examples/06_semantic_spacetime.sql
```
Temporal graphs with time trees and knowledge decay queries.

**Example 8: Memory Ontology**
```bash
duckdb < examples/08_memory_ontology.sql
```
Complete DDL for an agent memory system with all relation types.

**Example 9: Promise Graph**
```bash
duckdb < examples/09_promise_graph.sql
```
Models agent commitments, assessments, and decision points.

**Example 10: Triple Store**
```bash
duckdb < examples/10_triple_store.sql
```
RDF-like triple store with SPARQL-equivalent SQL queries.

### Python Examples

**Example 7: Vector Search**
```bash
python examples/07_vector_search.py
```
Demonstrates HNSW vector indexing and similarity search.

**Hybrid Graph RAG**
```bash
# Ingest documents
python hybrid_graph_rag.py doc1.md doc2.md doc3.md

# Query the built graph
python hybrid_graph_rag.py --query "What is the main topic?"

# Display statistics
python hybrid_graph_rag.py --stats
```

**GraphDuck Memory Class**
```bash
python graphduck_memory.py
```
Complete agent memory implementation with entity storage, fact assertions, events, and hybrid retrieval.

## Key Concepts

### Graphs
The fundamental model: nodes and directed edges. Used for networks, hierarchies, and dependencies.

### Hypergraphs
Edges that connect multiple nodes simultaneously. Perfect for modeling collaboration, group participation, and n-ary relationships.

### Metagraphs
Graphs where edges themselves are first-class entities that can have properties and relationships. Enables provenance tracking and meta-reasoning.

### Semantic Spacetime
Extension of metagraphs with temporal dimensions. Models knowledge with both semantic relationships and time-indexed snapshots.

### Hybrid Retrieval
Combines vector embeddings (semantic similarity) with graph structure (relationships) for more intelligent search and context building.

## Resources

- **Book**: [GraphDuck on Leanpub](https://leanpub.com/graphduck)
- **GitHub**: [github.com/Volland/graphduck](https://github.com/Volland/graphduck)
- **DuckDB**: [duckdb.org](https://duckdb.org)
- **DuckPGQ**: [duckdb.org/docs/extensions/duckpgq](https://duckdb.org/docs/extensions/duckpgq)

## License

MIT License - See LICENSE file for details

## Contributing

Examples and improvements welcome. Please follow the same code style and include docstrings/comments.

---

*Built with DuckDB - The SQL OLAP Database*
