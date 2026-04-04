# GraphDuck — Code Examples

Companion code repository for **GraphDuck: Graph Modeling for DuckDB** by Volodymyr Pavlyshyn.

All examples run on [DuckDB](https://duckdb.org/) and assume familiarity with SQL. Python examples require DuckDB's Python client.

## Prerequisites

- DuckDB >= 1.0 (`pip install duckdb`)
- Python >= 3.10 (for Python examples)
- DuckDB extensions used in various chapters:
  - `duckpgq` — SQL/PGQ graph pattern matching (Chapters 3, 7, 20)
  - `vss` — HNSW vector similarity search (Chapter 9)
  - `fts` — Full-text search (Chapter 13)
  - Onager — Graph algorithms (Chapter 20)

Install extensions from the DuckDB CLI:

```sql
INSTALL duckpgq FROM community;
LOAD duckpgq;

INSTALL vss;
LOAD vss;

INSTALL fts;
LOAD fts;
```

## Repository Structure

```
graphduck/
├── ch01_graph_basics/
│   └── 01_schema_and_queries.sql      # Property graph schema, basic queries, recursive CTE
├── ch02_sql_graph_modeling/
│   └── 01_schema_patterns.sql          # Schema design patterns, PageRank, community detection
├── ch03_cypher_pgql/
│   └── 01_duckpgq_examples.sql         # DuckPGQ setup, GRAPH_TABLE queries, SQL vs PGQL
├── ch04_ontology/
│   └── 01_typed_schemas.sql            # ENUM, STRUCT, MAP, UNION types; wiring matrix
├── ch06_hypergraph/
│   └── 01_hypergraph_models.sql        # Bipartite hypergraph models, research collaboration
├── ch07_metagraphs/
│   └── 01_metagraph_bipartite.sql      # 6-table bipartite edge-node pattern, meta-reasoning
├── ch08_semantic_spacetime/
│   └── 01_semantic_spacetime.sql       # Four relation types, temporal snapshots, time tree
├── ch09_vector_indexes/
│   └── 01_vector_search.sql            # HNSW indexes, cosine similarity, hybrid pipeline
├── ch10_memory_design/
│   └── 01_memory_ontology.sql          # Memory ontology tables, time tree initialization
├── ch11_agentic_memory/
│   └── memory_agent.py                 # MemoryAgent class — episodic, semantic, procedural
├── ch13_hybrid_rag/
│   ├── 01_rag_schema_and_queries.sql   # RAG schema, PageRank iteration, RRF retrieval
│   ├── hybrid_graph_rag.py             # HybridGraphRAG pipeline class
│   └── text_processing.py              # Chunking and entity extraction utilities
├── ch14_promise_graphs/
│   └── 01_promise_ontology.sql         # Promise Theory — 11 node tables, 20 edge tables
├── ch16_triple_store/
│   ├── 01_triple_store.sql             # RDF triples in SQL, SPARQL-in-SQL patterns
│   └── turtle_loader.py                # Turtle RDF import/export
├── ch20_graph_algorithms/
│   └── 01_algorithms.sql               # DuckPGQ + Onager: 40+ graph algorithms
├── diagrams/                           # Mermaid ERD diagrams for each chapter
├── requirements.txt
└── .gitignore
```

## Running SQL Examples

Open any `.sql` file in the DuckDB CLI or execute it directly:

```bash
duckdb < ch01_graph_basics/01_schema_and_queries.sql
```

Or run individual sections by pasting into the DuckDB REPL:

```bash
duckdb
```

## Running Python Examples

```bash
pip install -r requirements.txt
python ch11_agentic_memory/memory_agent.py
python ch13_hybrid_rag/hybrid_graph_rag.py
```

## Chapter-Code Map

| Chapter | Title | Code |
|---------|-------|------|
| 1 | Graph Basics in DuckDB | `ch01_graph_basics/` |
| 2 | Graph Modeling in Pure SQL | `ch02_sql_graph_modeling/` |
| 3 | Cypher & PGQL Extensions | `ch03_cypher_pgql/` |
| 4 | Ontology Design | `ch04_ontology/` |
| 6 | Hypergraphs | `ch06_hypergraph/` |
| 7 | Metagraphs | `ch07_metagraphs/` |
| 8 | Semantic Spacetime | `ch08_semantic_spacetime/` |
| 9 | Vector Indexes & Similarity | `ch09_vector_indexes/` |
| 10 | Memory Design | `ch10_memory_design/` |
| 11 | Agentic Memory Patterns | `ch11_agentic_memory/` |
| 13 | Hybrid Graph RAG Pipeline | `ch13_hybrid_rag/` |
| 14 | Promise Graphs | `ch14_promise_graphs/` |
| 16 | Triple Stores in SQL | `ch16_triple_store/` |
| 20 | Graph Algorithms (DuckPGQ + Onager) | `ch20_graph_algorithms/` |

Chapters 5, 12, 15, 17-19, and 21 are prose-only and have no standalone code.

## Resources

- **Book**: [GraphDuck on Leanpub](https://leanpub.com/graphduck)
- **GitHub**: [github.com/Volland/graphduck](https://github.com/Volland/graphduck)
- **DuckDB**: [duckdb.org](https://duckdb.org)

## License

Code examples are provided under the MIT License. The book text is (c) Volodymyr Pavlyshyn.
