SELECT developer, count(*) AS open_model_count
FROM model
WHERE has_open_weights
GROUP BY developer
ORDER BY open_model_count DESC, developer;
