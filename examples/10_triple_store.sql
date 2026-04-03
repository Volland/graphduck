-- GraphDuck Example 10: Triple Store
-- RDF-like semantic web implementation in DuckDB.
-- Demonstrates storing and querying RDF triples and named graphs.

-- Core tables for triple store
CREATE TABLE resources (
    id VARCHAR PRIMARY KEY,
    uri VARCHAR UNIQUE,
    local_name VARCHAR,
    namespace VARCHAR,
    type VARCHAR,  -- 'Class', 'Property', 'Individual'
    label VARCHAR,
    comment VARCHAR
);

CREATE TABLE triples (
    id INTEGER PRIMARY KEY,
    subject_id VARCHAR,
    predicate_id VARCHAR,
    object_id VARCHAR,
    object_literal VARCHAR,  -- For literal values
    object_type VARCHAR,  -- 'resource', 'literal', 'langstring'
    language_tag VARCHAR,
    datatype VARCHAR,
    graph_id VARCHAR DEFAULT 'default',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (subject_id) REFERENCES resources(id),
    FOREIGN KEY (predicate_id) REFERENCES resources(id),
    FOREIGN KEY (object_id) REFERENCES resources(id)
);

CREATE TABLE named_graphs (
    id VARCHAR PRIMARY KEY,
    label VARCHAR,
    description VARCHAR,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Insert RDF vocabulary resources (core ontology)
INSERT INTO resources VALUES
    -- RDF/RDFS vocabulary
    ('rdf_type', 'http://www.w3.org/1999/02/22-rdf-syntax-ns#type', 'type', 'rdf', 'Property', 'type', 'Instance of class'),
    ('rdf_label', 'http://www.w3.org/2000/01/rdf-schema#label', 'label', 'rdfs', 'Property', 'label', 'Human-readable name'),
    ('rdf_comment', 'http://www.w3.org/2000/01/rdf-schema#comment', 'comment', 'rdfs', 'Property', 'comment', 'Description'),
    ('rdf_subClassOf', 'http://www.w3.org/2000/01/rdf-schema#subClassOf', 'subClassOf', 'rdfs', 'Property', 'subclass of', 'Hierarchical relationship'),

    -- OWL classes
    ('owl_Class', 'http://www.w3.org/2002/07/owl#Class', 'Class', 'owl', 'Class', 'Class', 'OWL Class'),
    ('owl_DatatypeProperty', 'http://www.w3.org/2002/07/owl#DatatypeProperty', 'DatatypeProperty', 'owl', 'Class', 'Datatype Property', ''),

    -- Sample domain ontology: Machine Learning
    ('ml_Algorithm', 'http://example.com/ml#Algorithm', 'Algorithm', 'ml', 'Class', 'Algorithm', 'ML Algorithm'),
    ('ml_NeuralNetwork', 'http://example.com/ml#NeuralNetwork', 'NeuralNetwork', 'ml', 'Class', 'Neural Network', 'Type of algorithm'),
    ('ml_SupervisedLearning', 'http://example.com/ml#SupervisedLearning', 'SupervisedLearning', 'ml', 'Class', 'Supervised Learning', 'Learning paradigm'),
    ('ml_hasParameter', 'http://example.com/ml#hasParameter', 'hasParameter', 'ml', 'Property', 'has parameter', 'Algorithm parameter'),
    ('ml_usesDataset', 'http://example.com/ml#usesDataset', 'usesDataset', 'ml', 'Property', 'uses dataset', 'Data used'),

    -- Specific algorithm instances
    ('ml_LogisticRegression', 'http://example.com/ml/LogisticRegression', 'LogisticRegression', 'ml', 'Individual', 'Logistic Regression', 'Classification algorithm'),
    ('ml_RandomForest', 'http://example.com/ml/RandomForest', 'RandomForest', 'ml', 'Individual', 'Random Forest', 'Ensemble method'),
    ('ml_DeepNeuralNetwork', 'http://example.com/ml/DeepNeuralNetwork', 'DeepNeuralNetwork', 'ml', 'Individual', 'Deep Neural Network', 'Multi-layer network'),
    ('ml_Transformer', 'http://example.com/ml/Transformer', 'Transformer', 'ml', 'Individual', 'Transformer', 'Attention-based architecture'),

    -- Datasets
    ('ml_ImageNet', 'http://example.com/datasets/ImageNet', 'ImageNet', 'ml', 'Individual', 'ImageNet', 'Large image dataset'),
    ('ml_MNIST', 'http://example.com/datasets/MNIST', 'MNIST', 'ml', 'Individual', 'MNIST', 'Handwritten digits dataset'),
    ('ml_BERT_Dataset', 'http://example.com/datasets/BERT_Dataset', 'BERT_Dataset', 'ml', 'Individual', 'BERT Training Data', 'Text corpus'),

    -- Research papers
    ('ml_Hinton2012', 'http://example.com/papers/Hinton2012', 'Hinton2012', 'ml', 'Individual', 'Imagenet Classification with Deep Convolutional Neural Networks', 'Landmark DL paper'),
    ('ml_Vaswani2017', 'http://example.com/papers/Vaswani2017', 'Vaswani2017', 'ml', 'Individual', 'Attention is All You Need', 'Transformer paper');

-- Insert named graphs
INSERT INTO named_graphs VALUES
    ('default', 'Default Graph', 'Default RDF graph'),
    ('ml_research', 'ML Research', 'Machine learning research knowledge graph'),
    ('algorithms', 'Algorithms', 'Algorithm descriptions and relationships');

-- Insert triples defining class hierarchy
INSERT INTO triples VALUES
    -- Class definitions
    (1, 'ml_Algorithm', 'rdf_type', 'owl_Class', NULL, 'resource', NULL, NULL, 'algorithms'),
    (2, 'ml_NeuralNetwork', 'rdf_type', 'owl_Class', NULL, 'resource', NULL, NULL, 'algorithms'),
    (3, 'ml_SupervisedLearning', 'rdf_type', 'owl_Class', NULL, 'resource', NULL, NULL, 'algorithms'),

    -- Labels
    (10, 'ml_NeuralNetwork', 'rdf_label', NULL, 'Neural Network', 'literal', NULL, NULL, 'algorithms'),
    (11, 'ml_SupervisedLearning', 'rdf_label', NULL, 'Supervised Learning', 'literal', NULL, NULL, 'algorithms'),

    -- Class hierarchy
    (20, 'ml_NeuralNetwork', 'rdf_subClassOf', 'ml_Algorithm', NULL, 'resource', NULL, NULL, 'algorithms'),
    (21, 'ml_SupervisedLearning', 'rdf_subClassOf', 'ml_Algorithm', NULL, 'resource', NULL, NULL, 'algorithms'),

    -- Instances
    (30, 'ml_LogisticRegression', 'rdf_type', 'ml_SupervisedLearning', NULL, 'resource', NULL, NULL, 'ml_research'),
    (31, 'ml_RandomForest', 'rdf_type', 'ml_SupervisedLearning', NULL, 'resource', NULL, NULL, 'ml_research'),
    (32, 'ml_DeepNeuralNetwork', 'rdf_type', 'ml_NeuralNetwork', NULL, 'resource', NULL, NULL, 'ml_research'),
    (33, 'ml_Transformer', 'rdf_type', 'ml_NeuralNetwork', NULL, 'resource', NULL, NULL, 'ml_research'),

    -- Algorithm properties
    (40, 'ml_LogisticRegression', 'ml_hasParameter', NULL, 'learning_rate', 'literal', NULL, 'float', 'ml_research'),
    (41, 'ml_RandomForest', 'ml_hasParameter', NULL, 'num_trees', 'literal', NULL, 'integer', 'ml_research'),
    (42, 'ml_DeepNeuralNetwork', 'ml_hasParameter', NULL, 'hidden_layers', 'literal', NULL, 'integer', 'ml_research'),

    -- Dataset usage
    (50, 'ml_DeepNeuralNetwork', 'ml_usesDataset', 'ml_ImageNet', NULL, 'resource', NULL, NULL, 'ml_research'),
    (51, 'ml_LogisticRegression', 'ml_usesDataset', 'ml_MNIST', NULL, 'resource', NULL, NULL, 'ml_research'),
    (52, 'ml_Transformer', 'ml_usesDataset', 'ml_BERT_Dataset', NULL, 'resource', NULL, NULL, 'ml_research'),

    -- Paper associations
    (60, 'ml_Hinton2012', 'rdf_label', NULL, 'Imagenet Classification with Deep Convolutional Neural Networks', 'literal', NULL, NULL, 'ml_research'),
    (61, 'ml_Vaswani2017', 'rdf_label', NULL, 'Attention is All You Need', 'literal', NULL, NULL, 'ml_research');

-- Query 1: Basic triple query - all facts about an entity
SELECT 'All properties of Deep Neural Networks:' as query_type;
SELECT
    s.label as subject,
    p.label as predicate,
    COALESCE(o.label, t.object_literal) as object,
    t.graph_id
FROM triples t
JOIN resources s ON t.subject_id = s.id
JOIN resources p ON t.predicate_id = p.id
LEFT JOIN resources o ON t.object_id = o.id
WHERE t.subject_id = 'ml_DeepNeuralNetwork'
ORDER BY t.created_at;

-- Query 2: SPARQL-like query - find all algorithms with their types
SELECT '';
SELECT 'All algorithms and their types:' as query_type;
SELECT
    s.label as algorithm,
    o.label as algorithm_type
FROM triples t
JOIN resources s ON t.subject_id = s.id
JOIN resources o ON t.object_id = o.id
WHERE t.predicate_id = 'rdf_type'
    AND (o.id = 'ml_Algorithm' OR o.id = 'ml_SupervisedLearning' OR o.id = 'ml_NeuralNetwork')
ORDER BY algorithm_type, algorithm;

-- Query 3: Class hierarchy - subclass relationships
SELECT '';
SELECT 'Class hierarchy:' as query_type;
WITH RECURSIVE class_hierarchy AS (
    SELECT
        subject_id,
        object_id,
        1 as depth
    FROM triples
    WHERE predicate_id = 'rdf_subClassOf'

    UNION ALL

    SELECT
        ch.subject_id,
        t.object_id,
        ch.depth + 1
    FROM class_hierarchy ch
    JOIN triples t ON ch.object_id = t.subject_id
    WHERE t.predicate_id = 'rdf_subClassOf'
        AND ch.depth < 5
)
SELECT
    REPEAT('  ', ch.depth - 1) || s.label as class_name,
    ch.depth
FROM class_hierarchy ch
JOIN resources s ON ch.subject_id = s.id
ORDER BY ch.depth, s.label;

-- Query 4: Entity inference - what algorithms use specific datasets?
SELECT '';
SELECT 'Algorithms and their training datasets:' as query_type;
SELECT
    DISTINCT s.label as algorithm,
    o.label as dataset
FROM triples t
JOIN resources s ON t.subject_id = s.id
JOIN resources o ON t.object_id = o.id
WHERE t.predicate_id = 'ml_usesDataset'
ORDER BY s.label, o.label;

-- Query 5: Graph-specific queries (named graphs)
SELECT '';
SELECT 'Triples in "ml_research" graph:' as query_type;
SELECT
    s.label as subject,
    p.label as predicate,
    COALESCE(o.label, t.object_literal) as object
FROM triples t
JOIN resources s ON t.subject_id = s.id
JOIN resources p ON t.predicate_id = p.id
LEFT JOIN resources o ON t.object_id = o.id
WHERE t.graph_id = 'ml_research'
LIMIT 10
ORDER BY s.label, p.label;

-- Query 6: Full-text search across triples
SELECT '';
SELECT 'Resources related to "neural":' as query_type;
SELECT
    id,
    label,
    type,
    comment
FROM resources
WHERE LOWER(label) LIKE '%neural%'
    OR LOWER(comment) LIKE '%neural%'
ORDER BY label;

-- Query 7: Property chain queries
SELECT '';
SELECT 'Papers about algorithms that use specific datasets:' as query_type;
SELECT
    DISTINCT p.label as paper,
    a.label as algorithm,
    d.label as dataset
FROM triples t1
JOIN resources a ON t1.subject_id = a.id
JOIN resources d ON t1.object_id = d.id
WHERE t1.predicate_id = 'ml_usesDataset'
LIMIT 5;

-- Query 8: Statistical analysis of the knowledge graph
SELECT '';
SELECT 'Knowledge Graph Statistics:' as stats;
SELECT
    'Total Resources' as metric,
    COUNT(*) as value
FROM resources
UNION ALL
SELECT 'Total Triples', COUNT(*) FROM triples
UNION ALL
SELECT 'Total Named Graphs', COUNT(*) FROM named_graphs
UNION ALL
SELECT 'Total Subjects', COUNT(DISTINCT subject_id) FROM triples
UNION ALL
SELECT 'Total Predicates', COUNT(DISTINCT predicate_id) FROM triples
UNION ALL
SELECT 'Total Objects', COUNT(DISTINCT object_id) FROM triples WHERE object_id IS NOT NULL
UNION ALL
SELECT 'Resource Types', COUNT(DISTINCT type) FROM resources;

-- Query 9: Degree centrality - most connected resources
SELECT '';
SELECT 'Most connected resources (degree centrality):' as query_type;
WITH resource_degrees AS (
    SELECT
        subject_id as resource_id,
        COUNT(*) as out_degree
    FROM triples
    GROUP BY subject_id

    UNION ALL

    SELECT
        object_id,
        COUNT(*) as in_degree
    FROM triples
    WHERE object_id IS NOT NULL
    GROUP BY object_id
)
SELECT
    r.label,
    SUM(rd.out_degree) + SUM(rd.in_degree) as total_degree
FROM resource_degrees rd
JOIN resources r ON rd.resource_id = r.id
GROUP BY rd.resource_id, r.label
ORDER BY total_degree DESC
LIMIT 10;

-- Query 10: OWL inference simulation - find implicit relationships
SELECT '';
SELECT 'Inferred hierarchical relationships (implicit from subClassOf):' as query_type;
WITH class_closure AS (
    -- Base: direct subclass relationships
    SELECT
        s.label as subclass,
        o.label as superclass
    FROM triples t
    JOIN resources s ON t.subject_id = s.id
    JOIN resources o ON t.object_id = o.id
    WHERE t.predicate_id = 'rdf_subClassOf'

    UNION

    -- Transitive closure
    SELECT
        s.label,
        o.label
    FROM triples t
    JOIN resources s ON t.subject_id = s.id
    JOIN resources o ON t.object_id = o.id
    JOIN class_closure cc ON t.object_id IN (cc.superclass)
    WHERE t.predicate_id = 'rdf_subClassOf'
)
SELECT DISTINCT
    subclass,
    superclass
FROM class_closure
ORDER BY superclass, subclass;

-- Query 11: Instance query - find all instances of a class
SELECT '';
SELECT 'All instances of SupervisedLearning algorithms:' as query_type;
SELECT
    s.label as instance
FROM triples t
JOIN resources s ON t.subject_id = s.id
WHERE t.predicate_id = 'rdf_type'
    AND t.object_id = 'ml_SupervisedLearning'
ORDER BY s.label;

-- Query 12: SPARQL-like pattern matching
SELECT '';
SELECT 'Algorithms and their parameters:' as query_type;
SELECT
    DISTINCT s.label as algorithm,
    t.object_literal as parameter
FROM triples t
JOIN resources s ON t.subject_id = s.id
WHERE t.predicate_id = 'ml_hasParameter'
ORDER BY s.label, t.object_literal;
