\set ON_ERROR_STOP on
\pset null '[NULL]'
\echo === SERVER AND TABLES ===
SELECT current_database(), version(), current_setting('server_encoding');
\dt
\di
SELECT 'model' AS table_name, count(*) FROM model UNION ALL SELECT 'benchmark', count(*) FROM benchmark UNION ALL SELECT 'evaluation', count(*) FROM evaluation UNION ALL SELECT 'api_tariff', count(*) FROM api_tariff;
DO $$ BEGIN
 IF (SELECT count(*) FROM model) <> 15 OR (SELECT count(*) FROM benchmark) <> 15 OR (SELECT count(*) FROM evaluation) <> 145 OR (SELECT count(*) FROM api_tariff) <> 15 THEN RAISE EXCEPTION 'Unexpected row counts'; END IF;
END $$;
\echo === CONSTRAINT TESTS ===
BEGIN;
DO $$ BEGIN
 BEGIN
  INSERT INTO model(model_id,model_code,developer,released_date,context_tokens,has_open_weights) OVERRIDING SYSTEM VALUE SELECT -1,model_code,developer,released_date,context_tokens,has_open_weights FROM model WHERE model_id=1;
  RAISE EXCEPTION 'Duplicate accepted'; EXCEPTION WHEN unique_violation THEN RAISE NOTICE 'UNIQUE OK'; END;
 BEGIN
  UPDATE evaluation SET score_pct=101 WHERE evaluation_id=(SELECT min(evaluation_id) FROM evaluation);
  RAISE EXCEPTION 'Invalid score accepted'; EXCEPTION WHEN check_violation THEN RAISE NOTICE 'CHECK OK'; END;
 BEGIN
  UPDATE evaluation SET model_id=-1 WHERE evaluation_id=(SELECT min(evaluation_id) FROM evaluation);
  RAISE EXCEPTION 'Invalid FK accepted'; EXCEPTION WHEN foreign_key_violation THEN RAISE NOTICE 'FK OK'; END;
 BEGIN
  INSERT INTO api_tariff(api_tariff_id,model_id,valid_period,input_usd,output_usd) OVERRIDING SYSTEM VALUE SELECT -1,model_id,valid_period,input_usd,output_usd FROM api_tariff LIMIT 1;
  RAISE EXCEPTION 'Overlap accepted'; EXCEPTION WHEN exclusion_violation THEN RAISE NOTICE 'EXCLUDE OK'; END;
END $$;
ROLLBACK;
ANALYZE;

\echo === QUERY 01 ===
SELECT model_code, developer, context_tokens
FROM model
WHERE context_tokens >= 128000
ORDER BY context_tokens DESC, model_code;
DO $$ BEGIN IF (SELECT count(*) FROM (SELECT model_code, developer, context_tokens
FROM model
WHERE context_tokens >= 128000
ORDER BY context_tokens DESC, model_code) AS result) <> 6 THEN RAISE EXCEPTION 'Unexpected row count for query 1'; END IF; END $$;

\echo === QUERY 02 ===
SELECT model_code, developer, released_date
FROM model
ORDER BY released_date DESC, model_id
LIMIT 5;
DO $$ BEGIN IF (SELECT count(*) FROM (SELECT model_code, developer, released_date
FROM model
ORDER BY released_date DESC, model_id
LIMIT 5) AS result) <> 5 THEN RAISE EXCEPTION 'Unexpected row count for query 2'; END IF; END $$;

\echo === QUERY 03 ===
SELECT benchmark_code, version, task_count
FROM benchmark
WHERE category = 'coding'
ORDER BY benchmark_code, version;
DO $$ BEGIN IF (SELECT count(*) FROM (SELECT benchmark_code, version, task_count
FROM benchmark
WHERE category = 'coding'
ORDER BY benchmark_code, version) AS result) <> 5 THEN RAISE EXCEPTION 'Unexpected row count for query 3'; END IF; END $$;

\echo === QUERY 04 ===
SELECT developer, count(*) AS open_model_count
FROM model
WHERE has_open_weights
GROUP BY developer
ORDER BY open_model_count DESC, developer;
DO $$ BEGIN IF (SELECT count(*) FROM (SELECT developer, count(*) AS open_model_count
FROM model
WHERE has_open_weights
GROUP BY developer
ORDER BY open_model_count DESC, developer) AS result) <> 5 THEN RAISE EXCEPTION 'Unexpected row count for query 4'; END IF; END $$;

