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
