-- GraphDuck Example 9: Promise Graph
-- Models agent commitments, assessments, decisions, and outcomes.
-- Tracks the lifecycle of promises in multi-agent coordination.

-- Core entities in the promise graph
CREATE TABLE Agent (
    id INTEGER PRIMARY KEY,
    name VARCHAR,
    role VARCHAR,
    capability VARCHAR,
    status VARCHAR DEFAULT 'active'
);

CREATE TABLE Promise (
    id INTEGER PRIMARY KEY,
    agent_id INTEGER,
    description VARCHAR,
    deadline TIMESTAMP,
    priority INTEGER DEFAULT 1,  -- 1-5 scale
    status VARCHAR DEFAULT 'pending',  -- pending, in_progress, completed, failed, cancelled
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (agent_id) REFERENCES Agent(id)
);

CREATE TABLE Assessment (
    id INTEGER PRIMARY KEY,
    promise_id INTEGER,
    assessed_by INTEGER,  -- Agent who made assessment
    assessment_type VARCHAR,  -- 'feasibility', 'progress', 'risk', 'completion'
    confidence FLOAT DEFAULT 0.5,  -- 0-1 confidence level
    notes VARCHAR,
    assessed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (promise_id) REFERENCES Promise(id),
    FOREIGN KEY (assessed_by) REFERENCES Agent(id)
);

CREATE TABLE DataSignal (
    id INTEGER PRIMARY KEY,
    promise_id INTEGER,
    signal_type VARCHAR,  -- 'milestone_reached', 'blocker', 'resource_available', 'dependency_met'
    signal_value FLOAT,
    signal_timestamp TIMESTAMP,
    source VARCHAR,
    FOREIGN KEY (promise_id) REFERENCES Promise(id)
);

CREATE TABLE DecisionPoint (
    id INTEGER PRIMARY KEY,
    promise_id INTEGER,
    decision_type VARCHAR,  -- 'scope_change', 'timeline_adjustment', 'resource_allocation'
    decision_content VARCHAR,
    decided_by INTEGER,
    decision_timestamp TIMESTAMP,
    FOREIGN KEY (promise_id) REFERENCES Promise(id),
    FOREIGN KEY (decided_by) REFERENCES Agent(id)
);

CREATE TABLE Action (
    id INTEGER PRIMARY KEY,
    promise_id INTEGER,
    agent_id INTEGER,
    action_type VARCHAR,  -- 'start', 'milestone', 'escalate', 'complete'
    description VARCHAR,
    scheduled_at TIMESTAMP,
    completed_at TIMESTAMP,
    FOREIGN KEY (promise_id) REFERENCES Promise(id),
    FOREIGN KEY (agent_id) REFERENCES Agent(id)
);

CREATE TABLE Outcome (
    id INTEGER PRIMARY KEY,
    promise_id INTEGER,
    outcome_type VARCHAR,  -- 'success', 'partial', 'failure', 'renegotiated'
    result_description VARCHAR,
    completed_at TIMESTAMP,
    delivery_status VARCHAR,
    FOREIGN KEY (promise_id) REFERENCES Promise(id)
);

CREATE TABLE Session (
    id INTEGER PRIMARY KEY,
    agent_id INTEGER,
    session_type VARCHAR,  -- 'coordination', 'review', 'retrospective'
    started_at TIMESTAMP,
    ended_at TIMESTAMP,
    topic VARCHAR,
    FOREIGN KEY (agent_id) REFERENCES Agent(id)
);

-- Edge relationships
CREATE TABLE PromiseToPromise (
    source_promise_id INTEGER,
    target_promise_id INTEGER,
    relationship_type VARCHAR,  -- 'depends_on', 'blocks', 'related_to'
    strength FLOAT DEFAULT 1.0,
    PRIMARY KEY (source_promise_id, target_promise_id),
    FOREIGN KEY (source_promise_id) REFERENCES Promise(id),
    FOREIGN KEY (target_promise_id) REFERENCES Promise(id)
);

