DROP DATABASE IF EXISTS "d.fesenko";
CREATE DATABASE "d.fesenko" WITH ENCODING 'UTF8' TEMPLATE template0;
\connect "d.fesenko"

CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE model (
    model_id bigint GENERATED ALWAYS AS IDENTITY,
    model_code text NOT NULL,
    developer text NOT NULL,
    released_date date NOT NULL,
    context_tokens integer NOT NULL,
    has_open_weights boolean NOT NULL
);

CREATE TABLE benchmark (
    benchmark_id bigint GENERATED ALWAYS AS IDENTITY,
    benchmark_code text NOT NULL,
    version text NOT NULL,
    category text NOT NULL,
    protocol text NOT NULL,
    task_count integer NOT NULL
);

CREATE TABLE evaluation (
    evaluation_id bigint GENERATED ALWAYS AS IDENTITY,
    model_id bigint NOT NULL,
    benchmark_id bigint NOT NULL,
    score_pct numeric(5,2) NOT NULL,
    evaluated_date date NOT NULL
);

CREATE TABLE api_tariff (
    api_tariff_id bigint GENERATED ALWAYS AS IDENTITY,
    model_id bigint NOT NULL,
    valid_period daterange NOT NULL,
    input_usd numeric(12,6) NOT NULL,
    output_usd numeric(12,6) NOT NULL
);
-- Fictional releases, bench suites and scores for coursework.
INSERT INTO model (model_code, developer, released_date, context_tokens, has_open_weights)
VALUES
    ('aster-mini', 'Aster Labs', '2025-01-15', 32000, true),
    ('aster-pro', 'Aster Labs', '2025-03-20', 128000, false),
    ('aster-max', 'Aster Labs', '2025-07-12', 256000, false),
    ('birch-lite', 'Birch AI', '2025-02-01', 64000, true),
    ('birch-pro', 'Birch AI', '2025-05-04', 128000, true),
    ('birch-ultra', 'Birch AI', '2025-09-10', 256000, false),
    ('cedar-base', 'Cedar Systems', '2025-01-22', 16000, true),
    ('cedar-plus', 'Cedar Systems', '2025-04-04', 64000, true),
    ('cedar-long', 'Cedar Systems', '2025-10-10', 512000, false),
    ('delta-small', 'Delta Compute', '2025-02-16', 32000, true),
    ('delta-code', 'Delta Compute', '2025-06-02', 96000, true),
    ('delta-reason', 'Delta Compute', '2025-11-03', 128000, false),
    ('elm-tiny', 'Elm Research', '2025-01-12', 8000, true),
    ('elm-instruct', 'Elm Research', '2025-06-11', 32000, true),
    ('elm-experimental', 'Elm Research', '2025-11-03', 32000, true);

INSERT INTO benchmark (benchmark_code, version, category, protocol, task_count)
VALUES
    ('code-repair', '1.0', 'coding', 'Single patch, hidden unit tests', 200),
    ('code-repair', '2.0', 'coding', 'Single patch, hidden unit tests, expanded corpus', 300),
    ('sql-compose', '1.0', 'coding', 'Execution match, read-only SQL', 150),
    ('python-functions', '1.0', 'coding', 'One completion per function', 180),
    ('dependency-upgrade', '1.0', 'coding', 'Build and test after one patch', 100),
    ('logic-grid', '1.0', 'reasoning', 'Exact solution match', 120),
    ('proof-check', '1.0', 'reasoning', 'Exact corrected inference match', 100),
    ('numeric-word', '1.0', 'reasoning', 'Exact numeric answer', 250),
    ('causal-choice', '1.0', 'reasoning', 'One option per question', 180),
    ('constraint-plan', '1.0', 'reasoning', 'Feasibility checked by solver', 90),
    ('fact-extract', '1.0', 'text', 'Exact structured facts match', 250),
    ('intent-route', '1.0', 'text', 'Exact intent label match', 400),
    ('long-context', '1.0', 'text', 'Exact value match from source', 140),
    ('citation-match', '1.0', 'text', 'Exact supporting passage match', 160),
    ('entity-link', '1.0', 'text', 'Exact entity identifier match', 200);

INSERT INTO evaluation (model_id, benchmark_id, score_pct, evaluated_date)
SELECT m.model_id, b.benchmark_id,
       round((18 + mod(m.model_id * 13 + b.benchmark_id * 17, 75))::numeric, 2),
       DATE '2025-12-01'
FROM model AS m CROSS JOIN benchmark AS b
WHERE b.benchmark_code <> 'code-repair'
  AND mod(m.model_id + b.benchmark_id, 4) <> 0
  AND m.model_code <> 'elm-experimental';