\echo === QUERY 05 ===
SELECT b.benchmark_code, b.version, e.score_pct, e.evaluated_date
FROM model AS m
JOIN evaluation AS e USING (model_id)
JOIN benchmark AS b USING (benchmark_id)
WHERE m.model_code = 'delta-code'
ORDER BY b.benchmark_code, b.version;
DO $$ BEGIN IF (SELECT count(*) FROM (SELECT b.benchmark_code, b.version, e.score_pct, e.evaluated_date
FROM model AS m
JOIN evaluation AS e USING (model_id)
JOIN benchmark AS b USING (benchmark_id)
WHERE m.model_code = 'delta-code'
ORDER BY b.benchmark_code, b.version) AS result) <> 11 THEN RAISE EXCEPTION 'Unexpected row count for query 5'; END IF; END $$;

\echo === QUERY 06 ===
SELECT lower(t.valid_period) AS starts_on, upper(t.valid_period) AS ends_before,
       t.input_usd, t.output_usd
FROM model AS m
JOIN api_tariff AS t USING (model_id)
WHERE m.model_code = 'aster-pro'
ORDER BY lower(t.valid_period) DESC;
DO $$ BEGIN IF (SELECT count(*) FROM (SELECT lower(t.valid_period) AS starts_on, upper(t.valid_period) AS ends_before,
       t.input_usd, t.output_usd
FROM model AS m
JOIN api_tariff AS t USING (model_id)
WHERE m.model_code = 'aster-pro'
ORDER BY lower(t.valid_period) DESC) AS result) <> 2 THEN RAISE EXCEPTION 'Unexpected row count for query 6'; END IF; END $$;

\echo === QUERY 07 ===
SELECT m.model_code, count(e.benchmark_id) AS benchmark_count
FROM model AS m
LEFT JOIN evaluation AS e USING (model_id)
GROUP BY m.model_code
ORDER BY benchmark_count DESC, m.model_code;
DO $$ BEGIN IF (SELECT count(*) FROM (SELECT m.model_code, count(e.benchmark_id) AS benchmark_count
FROM model AS m
LEFT JOIN evaluation AS e USING (model_id)
GROUP BY m.model_code
ORDER BY benchmark_count DESC, m.model_code) AS result) <> 15 THEN RAISE EXCEPTION 'Unexpected row count for query 7'; END IF; END $$;

\echo === QUERY 08 ===
WITH ranked AS (
    SELECT m.model_code, e.score_pct,
            dense_rank() OVER (ORDER BY e.score_pct DESC) AS place
    FROM benchmark AS b
    JOIN evaluation AS e USING (benchmark_id)
    JOIN model AS m USING (model_id)
    WHERE b.benchmark_code = 'code-repair' AND b.version = '1.0'
)
SELECT model_code, score_pct
FROM ranked
WHERE place = 1
ORDER BY model_code;
DO $$ BEGIN IF (SELECT count(*) FROM (WITH ranked AS (
    SELECT m.model_code, e.score_pct,
            dense_rank() OVER (ORDER BY e.score_pct DESC) AS place
    FROM benchmark AS b
    JOIN evaluation AS e USING (benchmark_id)
    JOIN model AS m USING (model_id)
    WHERE b.benchmark_code = 'code-repair' AND b.version = '1.0'
)
SELECT model_code, score_pct
FROM ranked
WHERE place = 1
ORDER BY model_code) AS result) <> 2 THEN RAISE EXCEPTION 'Unexpected row count for query 8'; END IF; END $$;