CREATE TABLE AgentToAgent (
    agent_id_1 INTEGER,
    agent_id_2 INTEGER,
    interaction_type VARCHAR,  -- 'collaborates_with', 'depends_on', 'manages'
    frequency INTEGER DEFAULT 1,
    PRIMARY KEY (agent_id_1, agent_id_2),
    FOREIGN KEY (agent_id_1) REFERENCES Agent(id),
    FOREIGN KEY (agent_id_2) REFERENCES Agent(id)
);

CREATE TABLE AssessmentToDataSignal (
    assessment_id INTEGER,
    signal_id INTEGER,
    relationship_type VARCHAR,  -- 'based_on', 'contradicts', 'supports'
    PRIMARY KEY (assessment_id, signal_id),
    FOREIGN KEY (assessment_id) REFERENCES Assessment(id),
    FOREIGN KEY (signal_id) REFERENCES DataSignal(id)
);

-- Sample data for two-agent coordination scenario
INSERT INTO Agent VALUES
    (1, 'Alice', 'Product Manager', 'Requirements, Strategy', 'active'),
    (2, 'Bob', 'Engineer', 'Development, Testing', 'active'),
    (3, 'Carol', 'Stakeholder', 'Oversight, Approval', 'active');

-- Insert promises (coordination scenario)
INSERT INTO Promise VALUES
    (1, 1, 'Define project requirements', CURRENT_TIMESTAMP + INTERVAL 5 DAY, 5, 'completed', CURRENT_TIMESTAMP),
    (2, 2, 'Implement core feature', CURRENT_TIMESTAMP + INTERVAL 20 DAY, 4, 'in_progress', CURRENT_TIMESTAMP),
    (3, 2, 'Write unit tests', CURRENT_TIMESTAMP + INTERVAL 22 DAY, 3, 'pending', CURRENT_TIMESTAMP),
    (4, 1, 'Secure stakeholder approval', CURRENT_TIMESTAMP + INTERVAL 10 DAY, 5, 'in_progress', CURRENT_TIMESTAMP),
    (5, 3, 'Review implementation', CURRENT_TIMESTAMP + INTERVAL 25 DAY, 4, 'pending', CURRENT_TIMESTAMP);

-- Promise dependencies
INSERT INTO PromiseToPromise VALUES
    (1, 2, 'depends_on', 1.0),  -- Core feature depends on requirements
    (3, 2, 'depends_on', 0.8),  -- Tests depend on implementation
    (4, 1, 'depends_on', 1.0),  -- Approval depends on requirements
    (5, 2, 'depends_on', 0.9);  -- Review depends on implementation

-- Agent interactions
INSERT INTO AgentToAgent VALUES
    (1, 2, 'collaborates_with', 3),
    (2, 3, 'depends_on', 2),
    (1, 3, 'collaborates_with', 2);

-- Assessments
INSERT INTO Assessment VALUES
    (1, 1, 3, 'completion', 1.0, 'Requirements fully documented', CURRENT_TIMESTAMP),
    (2, 2, 1, 'progress', 0.7, '70% of core feature implemented', CURRENT_TIMESTAMP - INTERVAL 1 DAY),
    (3, 2, 2, 'risk', 0.6, 'Potential performance issues identified', CURRENT_TIMESTAMP),
    (4, 4, 1, 'feasibility', 0.85, 'Likely to get approval by deadline', CURRENT_TIMESTAMP);

-- Data signals
INSERT INTO DataSignal VALUES
    (1, 1, 'milestone_reached', 1.0, CURRENT_TIMESTAMP - INTERVAL 3 DAY, 'requirement_doc_completed'),
    (2, 2, 'milestone_reached', 0.7, CURRENT_TIMESTAMP - INTERVAL 1 DAY, 'code_review_checkpoint'),
    (3, 2, 'blocker', 0.3, CURRENT_TIMESTAMP, 'api_performance_issue'),
    (4, 4, 'resource_available', 1.0, CURRENT_TIMESTAMP, 'stakeholder_meeting_scheduled');

