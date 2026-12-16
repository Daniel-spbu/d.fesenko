SELECT model_code, developer, context_tokens
FROM model
WHERE context_tokens >= 128000
ORDER BY context_tokens DESC, model_code;