\echo === QUERY 09 ===
WITH comparison AS (
    SELECT m.model_code, e.score_pct,
            t.input_usd + 0.2 * t.output_usd AS cost_usd
    FROM benchmark AS b
    JOIN evaluation AS e USING (benchmark_id)
    JOIN model AS m USING (model_id)
    JOIN api_tariff AS t ON t.model_id = m.model_id
         AND t.valid_period @> DATE '2026-02-01'
    WHERE b.benchmark_code = 'code-repair' AND b.version = '1.0'
)
SELECT model_code, score_pct, cost_usd
FROM comparison
WHERE cost_usd <= 3
ORDER BY score_pct DESC, cost_usd, model_code
LIMIT 1;
DO $$ BEGIN IF (SELECT count(*) FROM (WITH comparison AS (
    SELECT m.model_code, e.score_pct,
            t.input_usd + 0.2 * t.output_usd AS cost_usd
    FROM benchmark AS b
    JOIN evaluation AS e USING (benchmark_id)
    JOIN model AS m USING (model_id)
    JOIN api_tariff AS t ON t.model_id = m.model_id
         AND t.valid_period @> DATE '2026-02-01'
    WHERE b.benchmark_code = 'code-repair' AND b.version = '1.0'
)
SELECT model_code, score_pct, cost_usd
FROM comparison
WHERE cost_usd <= 3
ORDER BY score_pct DESC, cost_usd, model_code
LIMIT 1) AS result) <> 1 THEN RAISE EXCEPTION 'Unexpected row count for query 9'; END IF; END $$;

\echo === QUERY 10 ===
WITH comparison AS (
    SELECT m.model_code, e.score_pct,
           t.input_usd + 0.2 * t.output_usd AS cost_usd
    FROM benchmark AS b
    JOIN evaluation AS e USING (benchmark_id)
    JOIN model AS m USING (model_id)
    JOIN api_tariff AS t ON t.model_id = m.model_id
        AND t.valid_period @> DATE '2026-02-01'
    WHERE b.benchmark_code = 'code-repair' AND b.version = '1.0'
)
SELECT candidate.model_code, candidate.score_pct, candidate.cost_usd
FROM comparison AS candidate
LEFT JOIN comparison AS better
    ON better.cost_usd <= candidate.cost_usd
   AND better.score_pct >= candidate.score_pct
   AND (better.cost_usd < candidate.cost_usd
        OR better.score_pct > candidate.score_pct)
WHERE better.model_code IS NULL
ORDER BY candidate.cost_usd, candidate.score_pct DESC, candidate.model_code;
DO $$ BEGIN IF (SELECT count(*) FROM (WITH comparison AS (
    SELECT m.model_code, e.score_pct,
           t.input_usd + 0.2 * t.output_usd AS cost_usd
    FROM benchmark AS b
    JOIN evaluation AS e USING (benchmark_id)
    JOIN model AS m USING (model_id)
    JOIN api_tariff AS t ON t.model_id = m.model_id
        AND t.valid_period @> DATE '2026-02-01'
    WHERE b.benchmark_code = 'code-repair' AND b.version = '1.0'
)
SELECT candidate.model_code, candidate.score_pct, candidate.cost_usd
FROM comparison AS candidate
LEFT JOIN comparison AS better
    ON better.cost_usd <= candidate.cost_usd
   AND better.score_pct >= candidate.score_pct
   AND (better.cost_usd < candidate.cost_usd
        OR better.score_pct > candidate.score_pct)
WHERE better.model_code IS NULL
ORDER BY candidate.cost_usd, candidate.score_pct DESC, candidate.model_code) AS result) <> 6 THEN RAISE EXCEPTION 'Unexpected row count for query 10'; END IF; END $$;

