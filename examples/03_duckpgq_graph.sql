-- GraphDuck Example 3: DuckPGQ Extension
-- Demonstrates DuckDB's Property Graph Query extension for advanced graph operations.
-- Requires: INSTALL duckpgq; LOAD duckpgq;

-- Note: DuckPGQ syntax may vary by version. This example shows the general pattern.
-- For latest DuckPGQ features, see: https://duckdb.org/docs/extensions/duckpgq

-- Install and load DuckPGQ extension
INSTALL duckpgq;
LOAD duckpgq;

-- Create a property graph schema for a movie recommendation network
-- Nodes: User, Movie, Actor, Genre
-- Edges: Watched, Rates, Directed, Starred, HasGenre

CREATE TABLE pgq_users (
    id INTEGER PRIMARY KEY,
    name VARCHAR,
    country VARCHAR
);

CREATE TABLE pgq_movies (
    id INTEGER PRIMARY KEY,
    title VARCHAR,
    year INTEGER,
    rating FLOAT
);

CREATE TABLE pgq_actors (
    id INTEGER PRIMARY KEY,
    name VARCHAR,
    birth_year INTEGER
);

CREATE TABLE pgq_genres (
    id INTEGER PRIMARY KEY,
    name VARCHAR
);

-- Edge tables
CREATE TABLE pgq_watched (
    user_id INTEGER,
    movie_id INTEGER,
    watch_date DATE,
    PRIMARY KEY (user_id, movie_id)
);

CREATE TABLE pgq_rated (
    user_id INTEGER,
    movie_id INTEGER,
    rating FLOAT,
    review VARCHAR,
    PRIMARY KEY (user_id, movie_id)
);

CREATE TABLE pgq_starred (
    actor_id INTEGER,
    movie_id INTEGER,
    character_name VARCHAR,
    PRIMARY KEY (actor_id, movie_id)
);

CREATE TABLE pgq_directed (
    director_id INTEGER,
    movie_id INTEGER,
    PRIMARY KEY (director_id, movie_id)
);

CREATE TABLE pgq_has_genre (
    movie_id INTEGER,
    genre_id INTEGER,
    PRIMARY KEY (movie_id, genre_id)
);

-- Insert sample data
INSERT INTO pgq_users VALUES
    (1, 'Alice', 'USA'),
    (2, 'Bob', 'USA'),
    (3, 'Carol', 'UK'),
    (4, 'David', 'Canada');

INSERT INTO pgq_movies VALUES
    (101, 'The Matrix', 1999, 8.7),
    (102, 'Inception', 2010, 8.8),
    (103, 'The Dark Knight', 2008, 9.0),
    (104, 'Interstellar', 2014, 8.6),
    (105, 'Fight Club', 1999, 8.8);

INSERT INTO pgq_actors VALUES
    (201, 'Keanu Reeves', 1964),
    (202, 'Leonardo DiCaprio', 1974),
    (203, 'Christian Bale', 1974),
    (204, 'Matthew McConaughey', 1969),
    (205, 'Brad Pitt', 1963);

INSERT INTO pgq_genres VALUES
    (1, 'Action'),
    (2, 'Sci-Fi'),
    (3, 'Thriller'),
    (4, 'Drama');

INSERT INTO pgq_watched VALUES
    (1, 101, '2024-01-15'),
    (1, 102, '2024-01-20'),
    (1, 103, '2024-02-01'),
    (2, 101, '2024-01-18'),
    (2, 105, '2024-02-05'),
    (3, 102, '2024-01-25'),
    (3, 104, '2024-02-10'),
    (4, 103, '2024-02-08');

INSERT INTO pgq_rated VALUES
    (1, 101, 8.5, 'Great action film'),
    (1, 102, 9.0, 'Mind-bending masterpiece'),
    (1, 103, 9.5, 'Best Batman movie'),
    (2, 101, 8.0, 'Classic'),
    (2, 105, 8.7, 'Excellent mind-bender'),
    (3, 102, 9.0, 'Incredible'),
    (4, 103, 9.2, 'Epic');

INSERT INTO pgq_starred VALUES
    (201, 101, 'Neo'),
    (202, 102, 'Dom Cobb'),
    (203, 103, 'Batman'),
    (204, 104, 'Cooper'),
    (205, 105, 'Tyler Durden');

INSERT INTO pgq_has_genre VALUES
    (101, 1), (101, 2),
    (102, 2), (102, 3),
    (103, 1), (103, 3),
    (104, 2), (104, 4),
    (105, 3), (105, 4);

-- Query 1: Simple pattern matching - find users who watched sci-fi movies
SELECT 'Pattern Matching: Users who watched movies' as query_type;
SELECT DISTINCT
    u.id,
    u.name,
    COUNT(DISTINCT m.id) as movies_watched
FROM pgq_users u
JOIN pgq_watched w ON u.id = w.user_id
JOIN pgq_movies m ON w.movie_id = m.id
GROUP BY u.id, u.name
ORDER BY movies_watched DESC;

-- Query 2: Actor-Movie-Actor paths (actors in the same movies)
SELECT '';
SELECT 'Actors who appeared together in movies:' as query_type;
SELECT DISTINCT
    a1.name as actor1,
    a2.name as actor2,
    m.title as movie
FROM pgq_actors a1
JOIN pgq_starred s1 ON a1.id = s1.actor_id
JOIN pgq_movies m ON s1.movie_id = m.id
JOIN pgq_starred s2 ON m.id = s2.movie_id
JOIN pgq_actors a2 ON s2.actor_id = a2.id
WHERE a1.id < a2.id
ORDER BY actor1, actor2, movie;