-- Decision points
INSERT INTO DecisionPoint VALUES
    (1, 2, 'scope_change', 'Deferred non-critical features to v2', 2, CURRENT_TIMESTAMP, 2),
    (2, 2, 'resource_allocation', 'Added developer for performance optimization', 1, CURRENT_TIMESTAMP, 1);

-- Actions taken
INSERT INTO Action VALUES
    (1, 1, 1, 'start', 'Began requirements gathering', CURRENT_TIMESTAMP - INTERVAL 5 DAY, CURRENT_TIMESTAMP - INTERVAL 5 DAY),
    (2, 1, 1, 'milestone', 'Requirements document completed', CURRENT_TIMESTAMP - INTERVAL 3 DAY, CURRENT_TIMESTAMP - INTERVAL 3 DAY),
    (3, 2, 2, 'start', 'Started core feature development', CURRENT_TIMESTAMP - INTERVAL 2 DAY, CURRENT_TIMESTAMP - INTERVAL 2 DAY),
    (4, 2, 2, 'milestone', 'Feature 50% complete', CURRENT_TIMESTAMP - INTERVAL 1 DAY, CURRENT_TIMESTAMP - INTERVAL 1 DAY),
    (5, 2, 2, 'escalate', 'Performance issues escalated to architect', CURRENT_TIMESTAMP, NULL);

-- Completed outcome
INSERT INTO Outcome VALUES
    (1, 1, 'success', 'Requirements fully specified and approved', CURRENT_TIMESTAMP - INTERVAL 3 DAY, 'delivered');

-- Query 1: Promise lifecycle overview
SELECT 'Promise Lifecycle Overview:' as query_type;
SELECT
    p.id,
    p.description,
    a.name as assigned_to,
    p.status,
    p.priority,
    DATE_DIFF('day', CURRENT_TIMESTAMP, p.deadline) as days_until_deadline
FROM Promise p
JOIN Agent a ON p.agent_id = a.id
ORDER BY p.priority DESC, p.deadline ASC;

-- Query 2: Promise dependencies and critical path
SELECT '';
SELECT 'Promise Dependencies (What depends on what):' as query_type;
SELECT
    p1.description as blocking_promise,
    p2.description as dependent_promise,
    ptp.relationship_type,
    ptp.strength
FROM PromiseToPromise ptp
JOIN Promise p1 ON ptp.source_promise_id = p1.id
JOIN Promise p2 ON ptp.target_promise_id = p2.id
ORDER BY p1.description, p2.description;

-- Query 3: Agent assessment agreement/disagreement
SELECT '';
SELECT 'Multi-agent assessments of promise feasibility:' as query_type;
SELECT
    p.description as promise,
    GROUP_CONCAT(
        CONCAT(a.name, ': ', ROUND(ass.confidence, 2)),
        '; '
    ) as assessor_confidence,
    ROUND(AVG(ass.confidence), 2) as avg_confidence,
    COUNT(DISTINCT ass.assessed_by) as num_assessors
FROM Promise p
JOIN Assessment ass ON p.id = ass.promise_id
JOIN Agent a ON ass.assessed_by = a.id
WHERE ass.assessment_type = 'feasibility'
GROUP BY p.id, p.description
ORDER BY avg_confidence DESC;

-- Query 4: Promise health dashboard (signals and assessments)
SELECT '';
SELECT 'Promise Health Status:' as query_type;
SELECT
    p.description,
    p.status as promise_status,
    a.name as assigned_agent,
    COALESCE(
        (SELECT SUM(CASE WHEN signal_type = 'milestone_reached' THEN 1 ELSE 0 END)
         FROM DataSignal WHERE promise_id = p.id),
        0
    ) as milestones_reached,
    COALESCE(
        (SELECT COUNT(*) FROM DataSignal WHERE promise_id = p.id AND signal_type = 'blocker'),
        0
    ) as active_blockers,
    ROUND(
        (SELECT AVG(confidence) FROM Assessment WHERE promise_id = p.id),
        2
    ) as avg_assessment_confidence
