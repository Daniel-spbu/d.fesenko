SELECT m.model_code, count(e.benchmark_id) AS benchmark_count
FROM model AS m
LEFT JOIN evaluation AS e USING (model_id)
GROUP BY m.model_code
ORDER BY benchmark_count DESC, m.model_code;
