SELECT b.benchmark_code, b.version, e.score_pct, e.evaluated_date
FROM model AS m
JOIN evaluation AS e USING (model_id)
JOIN benchmark AS b USING (benchmark_id)
WHERE m.model_code = 'delta-code'
ORDER BY b.benchmark_code, b.version;
