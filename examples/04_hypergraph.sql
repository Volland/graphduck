-- GraphDuck Example 4: Hypergraph Modeling
-- Demonstrates n-ary relationships where edges connect multiple nodes simultaneously.
-- Use case: Research collaborations, group participation, team projects.

-- Entities: researchers, papers, institutions
CREATE TABLE researchers (
    id INTEGER PRIMARY KEY,
    name VARCHAR,
    institution VARCHAR,
    field VARCHAR
);

CREATE TABLE papers (
    id INTEGER PRIMARY KEY,
    title VARCHAR,
    year INTEGER,
    topic VARCHAR
);

CREATE TABLE institutions (
    id INTEGER PRIMARY KEY,
    name VARCHAR,
    country VARCHAR,
    field VARCHAR
);

-- Hyperedges: a paper can be authored by multiple researchers
-- A hyperedge is a single edge connecting multiple nodes
CREATE TABLE paper_authorship (
    hyperedge_id INTEGER,
    paper_id INTEGER,
    researcher_id INTEGER,
    author_order INTEGER,
    PRIMARY KEY (hyperedge_id, paper_id, researcher_id)
);

-- Second type of hyperedge: research groups (multiple researchers, one institution)
CREATE TABLE research_groups (
    hyperedge_id INTEGER,
    institution_id INTEGER,
    researcher_id INTEGER,
    role VARCHAR,
    start_year INTEGER,
    PRIMARY KEY (hyperedge_id, institution_id, researcher_id)
);

-- Insert sample researchers
INSERT INTO researchers VALUES
    (1, 'Alice Chen', 'MIT', 'Machine Learning'),
    (2, 'Bob Smith', 'Stanford', 'Computer Vision'),
    (3, 'Carol Johnson', 'MIT', 'Machine Learning'),
    (4, 'David Lee', 'UC Berkeley', 'NLP'),
    (5, 'Eve Williams', 'Stanford', 'Robotics'),
    (6, 'Frank Brown', 'MIT', 'Distributed Systems');

-- Insert sample papers
INSERT INTO papers VALUES
    (101, 'Deep Learning Fundamentals', 2022, 'Deep Learning'),
    (102, 'Transformers in NLP', 2023, 'NLP'),
    (103, 'Vision Transformers', 2023, 'Computer Vision'),
    (104, 'Federated Learning Systems', 2023, 'Distributed Systems'),
    (105, 'Robotic Control via RL', 2024, 'Robotics');

-- Insert sample institutions
INSERT INTO institutions VALUES
    (1, 'MIT', 'USA', 'Technology'),
    (2, 'Stanford', 'USA', 'Technology'),
    (3, 'UC Berkeley', 'USA', 'Technology');

-- Insert paper authorship hyperedges (edges connecting multiple researchers to papers)
INSERT INTO paper_authorship VALUES
    -- Paper 101: authored by Alice and Carol
    (1, 101, 1, 1),  -- Alice is first author
    (1, 101, 3, 2),  -- Carol is second author

    -- Paper 102: authored by David
    (2, 102, 4, 1),

    -- Paper 103: authored by Bob and Eve
    (3, 103, 2, 1),  -- Bob is first author
    (3, 103, 5, 2),  -- Eve is second author

    -- Paper 104: authored by Frank, Alice, and Bob
    (4, 104, 6, 1),  -- Frank is first author
    (4, 104, 1, 2),  -- Alice is second author
    (4, 104, 2, 3),  -- Bob is third author

    -- Paper 105: authored by Eve and David
    (5, 105, 5, 1),  -- Eve is first author
    (5, 105, 4, 2);  -- David is second author

-- Insert research groups (hyperedges connecting researchers to institutions)
INSERT INTO research_groups VALUES
    -- MIT Group 1: Alice, Carol, Frank
    (1, 1, 1, 'PI', 2020),
    (1, 1, 3, 'PostDoc', 2021),
    (1, 1, 6, 'Research Scientist', 2019),

    -- Stanford Group 1: Bob, Eve
    (2, 2, 2, 'Professor', 2015),
    (2, 2, 5, 'PhD Student', 2021),

    -- UC Berkeley Group: David
    (3, 3, 4, 'Assistant Professor', 2020);