\echo === PLANS BEFORE ADDITIONAL INDEXES ===
BEGIN;
DROP INDEX ix_model_release, ix_benchmark_category, ix_evaluation_model, ix_api_tariff_history;
\echo === BEFORE 01 ===
EXPLAIN (ANALYZE, BUFFERS) SELECT model_code, developer, context_tokens
FROM model
WHERE context_tokens >= 128000
ORDER BY context_tokens DESC, model_code;
\echo === BEFORE 02 ===
EXPLAIN (ANALYZE, BUFFERS) SELECT model_code, developer, released_date
FROM model
ORDER BY released_date DESC, model_id
LIMIT 5;
\echo === BEFORE 03 ===
EXPLAIN (ANALYZE, BUFFERS) SELECT benchmark_code, version, task_count
FROM benchmark
WHERE category = 'coding'
ORDER BY benchmark_code, version;
\echo === BEFORE 04 ===
EXPLAIN (ANALYZE, BUFFERS) SELECT developer, count(*) AS open_model_count
FROM model
WHERE has_open_weights
GROUP BY developer
ORDER BY open_model_count DESC, developer;
\echo === BEFORE 05 ===
EXPLAIN (ANALYZE, BUFFERS) SELECT b.benchmark_code, b.version, e.score_pct, e.evaluated_date
FROM model AS m
JOIN evaluation AS e USING (model_id)
JOIN benchmark AS b USING (benchmark_id)
WHERE m.model_code = 'delta-code'
ORDER BY b.benchmark_code, b.version;
\echo === BEFORE 06 ===
EXPLAIN (ANALYZE, BUFFERS) SELECT lower(t.valid_period) AS starts_on, upper(t.valid_period) AS ends_before,
       t.input_usd, t.output_usd
FROM model AS m
JOIN api_tariff AS t USING (model_id)
WHERE m.model_code = 'aster-pro'
ORDER BY lower(t.valid_period) DESC;
\echo === BEFORE 07 ===
EXPLAIN (ANALYZE, BUFFERS) SELECT m.model_code, count(e.benchmark_id) AS benchmark_count
FROM model AS m
LEFT JOIN evaluation AS e USING (model_id)
GROUP BY m.model_code
ORDER BY benchmark_count DESC, m.model_code;
\echo === BEFORE 08 ===
EXPLAIN (ANALYZE, BUFFERS) WITH ranked AS (
    SELECT m.model_code, e.score_pct,
            dense_rank() OVER (ORDER BY e.score_pct DESC) AS place
    FROM benchmark AS b
    JOIN evaluation AS e USING (benchmark_id)
    JOIN model AS m USING (model_id)
    WHERE b.benchmark_code = 'code-repair' AND b.version = '1.0'
)
SELECT model_code, score_pct
FROM ranked
WHERE place = 1
ORDER BY model_code;
\echo === BEFORE 09 ===
EXPLAIN (ANALYZE, BUFFERS) WITH comparison AS (
    SELECT m.model_code, e.score_pct,
            t.input_usd + 0.2 * t.output_usd AS cost_usd
    FROM benchmark AS b
    JOIN evaluation AS e USING (benchmark_id)
    JOIN model AS m USING (model_id)
    JOIN api_tariff AS t ON t.model_id = m.model_id
         AND t.valid_period @> DATE '2026-02-01'
    WHERE b.benchmark_code = 'code-repair' AND b.version = '1.0'
)
SELECT model_code, score_pct, cost_usd
FROM comparison
WHERE cost_usd <= 3
ORDER BY score_pct DESC, cost_usd, model_code
LIMIT 1;
\echo === BEFORE 10 ===
EXPLAIN (ANALYZE, BUFFERS) WITH comparison AS (
    SELECT m.model_code, e.score_pct,
           t.input_usd + 0.2 * t.output_usd AS cost_usd
    FROM benchmark AS b
    JOIN evaluation AS e USING (benchmark_id)
    JOIN model AS m USING (model_id)
    JOIN api_tariff AS t ON t.model_id = m.model_id
        AND t.valid_period @> DATE '2026-02-01'
    WHERE b.benchmark_code = 'code-repair' AND b.version = '1.0'
)
SELECT candidate.model_code, candidate.score_pct, candidate.cost_usd
FROM comparison AS candidate
LEFT JOIN comparison AS better
    ON better.cost_usd <= candidate.cost_usd
   AND better.score_pct >= candidate.score_pct
   AND (better.cost_usd < candidate.cost_usd
        OR better.score_pct > candidate.score_pct)
