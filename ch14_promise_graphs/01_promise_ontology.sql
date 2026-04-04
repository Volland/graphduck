-- GraphDuck Chapter 14: Promise Graphs for Agent AI
-- Complete Promise Graph Ontology: 11 node tables + 20 edge tables

-- ============================================================================
-- NODE TABLE 1: Agent
-- Who: autonomous agents, humans, external services
-- ============================================================================
CREATE TABLE agent (
  id INTEGER PRIMARY KEY,
  name VARCHAR UNIQUE NOT NULL,
  type VARCHAR,  -- 'autonomous_agent', 'human', 'external_service'
  capabilities JSON,
  trust_score DOUBLE DEFAULT 0.5,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- NODE TABLE 2: Promise
-- What agents commit to do
-- ============================================================================
CREATE TABLE promise (
  id INTEGER PRIMARY KEY,
  description TEXT NOT NULL,
  promiser_id INTEGER NOT NULL REFERENCES agent(id),
  promisee_id INTEGER NOT NULL REFERENCES agent(id),
  status VARCHAR DEFAULT 'offered',  -- offered, accepted, active, fulfilled, broken, abandoned
  offered_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  acceptance_deadline TIMESTAMP,
  accepted_at TIMESTAMP,
  fulfillment_deadline TIMESTAMP,
  completed_at TIMESTAMP,
  metadata JSON
);

-- ============================================================================
-- NODE TABLE 3: Assessment
-- Evaluation of whether a promise was kept
-- ============================================================================
CREATE TABLE assessment (
  id INTEGER PRIMARY KEY,
  promise_id INTEGER NOT NULL REFERENCES promise(id),
  assessor_id INTEGER NOT NULL REFERENCES agent(id),
  score DOUBLE,  -- 0.0 (broken) to 1.0 (perfectly kept)
  rationale TEXT,
  outcome VARCHAR,  -- 'kept', 'broken', 'partial', 'abandoned'
  assessed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- NODE TABLE 4: DataSignal
-- Raw observations from sensors, events, API calls
-- ============================================================================
CREATE TABLE data_signal (
  id INTEGER PRIMARY KEY,
  signal_type VARCHAR,  -- 'sensor_reading', 'user_input', 'api_response', 'log_entry'
  payload JSON NOT NULL,
  observed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  source_agent_id INTEGER REFERENCES agent(id),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- NODE TABLE 5: Context
-- The situation in which decisions are made
-- ============================================================================
CREATE TABLE context (
  id INTEGER PRIMARY KEY,
  description TEXT,
  constraints JSON,  -- {"max_latency_ms": 1000, "max_retries": 3}
  priority INTEGER DEFAULT 0,
  valid_until TIMESTAMP,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- NODE TABLE 6: DecisionPoint
-- A choice point where an agent must decide
-- ============================================================================
CREATE TABLE decision_point (
  id INTEGER PRIMARY KEY,
  description TEXT NOT NULL,
  decision_maker_id INTEGER NOT NULL REFERENCES agent(id),
  options JSON,
  chosen_option VARCHAR,
  rationale TEXT,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  decided_at TIMESTAMP
);

-- ============================================================================
-- NODE TABLE 7: Action
-- An executed operation
-- ============================================================================
CREATE TABLE action (
  id INTEGER PRIMARY KEY,
  agent_id INTEGER NOT NULL REFERENCES agent(id),
  action_type VARCHAR,  -- 'query_database', 'call_api', 'send_message', 'compute'
  description TEXT,
  parameters JSON,
  started_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  completed_at TIMESTAMP,
  status VARCHAR DEFAULT 'pending',
  duration_ms INTEGER,
  error_message TEXT
);

-- ============================================================================
-- NODE TABLE 8: Outcome
-- The result of an action
-- ============================================================================
CREATE TABLE outcome (
  id INTEGER PRIMARY KEY,
  description TEXT,
  success BOOLEAN DEFAULT true,
  metrics JSON,  -- {"latency": 250, "tokens_used": 500, "cost": 0.01}
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- NODE TABLE 9: Session
-- A time-bounded operational context
-- ============================================================================
CREATE TABLE session (
  id INTEGER PRIMARY KEY,
  description TEXT,
  purpose VARCHAR,  -- 'user_conversation', 'batch_process', 'system_maintenance'
  started_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  ended_at TIMESTAMP,
  outcome VARCHAR
);

-- ============================================================================
-- NODE TABLE 10: Concept
-- Abstract concepts, entities, or topics in the domain
-- ============================================================================
CREATE TABLE concept (
  id INTEGER PRIMARY KEY,
  label VARCHAR UNIQUE NOT NULL,
  domain VARCHAR,
  description TEXT,
  embedding FLOAT[384],
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- NODE TABLE 11: ReputationSnapshot
-- Time-series snapshots of agent reputation
-- ============================================================================
CREATE TABLE reputation_snapshot (
  id INTEGER PRIMARY KEY,
  agent_id INTEGER NOT NULL REFERENCES agent(id),
  score DOUBLE,
  basis_assessment_count INTEGER,
  avg_assessment_score DOUBLE,
  computed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- EDGE TABLE 1: MAKES_PROMISE
-- Agent creates a promise
-- ============================================================================
CREATE TABLE edge_makes_promise (
  promise_id INTEGER PRIMARY KEY REFERENCES promise(id),
  agent_id INTEGER NOT NULL REFERENCES agent(id),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- EDGE TABLE 2: ACCEPTS_PROMISE
-- Agent accepts a promise
-- ============================================================================
CREATE TABLE edge_accepts_promise (
  promise_id INTEGER NOT NULL REFERENCES promise(id),
  agent_id INTEGER NOT NULL REFERENCES agent(id),
  accepted_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (promise_id, agent_id)
);

-- ============================================================================
-- EDGE TABLE 3: ASSESSES
-- Agent assesses a promise's outcome
-- ============================================================================
CREATE TABLE edge_assesses (
  agent_id INTEGER NOT NULL REFERENCES agent(id),
  assessment_id INTEGER NOT NULL REFERENCES assessment(id),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (agent_id, assessment_id)
);

-- ============================================================================
-- EDGE TABLE 4: OBSERVES_SIGNAL
-- Agent observes a data signal
-- ============================================================================
CREATE TABLE edge_observes_signal (
  agent_id INTEGER NOT NULL REFERENCES agent(id),
  signal_id INTEGER NOT NULL REFERENCES data_signal(id),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (agent_id, signal_id)
);

-- ============================================================================
-- EDGE TABLE 5: HAS_DECISION_POINT
-- Context leads to a decision
-- ============================================================================
CREATE TABLE edge_has_decision_point (
  context_id INTEGER NOT NULL REFERENCES context(id),
  decision_point_id INTEGER NOT NULL REFERENCES decision_point(id),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (context_id, decision_point_id)
);

-- ============================================================================
-- EDGE TABLE 6: CHOOSES
-- Agent makes a decision
-- ============================================================================
CREATE TABLE edge_chooses (
  agent_id INTEGER NOT NULL REFERENCES agent(id),
  decision_point_id INTEGER NOT NULL REFERENCES decision_point(id),
  chosen_option VARCHAR,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (agent_id, decision_point_id)
);

-- ============================================================================
-- EDGE TABLE 7: ACTS
-- Decision leads to action
-- ============================================================================
CREATE TABLE edge_acts (
  decision_point_id INTEGER NOT NULL REFERENCES decision_point(id),
  action_id INTEGER NOT NULL REFERENCES action(id),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (decision_point_id, action_id)
);

-- ============================================================================
-- EDGE TABLE 8: RESPONSIBLE_FOR
-- Agent is responsible for an action
-- ============================================================================
CREATE TABLE edge_responsible_for (
  agent_id INTEGER NOT NULL REFERENCES agent(id),
  action_id INTEGER NOT NULL REFERENCES action(id),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (agent_id, action_id)
);

-- ============================================================================
-- EDGE TABLE 9: PRODUCES_OUTCOME
-- Action produces an outcome
-- ============================================================================
CREATE TABLE edge_produces_outcome (
  action_id INTEGER NOT NULL REFERENCES action(id),
  outcome_id INTEGER NOT NULL REFERENCES outcome(id),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (action_id, outcome_id)
);

-- ============================================================================
-- EDGE TABLE 10: ASSESSED_BY
-- Outcome is assessed
-- ============================================================================
CREATE TABLE edge_assessed_by (
  outcome_id INTEGER NOT NULL REFERENCES outcome(id),
  assessment_id INTEGER NOT NULL REFERENCES assessment(id),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (outcome_id, assessment_id)
);

-- ============================================================================
-- EDGE TABLE 11: FULFILLS_PROMISE
-- Action fulfills a promise
-- ============================================================================
CREATE TABLE edge_fulfills_promise (
  action_id INTEGER NOT NULL REFERENCES action(id),
  promise_id INTEGER NOT NULL REFERENCES promise(id),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (action_id, promise_id)
);

-- ============================================================================
-- EDGE TABLE 12: OPERATES_IN_SESSION
-- Action occurs within a session
-- ============================================================================
CREATE TABLE edge_operates_in_session (
  action_id INTEGER NOT NULL REFERENCES action(id),
  session_id INTEGER NOT NULL REFERENCES session(id),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (action_id, session_id)
);

-- ============================================================================
-- EDGE TABLE 13: SESSION_HAS_CONTEXT
-- Session operates under a context
-- ============================================================================
CREATE TABLE edge_session_has_context (
  session_id INTEGER NOT NULL REFERENCES session(id),
  context_id INTEGER NOT NULL REFERENCES context(id),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (session_id, context_id)
);

-- ============================================================================
-- EDGE TABLE 14: SIGNAL_TRIGGERS_DECISION
-- A signal prompts a decision
-- ============================================================================
CREATE TABLE edge_signal_triggers_decision (
  signal_id INTEGER NOT NULL REFERENCES data_signal(id),
  decision_point_id INTEGER NOT NULL REFERENCES decision_point(id),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (signal_id, decision_point_id)
);

-- ============================================================================
-- EDGE TABLE 15: MENTIONS_CONCEPT
-- Action or promise mentions a concept
-- ============================================================================
CREATE TABLE edge_mentions_concept (
  action_id INTEGER REFERENCES action(id),
  promise_id INTEGER REFERENCES promise(id),
  concept_id INTEGER NOT NULL REFERENCES concept(id),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (COALESCE(action_id, 0), COALESCE(promise_id, 0), concept_id)
);

-- ============================================================================
-- EDGE TABLE 16: CONCEPT_RELATED
-- Two concepts are related
-- ============================================================================
CREATE TABLE edge_concept_related (
  concept_id_1 INTEGER NOT NULL REFERENCES concept(id),
  concept_id_2 INTEGER NOT NULL REFERENCES concept(id),
  similarity DOUBLE DEFAULT 0.5,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (concept_id_1, concept_id_2)
);

-- ============================================================================
-- EDGE TABLE 17: AGENT_TAG
-- Agent has a tag (e.g., 'reliable', 'fast', 'experimental')
-- ============================================================================
CREATE TABLE edge_agent_tag (
  agent_id INTEGER NOT NULL REFERENCES agent(id),
  tag VARCHAR,
  confidence DOUBLE DEFAULT 0.8,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (agent_id, tag)
);

-- ============================================================================
-- EDGE TABLE 18: TRUSTS
-- Agent A trusts agent B
-- ============================================================================
CREATE TABLE edge_trusts (
  agent_id_1 INTEGER NOT NULL REFERENCES agent(id),
  agent_id_2 INTEGER NOT NULL REFERENCES agent(id),
  trust_level DOUBLE DEFAULT 0.5,
  basis_promise_count INTEGER DEFAULT 0,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (agent_id_1, agent_id_2)
);

-- ============================================================================
-- EXAMPLE: Two AI Agents Coordinating a Task
-- Seed data demonstrating full promise lifecycle
-- ============================================================================

-- Seed agents
INSERT INTO agent (id, name, type, capabilities) VALUES
(1, 'Alice', 'autonomous_agent', json('{"skills": ["retrieval", "summarization"], "response_time_ms": 250}')),
(2, 'Bob', 'autonomous_agent', json('{"skills": ["analysis", "coding"], "response_time_ms": 500}')),
(3, 'Charlie', 'human', json('{"role": "supervisor"}')),
(4, 'DocumentAPI', 'external_service', json('{"availability": 0.99}'));

-- Seed context and signals
INSERT INTO context (id, description, constraints, priority) VALUES
(1, 'Document retrieval under normal load', json('{"max_latency_ms": 5000, "max_retries": 3}'), 1);

INSERT INTO data_signal (id, signal_type, payload, source_agent_id) VALUES
(1, 'user_input', json('{"request": "summarize document X"}'), 3);

-- Alice offers a promise to Bob
INSERT INTO promise (id, description, promiser_id, promisee_id, status, fulfillment_deadline)
VALUES (1, 'Retrieve and summarize document X within 30 seconds', 1, 2, 'offered',
        CURRENT_TIMESTAMP + INTERVAL 30 SECOND);

-- Bob accepts the promise
UPDATE promise SET status = 'accepted', accepted_at = CURRENT_TIMESTAMP WHERE id = 1;

-- Alice decides how to retrieve the document
INSERT INTO decision_point (id, description, decision_maker_id, options, chosen_option, rationale)
VALUES (1, 'Which retrieval method to use?', 1,
        json('[{"id": "cache", "description": "Use document cache"}, {"id": "db", "description": "Query primary database"}]'),
        'cache', 'Cache is faster and less resource-intensive');

-- Alice executes the action
INSERT INTO action (id, agent_id, action_type, description, parameters, status, duration_ms)
VALUES (1, 1, 'retrieve_document', 'Fetch document X from cache',
        json('{"document_id": "X", "source": "cache"}'), 'completed', 150);

-- Record the outcome
INSERT INTO outcome (id, description, success, metrics)
VALUES (1, 'Document retrieved and summarized successfully', true,
        json('{"latency": 150, "source": "cache", "summary_length": 150}'));

-- Mark promise as fulfilled
UPDATE promise SET status = 'fulfilled', completed_at = CURRENT_TIMESTAMP WHERE id = 1;

-- Bob assesses the promise
INSERT INTO assessment (id, promise_id, assessor_id, score, outcome, rationale)
VALUES (1, 1, 2, 0.95, 'kept',
        'Alice delivered summary in 2.8 seconds, well within 30-second deadline. Summary quality was high.');

-- Wire up the edges
INSERT INTO edge_makes_promise (promise_id, agent_id) VALUES (1, 1);
INSERT INTO edge_accepts_promise (promise_id, agent_id, accepted_at) VALUES (1, 2, CURRENT_TIMESTAMP);
INSERT INTO edge_observes_signal (agent_id, signal_id) VALUES (1, 1);
INSERT INTO edge_has_decision_point (context_id, decision_point_id) VALUES (1, 1);
INSERT INTO edge_chooses (agent_id, decision_point_id, chosen_option) VALUES (1, 1, 'cache');
INSERT INTO edge_acts (decision_point_id, action_id) VALUES (1, 1);
INSERT INTO edge_responsible_for (agent_id, action_id) VALUES (1, 1);
INSERT INTO edge_produces_outcome (action_id, outcome_id) VALUES (1, 1);
INSERT INTO edge_assessed_by (outcome_id, assessment_id) VALUES (1, 1);
INSERT INTO edge_fulfills_promise (action_id, promise_id) VALUES (1, 1);

-- ============================================================================
-- LIFECYCLE QUERY 1: Full Decision Trace
-- What signal led to what decision, which led to what action, which produced what outcome?
-- ============================================================================
-- SELECT
--   ds.signal_type,
--   ds.payload,
--   dp.description as decision,
--   dp.chosen_option,
--   ac.action_type,
--   ac.description as action_description,
--   o.description as outcome,
--   o.success
-- FROM data_signal ds
-- JOIN edge_signal_triggers_decision estd ON ds.id = estd.signal_id
-- JOIN decision_point dp ON estd.decision_point_id = dp.id
-- JOIN edge_acts ea ON dp.id = ea.decision_point_id
-- JOIN action ac ON ea.action_id = ac.id
-- JOIN edge_produces_outcome epo ON ac.id = epo.action_id
-- JOIN outcome o ON epo.outcome_id = o.id
-- ORDER BY ds.created_at;

-- ============================================================================
-- LIFECYCLE QUERY 2: Promise Lifecycle
-- What was promised, was it accepted, was it fulfilled, and what's the assessment?
-- ============================================================================
-- SELECT
--   p.id as promise_id,
--   p.description,
--   ag_promiser.name as promiser,
--   ag_promisee.name as promisee,
--   p.status,
--   p.fulfillment_deadline,
--   p.completed_at,
--   a.outcome as assessment_outcome,
--   a.score as assessment_score
-- FROM promise p
-- JOIN agent ag_promiser ON p.promiser_id = ag_promiser.id
-- JOIN agent ag_promisee ON p.promisee_id = ag_promisee.id
-- LEFT JOIN assessment a ON p.id = a.promise_id
-- ORDER BY p.offered_at DESC;

-- ============================================================================
-- LIFECYCLE QUERY 3: Agent Reputation
-- What's agent X's track record of promise-keeping?
-- ============================================================================
-- SELECT
--   ag.name,
--   COUNT(DISTINCT p.id) as total_promises,
--   COUNT(CASE WHEN a.outcome = 'kept' THEN 1 END) as kept_promises,
--   AVG(CASE WHEN a.outcome = 'kept' THEN a.score ELSE 0 END) as avg_kept_score,
--   MAX(rs.score) as current_trust_score
-- FROM agent ag
-- LEFT JOIN promise p ON ag.id = p.promiser_id
-- LEFT JOIN assessment a ON p.id = a.promise_id
-- LEFT JOIN reputation_snapshot rs ON ag.id = rs.agent_id
-- GROUP BY ag.id, ag.name
-- ORDER BY avg_kept_score DESC;

-- ============================================================================
-- LIFECYCLE QUERY 4: Active and Overdue Promises
-- ============================================================================
-- Active promises: awaiting completion
-- SELECT p.id, p.description, p.fulfillment_deadline
-- FROM promise p
-- WHERE p.status IN ('accepted', 'active')
-- ORDER BY p.fulfillment_deadline ASC;

-- Overdue promises: passed deadline, not yet assessed
-- SELECT p.id, p.description, p.fulfillment_deadline
-- FROM promise p
-- WHERE p.status = 'active'
--   AND p.fulfillment_deadline < CURRENT_TIMESTAMP
-- ORDER BY p.fulfillment_deadline ASC;

-- ============================================================================
-- LIFECYCLE QUERY 5: Signal to Trust Trace
-- How did this agent's trust score change as a result of fulfilling promises?
-- ============================================================================
-- WITH signal_to_promise AS (
--   SELECT
--     ds.id as signal_id,
--     p.id as promise_id,
--     p.description,
--     a.outcome,
--     a.score,
--     ag.name as agent_name,
--     ag.trust_score
--   FROM data_signal ds
--   JOIN edge_signal_triggers_decision estd ON ds.id = estd.signal_id
--   JOIN decision_point dp ON estd.decision_point_id = dp.id
--   JOIN edge_acts ea ON dp.id = ea.decision_point_id
--   JOIN action ac ON ea.action_id = ac.id
--   JOIN edge_fulfills_promise efp ON ac.id = efp.action_id
--   JOIN promise p ON efp.promise_id = p.id
--   JOIN agent ag ON p.promiser_id = ag.id
--   LEFT JOIN assessment a ON p.id = a.promise_id
-- )
-- SELECT
--   agent_name,
--   COUNT(DISTINCT promise_id) as promises_fulfilled,
--   AVG(score) as avg_fulfillment_score,
--   trust_score as current_trust
-- FROM signal_to_promise
-- WHERE outcome = 'kept'
-- GROUP BY agent_name, trust_score;