-- Query 3: User recommendation path (users with similar ratings)
SELECT '';
SELECT 'User similarity based on movie ratings:' as query_type;
SELECT
    u1.name as user1,
    u2.name as user2,
    COUNT(DISTINCT m.id) as movies_in_common,
    ROUND(AVG(ABS(r1.rating - r2.rating)), 2) as avg_rating_diff
FROM pgq_users u1
JOIN pgq_rated r1 ON u1.id = r1.user_id
JOIN pgq_movies m ON r1.movie_id = m.id
JOIN pgq_rated r2 ON m.id = r2.movie_id
JOIN pgq_users u2 ON r2.user_id = u2.id
WHERE u1.id < u2.id
GROUP BY u1.id, u1.name, u2.id, u2.name
HAVING COUNT(DISTINCT m.id) > 0
ORDER BY movies_in_common DESC, avg_rating_diff ASC;

-- Query 4: Multi-hop recommendations (users -> watched -> movies -> has_genre -> genre)
SELECT '';
SELECT 'Most popular genres among watched movies:' as query_type;
SELECT
    g.name as genre,
    COUNT(DISTINCT m.id) as movies_with_genre,
    ROUND(AVG(m.rating), 2) as avg_movie_rating,
    COUNT(DISTINCT w.user_id) as users_who_watched
FROM pgq_genres g
JOIN pgq_has_genre hg ON g.id = hg.genre_id
JOIN pgq_movies m ON hg.movie_id = m.id
LEFT JOIN pgq_watched w ON m.id = w.movie_id
GROUP BY g.id, g.name
ORDER BY users_who_watched DESC;

-- Query 5: Shortest path / Common interest finding
SELECT '';
SELECT 'Movies by genre for recommendation:' as query_type;
SELECT
    u.name as user,
    g.name as genre,
    COUNT(m.id) as movies_in_genre,
    ROUND(AVG(m.rating), 2) as avg_rating
FROM pgq_users u
CROSS JOIN pgq_genres g
LEFT JOIN pgq_has_genre hg ON g.id = hg.genre_id
LEFT JOIN pgq_movies m ON hg.movie_id = m.id
GROUP BY u.id, u.name, g.id, g.name
HAVING COUNT(m.id) > 0
ORDER BY u.name, avg_rating DESC;

-- Query 6: Connected components - movies that share actors
SELECT '';
SELECT 'Movies connected through shared actors:' as query_type;
SELECT
    m1.title as movie1,
    m2.title as movie2,
    GROUP_CONCAT(DISTINCT a.name, ', ') as shared_actors
FROM pgq_movies m1
JOIN pgq_starred s1 ON m1.id = s1.movie_id
JOIN pgq_actors a ON s1.actor_id = a.id
JOIN pgq_starred s2 ON a.id = s2.actor_id
JOIN pgq_movies m2 ON s2.movie_id = m2.id
WHERE m1.id < m2.id
GROUP BY m1.id, m1.title, m2.id, m2.title
ORDER BY m1.title, m2.title;

-- Query 7: Node properties and statistics
SELECT '';
SELECT 'Graph Statistics:' as info;
SELECT
    'Total Users' as entity_type,
    COUNT(*) as count
FROM pgq_users
UNION ALL
SELECT 'Total Movies', COUNT(*) FROM pgq_movies
UNION ALL
SELECT 'Total Actors', COUNT(*) FROM pgq_actors
UNION ALL
SELECT 'Total Genres', COUNT(*) FROM pgq_genres
UNION ALL
SELECT 'Total Watched', COUNT(*) FROM pgq_watched
UNION ALL
SELECT 'Total Ratings', COUNT(*) FROM pgq_rated;

-- Query 8: Centrality-like queries (most connected nodes)
SELECT '';
SELECT 'Movie centrality (appearances):' as query_type;
SELECT
    m.title,
    COUNT(s.actor_id) as actor_count,
    COUNT(DISTINCT hg.genre_id) as genre_count,
    m.rating
FROM pgq_movies m
LEFT JOIN pgq_starred s ON m.id = s.movie_id
LEFT JOIN pgq_has_genre hg ON m.id = hg.movie_id
GROUP BY m.id, m.title, m.rating
ORDER BY actor_count DESC;

-- Query 9: Path counting with depth limit
SELECT '';
SELECT 'Movies with highest average viewer ratings:' as query_type;
SELECT
    m.title,
    m.rating as imdb_rating,
    ROUND(AVG(r.rating), 2) as avg_user_rating,
    COUNT(DISTINCT r.user_id) as num_users_rated,
    COUNT(DISTINCT w.user_id) as num_users_watched
FROM pgq_movies m
LEFT JOIN pgq_rated r ON m.id = r.movie_id
LEFT JOIN pgq_watched w ON m.id = w.movie_id
GROUP BY m.id, m.title, m.rating
HAVING COUNT(DISTINCT w.user_id) > 0
ORDER BY avg_user_rating DESC NULLS LAST;

-- Query 10: Graph density for subgraphs
SELECT '';
SELECT 'User engagement metrics:' as query_type;
SELECT
    u.name,
    COUNT(DISTINCT w.movie_id) as movies_watched,
    COUNT(DISTINCT r.movie_id) as movies_rated,
    ROUND(AVG(r.rating), 2) as avg_rating_given,
    DATEDIFF('day', MIN(w.watch_date), MAX(w.watch_date)) as days_active
FROM pgq_users u
LEFT JOIN pgq_watched w ON u.id = w.user_id
LEFT JOIN pgq_rated r ON u.id = r.user_id
GROUP BY u.id, u.name
ORDER BY movies_watched DESC;