WHERE better.model_code IS NULL
ORDER BY candidate.cost_usd, candidate.score_pct DESC, candidate.model_code;
ROLLBACK;
\echo === PLANS AFTER ADDITIONAL INDEXES ===
\echo === AFTER 01 ===
EXPLAIN (ANALYZE, BUFFERS) SELECT model_code, developer, context_tokens
FROM model
WHERE context_tokens >= 128000
ORDER BY context_tokens DESC, model_code;
\echo === AFTER 02 ===
EXPLAIN (ANALYZE, BUFFERS) SELECT model_code, developer, released_date
FROM model
ORDER BY released_date DESC, model_id
LIMIT 5;
\echo === AFTER 03 ===
EXPLAIN (ANALYZE, BUFFERS) SELECT benchmark_code, version, task_count
FROM benchmark
WHERE category = 'coding'
ORDER BY benchmark_code, version;
\echo === AFTER 04 ===
EXPLAIN (ANALYZE, BUFFERS) SELECT developer, count(*) AS open_model_count
FROM model
WHERE has_open_weights
GROUP BY developer
ORDER BY open_model_count DESC, developer;
\echo === AFTER 05 ===
EXPLAIN (ANALYZE, BUFFERS) SELECT b.benchmark_code, b.version, e.score_pct, e.evaluated_date
FROM model AS m
JOIN evaluation AS e USING (model_id)
JOIN benchmark AS b USING (benchmark_id)
WHERE m.model_code = 'delta-code'
ORDER BY b.benchmark_code, b.version;
\echo === AFTER 06 ===
EXPLAIN (ANALYZE, BUFFERS) SELECT lower(t.valid_period) AS starts_on, upper(t.valid_period) AS ends_before,
       t.input_usd, t.output_usd
FROM model AS m
JOIN api_tariff AS t USING (model_id)
WHERE m.model_code = 'aster-pro'
ORDER BY lower(t.valid_period) DESC;
\echo === AFTER 07 ===
EXPLAIN (ANALYZE, BUFFERS) SELECT m.model_code, count(e.benchmark_id) AS benchmark_count
FROM model AS m
LEFT JOIN evaluation AS e USING (model_id)
GROUP BY m.model_code
ORDER BY benchmark_count DESC, m.model_code;
\echo === AFTER 08 ===
EXPLAIN (ANALYZE, BUFFERS) WITH ranked AS (
    SELECT m.model_code, e.score_pct,
            dense_rank() OVER (ORDER BY e.score_pct DESC) AS place
    FROM benchmark AS b
    JOIN evaluation AS e USING (benchmark_id)
    JOIN model AS m USING (model_id)
    WHERE b.benchmark_code = 'code-repair' AND b.version = '1.0'
)
SELECT model_code, score_pct
FROM ranked
WHERE place = 1
ORDER BY model_code;
\echo === AFTER 09 ===
EXPLAIN (ANALYZE, BUFFERS) WITH comparison AS (
    SELECT m.model_code, e.score_pct,
            t.input_usd + 0.2 * t.output_usd AS cost_usd
    FROM benchmark AS b
    JOIN evaluation AS e USING (benchmark_id)
    JOIN model AS m USING (model_id)
    JOIN api_tariff AS t ON t.model_id = m.model_id
         AND t.valid_period @> DATE '2026-02-01'
    WHERE b.benchmark_code = 'code-repair' AND b.version = '1.0'
)
SELECT model_code, score_pct, cost_usd
FROM comparison
WHERE cost_usd <= 3
ORDER BY score_pct DESC, cost_usd, model_code
LIMIT 1;
\echo === AFTER 10 ===
EXPLAIN (ANALYZE, BUFFERS) WITH comparison AS (
    SELECT m.model_code, e.score_pct,
           t.input_usd + 0.2 * t.output_usd AS cost_usd
    FROM benchmark AS b
    JOIN evaluation AS e USING (benchmark_id)
    JOIN model AS m USING (model_id)
    JOIN api_tariff AS t ON t.model_id = m.model_id
        AND t.valid_period @> DATE '2026-02-01'
    WHERE b.benchmark_code = 'code-repair' AND b.version = '1.0'
)
SELECT candidate.model_code, candidate.score_pct, candidate.cost_usd
FROM comparison AS candidate
LEFT JOIN comparison AS better
    ON better.cost_usd <= candidate.cost_usd
   AND better.score_pct >= candidate.score_pct
   AND (better.cost_usd < candidate.cost_usd
        OR better.score_pct > candidate.score_pct)
WHERE better.model_code IS NULL
ORDER BY candidate.cost_usd, candidate.score_pct DESC, candidate.model_code;
\echo === ALL CHECKS PASSED ===