FROM Promise p
JOIN Agent a ON p.agent_id = a.id
ORDER BY active_blockers DESC, p.status;

-- Query 5: Data signals timeline
SELECT '';
SELECT 'Data Signals Timeline:' as query_type;
SELECT
    p.description,
    ds.signal_type,
    ds.signal_value,
    ds.signal_timestamp,
    ds.source
FROM DataSignal ds
JOIN Promise p ON ds.promise_id = p.id
ORDER BY ds.signal_timestamp DESC;

-- Query 6: Decision trace (decisions affecting promises)
SELECT '';
SELECT 'Decisions Made on Promises:' as query_type;
SELECT
    p.description as affected_promise,
    dp.decision_type,
    dp.decision_content,
    a.name as decided_by,
    dp.decision_timestamp
FROM DecisionPoint dp
JOIN Promise p ON dp.promise_id = p.id
JOIN Agent a ON dp.decided_by = a.id
ORDER BY dp.decision_timestamp DESC;

-- Query 7: Agent actions and contributions
SELECT '';
SELECT 'Agent Actions on Promises:' as query_type;
SELECT
    a.name as agent,
    COUNT(DISTINCT act.id) as num_actions,
    COUNT(DISTINCT CASE WHEN act.action_type = 'milestone' THEN act.id END) as milestones,
    COUNT(DISTINCT CASE WHEN act.action_type = 'escalate' THEN act.id END) as escalations,
    COUNT(DISTINCT CASE WHEN act.completed_at IS NOT NULL THEN act.id END) as completed_actions
FROM Action act
JOIN Agent a ON act.agent_id = a.id
GROUP BY a.id, a.name
ORDER BY num_actions DESC;

-- Query 8: Completed promises (outcomes)
SELECT '';
SELECT 'Completed Promises and Outcomes:' as query_type;
SELECT
    p.description as promise,
    a.name as promised_by,
    o.outcome_type,
    o.result_description,
    DATE_DIFF('day', p.created_at, o.completed_at) as days_to_complete
FROM Outcome o
JOIN Promise p ON o.promise_id = p.id
JOIN Agent a ON p.agent_id = a.id
ORDER BY o.completed_at DESC;

-- Query 9: Promise coordination network (multi-hop dependencies)
SELECT '';
SELECT 'Transitive promise dependencies (2-hop):' as query_type;
WITH dep_chain AS (
    SELECT
        p1.description as initial_promise,
        p2.description as intermediate_promise,
        p3.description as final_promise,
        CONCAT(ptp1.relationship_type, ' -> ', ptp2.relationship_type) as chain_type
    FROM PromiseToPromise ptp1
    JOIN Promise p1 ON ptp1.source_promise_id = p1.id
    JOIN Promise p2 ON ptp1.target_promise_id = p2.id
    JOIN PromiseToPromise ptp2 ON p2.id = ptp2.source_promise_id
    JOIN Promise p3 ON ptp2.target_promise_id = p3.id
)
SELECT * FROM dep_chain
ORDER BY initial_promise, final_promise;

-- Query 10: Coordination effectiveness metrics
SELECT '';
SELECT 'Coordination Metrics:' as stats;
SELECT
    'Total Agents' as metric,
    COUNT(*) as value
FROM Agent
UNION ALL
SELECT 'Total Promises', COUNT(*) FROM Promise
UNION ALL
SELECT 'Promises Completed', COUNT(*) FROM Outcome WHERE outcome_type = 'success'
UNION ALL
SELECT 'Active Promises', COUNT(*) FROM Promise WHERE status IN ('pending', 'in_progress')
UNION ALL
SELECT 'Avg Promise Confidence', ROUND(
    (SELECT AVG(confidence) FROM Assessment WHERE assessment_type = 'feasibility'), 2
)
UNION ALL
SELECT 'Total Active Blockers', COUNT(*) FROM DataSignal WHERE signal_type = 'blocker'
UNION ALL
SELECT 'Agent Collaboration Connections', COUNT(*) FROM AgentToAgent;
