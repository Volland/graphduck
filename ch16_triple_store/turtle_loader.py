#!/usr/bin/env python3
"""
GraphDuck Chapter 16: RDF/Turtle Data Loader and Exporter

This module provides helper functions to load RDF Turtle files into DuckDB
and export DuckDB graph data back to RDF Turtle format.
"""

import duckdb
from rdflib import Graph


def load_turtle_to_duckdb(db_path: str, turtle_file: str) -> None:
    """
    Load a Turtle RDF file into DuckDB.

    Args:
        db_path: Path to the DuckDB database file (will be created if it doesn't exist)
        turtle_file: Path to the Turtle (.ttl) RDF file to import

    Example:
        load_turtle_to_duckdb('rag.db', 'ontology.ttl')
    """
    conn = duckdb.connect(db_path)

    # Parse Turtle file
    g = Graph()
    g.parse(turtle_file, format='turtle')

    # Convert RDF to DuckDB triples
    for s, p, o in g:
        subject = str(s)
        predicate = str(p)
        object_val = str(o)

        # Determine object type
        if str(o).startswith('http://') or str(o).startswith('https://'):
            object_type = 'uri'
        else:
            try:
                float(object_val)
                object_type = 'literal_double'
            except ValueError:
                try:
                    int(object_val)
                    object_type = 'literal_int'
                except ValueError:
                    object_type = 'literal_string'

        conn.execute("""
            INSERT INTO triples (subject, predicate, object, object_type)
            VALUES (?, ?, ?, ?)
        """, [subject, predicate, object_val, object_type])

    conn.commit()
    print(f"Successfully loaded {turtle_file} into {db_path}")


def export_duckdb_to_turtle(db_path: str, output_file: str) -> None:
    """
    Export DuckDB graph data as RDF Triples in Turtle format.

    Args:
        db_path: Path to the DuckDB database file
        output_file: Path where the Turtle output file will be written

    Example:
        export_duckdb_to_turtle('rag.db', 'output.ttl')
    """
    conn = duckdb.connect(db_path)

    # Query all triples
    result = conn.execute("""
        SELECT subject, predicate, object, object_type
        FROM triples
        ORDER BY subject, predicate
    """).fetchall()

    # Write Turtle
    with open(output_file, 'w') as f:
        f.write("@prefix ex: <http://example.com/> .\n")
        f.write("@prefix schema: <http://schema.org/> .\n\n")

        current_subject = None
        for subject, predicate, obj, obj_type in result:
            if subject != current_subject:
                if current_subject is not None:
                    f.write(" .\n\n")
                f.write(f"<{subject}>\n")
                current_subject = subject

            # Format object
            if obj_type == 'uri':
                obj_formatted = f"<{obj}>"
            else:
                obj_formatted = f'"{obj}"'

            # Extract local name for predicate
            pred_local = predicate.split('/')[-1]
            f.write(f"  schema:{pred_local} {obj_formatted} ;\n")

        f.write(" .\n")

    print(f"Successfully exported triples to {output_file}")


if __name__ == "__main__":
    # Example usage:
    # load_turtle_to_duckdb('rag.db', 'ontology.ttl')
    # export_duckdb_to_turtle('rag.db', 'output.ttl')
    pass
