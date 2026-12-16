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
