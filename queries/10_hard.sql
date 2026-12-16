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