-- Query 1: Show hypergraph structure - papers and their author teams
SELECT 'Paper Authorship (Hyperedges):' as query_type;
SELECT
    p.title,
    p.year,
    p.topic,
    STRING_AGG(r.name, ', ' ORDER BY pa.author_order) as authors,
    COUNT(*) as num_authors
FROM papers p
JOIN paper_authorship pa ON p.id = pa.paper_id
JOIN researchers r ON pa.researcher_id = r.id
GROUP BY p.id, p.title, p.year, p.topic
ORDER BY p.year DESC, p.title;

-- Query 2: Co-authorship analysis - find researchers who published together
SELECT '';
SELECT 'Co-authorship relationships:' as query_type;
SELECT
    r1.name as researcher1,
    r2.name as researcher2,
    COUNT(DISTINCT p.id) as papers_together,
    STRING_AGG(DISTINCT p.title, '; ') as papers
FROM paper_authorship pa1
JOIN paper_authorship pa2 ON pa1.paper_id = pa2.paper_id
    AND pa1.researcher_id < pa2.researcher_id
JOIN researchers r1 ON pa1.researcher_id = r1.id
JOIN researchers r2 ON pa2.researcher_id = r2.id
JOIN papers p ON pa1.paper_id = p.id
GROUP BY r1.id, r1.name, r2.id, r2.name
ORDER BY papers_together DESC, researcher1, researcher2;

-- Query 3: Researcher participation in different hyperedges
SELECT '';
SELECT 'Researcher publication activity:' as query_type;
SELECT
    r.name,
    r.field,
    COUNT(DISTINCT pa.paper_id) as papers_published,
    COUNT(DISTINCT pa.hyperedge_id) as collaboration_groups,
    ROUND(AVG(pa.author_order), 2) as avg_author_position
FROM researchers r
LEFT JOIN paper_authorship pa ON r.id = pa.researcher_id
GROUP BY r.id, r.name, r.field
ORDER BY papers_published DESC;

-- Query 4: Hyperedge membership - who works with whom at institutions
SELECT '';
SELECT 'Institution research groups (Hyperedges):' as query_type;
SELECT
    i.name as institution,
    STRING_AGG(r.name, ', ' ORDER BY rg.role) as team_members,
    STRING_AGG(rg.role, ', ' ORDER BY rg.role) as roles,
    MIN(rg.start_year) as group_started,
    COUNT(*) as team_size
FROM institutions i
JOIN research_groups rg ON i.id = rg.institution_id
JOIN researchers r ON rg.researcher_id = r.id
GROUP BY i.id, i.name
ORDER BY i.name;

-- Query 5: Cross-institutional collaborations through papers
SELECT '';
SELECT 'Cross-institutional collaborations:' as query_type;
SELECT
    i1.name as institution1,
    i2.name as institution2,
    p.title as paper,
    STRING_AGG(DISTINCT r.name, ', ') as collaborators
FROM paper_authorship pa1
JOIN researchers r1 ON pa1.researcher_id = r1.id
JOIN institutions i1 ON r1.institution = i1.name
JOIN paper_authorship pa2 ON pa1.paper_id = pa2.paper_id
    AND pa1.researcher_id < pa2.researcher_id
JOIN researchers r2 ON pa2.researcher_id = r2.id
JOIN institutions i2 ON r2.institution = i2.name
JOIN papers p ON pa1.paper_id = p.id
WHERE i1.id < i2.id
GROUP BY i1.id, i1.name, i2.id, i2.name, p.id, p.title
ORDER BY i1.name, i2.name, p.title;

