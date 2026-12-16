SELECT benchmark_code, version, task_count
FROM benchmark
WHERE category = 'coding'
ORDER BY benchmark_code, version;
