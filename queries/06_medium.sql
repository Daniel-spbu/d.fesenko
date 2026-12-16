SELECT lower(t.valid_period) AS starts_on, upper(t.valid_period) AS ends_before,
       t.input_usd, t.output_usd
FROM model AS m
JOIN api_tariff AS t USING (model_id)
WHERE m.model_code = 'aster-pro'
ORDER BY lower(t.valid_period) DESC;