-- Query 6: N-ary relationship querying - papers with 3+ authors
SELECT '';
SELECT 'Large collaboration groups (3+ authors):' as query_type;
SELECT
    p.title,
    p.year,
    COUNT(pa.researcher_id) as num_authors,
    STRING_AGG(r.name, ', ' ORDER BY pa.author_order) as author_names,
    STRING_AGG(DISTINCT r.field, ', ') as research_fields
FROM papers p
JOIN paper_authorship pa ON p.id = pa.paper_id
JOIN researchers r ON pa.researcher_id = r.id
GROUP BY p.id, p.title, p.year
HAVING COUNT(pa.researcher_id) >= 3
ORDER BY num_authors DESC, p.year DESC;

-- Query 7: Hyperedge cardinality distribution
SELECT '';
SELECT 'Collaboration patterns (by number of co-authors):' as query_type;
SELECT
    COUNT(pa.researcher_id) as num_authors,
    COUNT(DISTINCT pa.paper_id) as papers_with_this_team_size,
    ROUND(100.0 * COUNT(DISTINCT pa.paper_id) / (SELECT COUNT(*) FROM papers), 2) as pct_of_all_papers
FROM paper_authorship pa
GROUP BY pa.paper_id
HAVING TRUE
GROUP BY COUNT(pa.researcher_id)
ORDER BY num_authors;

-- Query 8: Temporal hyperedge analysis
SELECT '';
SELECT 'Research group evolution over time:' as query_type;
SELECT
    i.name as institution,
    rg.start_year,
    COUNT(DISTINCT rg.researcher_id) as num_members_that_year,
    STRING_AGG(DISTINCT r.field, ', ') as research_fields
FROM research_groups rg
JOIN institutions i ON rg.institution_id = i.id
JOIN researchers r ON rg.researcher_id = r.id
GROUP BY i.id, i.name, rg.start_year
ORDER BY i.name, rg.start_year;

-- Query 9: Multi-hop hyperedge traversal
SELECT '';
SELECT 'Researchers connected through shared papers and institutions:' as query_type;
WITH shared_papers AS (
    SELECT
        r1.id as r1_id,
        r1.name as r1_name,
        r2.id as r2_id,
        r2.name as r2_name,
        p.title,
        'co-authored' as connection_type
    FROM paper_authorship pa1
    JOIN researchers r1 ON pa1.researcher_id = r1.id
    JOIN paper_authorship pa2 ON pa1.paper_id = pa2.paper_id
    JOIN researchers r2 ON pa2.researcher_id = r2.id
    JOIN papers p ON pa1.paper_id = p.id
    WHERE r1.id < r2.id
)
SELECT DISTINCT
    r1_name,
    r2_name,
    COUNT(DISTINCT title) as shared_papers,
    STRING_AGG(DISTINCT title, '; ') as paper_titles
FROM shared_papers
GROUP BY r1_id, r1_name, r2_id, r2_name
ORDER BY shared_papers DESC;

-- Query 10: Hypergraph statistics
SELECT '';
SELECT 'Hypergraph Summary Statistics:' as stats;
SELECT
    'Total Researchers' as metric,
    COUNT(*) as value
FROM researchers
UNION ALL
SELECT 'Total Papers', COUNT(*) FROM papers
UNION ALL
SELECT 'Total Institutions', COUNT(*) FROM institutions
UNION ALL
SELECT 'Total Author Hyperedges', COUNT(DISTINCT hyperedge_id) FROM paper_authorship
UNION ALL
SELECT 'Total Research Group Hyperedges', COUNT(DISTINCT hyperedge_id) FROM research_groups
UNION ALL
SELECT 'Avg Authors per Paper', ROUND(
    (SELECT COUNT(*) FROM paper_authorship) / (SELECT COUNT(*) FROM papers), 2
)
UNION ALL
SELECT 'Avg Team Size per Institution', ROUND(
    (SELECT COUNT(*) FROM research_groups) /
    (SELECT COUNT(DISTINCT institution_id) FROM research_groups), 2
);