INSERT INTO evaluation (model_id, benchmark_id, score_pct, evaluated_date)
SELECT m.model_id, b.benchmark_id, sample.score_pct, DATE '2025-12-01'
FROM (VALUES ('elm-tiny', 0), ('aster-mini', 70), ('aster-pro', 85),
             ('birch-pro', 83), ('cedar-plus', 85), ('delta-code', 90),
             ('birch-ultra', 90), ('aster-max', 88), ('delta-reason', 82))
     AS sample(model_code, score_pct)
JOIN model AS m USING (model_code)
JOIN benchmark AS b ON b.benchmark_code = 'code-repair' AND b.version = '1.0';

INSERT INTO api_tariff (model_id, valid_period, input_usd, output_usd)
SELECT m.model_id, daterange(DATE '2026-01-01', NULL, '[)'),
       sample.input_usd, sample.output_usd
FROM (VALUES ('aster-mini', 0.30, 0.50), ('aster-pro', 1.00, 5.00),
             ('aster-max', 3.50, 5.00), ('birch-lite', 0.40, 0.50),
             ('birch-pro', 2.00, 5.00), ('birch-ultra', 5.00, 5.00),
             ('cedar-base', 0.10, 0.30), ('cedar-plus', 1.40, 3.00),
             ('cedar-long', 4.00, 6.00), ('delta-small', 0.30, 0.70),
             ('delta-code', 4.00, 5.00), ('delta-reason', 2.50, 4.00),
             ('elm-tiny', 0.00, 0.00), ('elm-instruct', 0.70, 2.00))
     AS sample(model_code, input_usd, output_usd)
JOIN model AS m USING (model_code);

INSERT INTO api_tariff (model_id, valid_period, input_usd, output_usd)
SELECT model_id, daterange(DATE '2025-08-01', DATE '2026-01-01', '[)'), 1.50, 6.00
FROM model WHERE model_code = 'aster-pro';
ALTER TABLE model
    ADD CONSTRAINT pk_model PRIMARY KEY (model_id),
    ADD CONSTRAINT uq_model_code UNIQUE (model_code),
    ADD CONSTRAINT ck_model_code CHECK (model_code ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
    ADD CONSTRAINT ck_model_developer CHECK (length(btrim(developer)) > 0),
    ADD CONSTRAINT ck_model_context CHECK (context_tokens > 0);

ALTER TABLE benchmark
    ADD CONSTRAINT pk_benchmark PRIMARY KEY (benchmark_id),
    ADD CONSTRAINT uq_benchmark_version UNIQUE (benchmark_code, version),
    ADD CONSTRAINT ck_benchmark_code CHECK (benchmark_code ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
    ADD CONSTRAINT ck_benchmark_category CHECK (category IN ('coding', 'reasoning', 'text')),
    ADD CONSTRAINT ck_benchmark_details CHECK (
        length(btrim(version)) > 0 AND length(btrim(protocol)) > 0 AND task_count > 0
    );

ALTER TABLE evaluation
    ADD CONSTRAINT pk_evaluation PRIMARY KEY (evaluation_id),
    ADD CONSTRAINT uq_evaluation_benchmark_model UNIQUE (benchmark_id, model_id),
    ADD CONSTRAINT ck_evaluation_score CHECK (score_pct BETWEEN 0 AND 100),
    ADD CONSTRAINT fk_evaluation_model FOREIGN KEY (model_id)
        REFERENCES model (model_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    ADD CONSTRAINT fk_evaluation_benchmark FOREIGN KEY (benchmark_id)
        REFERENCES benchmark (benchmark_id) ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE api_tariff
    ADD CONSTRAINT pk_api_tariff PRIMARY KEY (api_tariff_id),
    ADD CONSTRAINT ck_api_tariff_period CHECK (
        NOT isempty(valid_period) AND NOT lower_inf(valid_period)
        AND isfinite(lower(valid_period))
        AND (upper_inf(valid_period) OR isfinite(upper(valid_period)))
    ),
    ADD CONSTRAINT ck_api_tariff_price CHECK (
        input_usd >= 0 AND input_usd <> 'NaN'::numeric
        AND output_usd >= 0 AND output_usd <> 'NaN'::numeric
    ),
    ADD CONSTRAINT fk_api_tariff_model FOREIGN KEY (model_id)
        REFERENCES model (model_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    ADD CONSTRAINT ex_api_tariff_no_overlap
        EXCLUDE USING gist (model_id WITH =, valid_period WITH &&);
CREATE INDEX ix_model_release ON model (released_date DESC, model_id);
CREATE INDEX ix_benchmark_category ON benchmark (category, benchmark_code, version);
CREATE INDEX ix_evaluation_model ON evaluation (model_id, benchmark_id);
CREATE INDEX ix_api_tariff_history ON api_tariff (model_id, lower(valid_period) DESC);
