# Сравнение языковых моделей

PostgreSQL 18. База данных `d.fesenko`. Проверено на PostgreSQL 18.6 (Windows).

## Запуск в Windows CMD

Требуется установленный PostgreSQL и доступная команда `psql`. Из каталога проекта:

```cmd
chcp 1251
set PGCLIENTENCODING=WIN1251
psql -U postgres -v ON_ERROR_STOP=1 -d postgres -f d.fesenko.sql
```

Команда пересоздаёт базу `d.fesenko`, удаляя её прежнее содержимое.

## Проверка

```cmd
psql -U postgres -v ON_ERROR_STOP=1 -d d.fesenko -f check.sql > docs\explain.txt 2>&1
```

При успешной проверке журнал заканчивается сообщением `ALL CHECKS PASSED`.

## Файлы

- `d.fesenko.sql` — SQL-дамп.
- `db/` — схема и данные.
- `queries/` — десять запросов.
- `docs/` — отчёт, ER-диаграмма и планы выполнения.
- `check.sql` — проверка ограничений, запросов и планов.
