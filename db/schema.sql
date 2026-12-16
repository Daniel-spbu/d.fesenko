CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE model (
    model_id bigint GENERATED ALWAYS AS IDENTITY,
    model_code text NOT NULL,
    developer text NOT NULL,
    released_date date NOT NULL,
    context_tokens integer NOT NULL,
    has_open_weights boolean NOT NULL
);

CREATE TABLE benchmark (
    benchmark_id bigint GENERATED ALWAYS AS IDENTITY,
    benchmark_code text NOT NULL,
    version text NOT NULL,
    category text NOT NULL,
    protocol text NOT NULL,
    task_count integer NOT NULL
);

CREATE TABLE evaluation (
    evaluation_id bigint GENERATED ALWAYS AS IDENTITY,
    model_id bigint NOT NULL,
    benchmark_id bigint NOT NULL,
    score_pct numeric(5,2) NOT NULL,
    evaluated_date date NOT NULL
);

CREATE TABLE api_tariff (
    api_tariff_id bigint GENERATED ALWAYS AS IDENTITY,
    model_id bigint NOT NULL,
    valid_period daterange NOT NULL,
    input_usd numeric(12,6) NOT NULL,
    output_usd numeric(12,6) NOT NULL
);
ALTER TABLE model
    ADD CONSTRAINT pk_model PRIMARY KEY (model_id),
    ADD CONSTRAINT uq_model_code UNIQUE (model_code),
    ADD CONSTRAINT ck_model_code CHECK (model_code ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
    ADD CONSTRAINT ck_model_developer CHECK (length(btrim(developer)) > 0),
    ADD CONSTRAINT ck_model_context CHECK (context_tokens > 0);

ALTER TABLE benchmark
    ADD CONSTRAINT pk_benchmark PRIMARY KEY (benchmark_id),
    ADD CONSTRAINT uq_benchmark_version UNIQUE (benchmark_code, version),
    ADD CONSTRAINT ck_benchmark_code CHECK (benchmark_code ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
    ADD CONSTRAINT ck_benchmark_category CHECK (category IN ('coding', 'reasoning', 'text')),
    ADD CONSTRAINT ck_benchmark_details CHECK (
        length(btrim(version)) > 0 AND length(btrim(protocol)) > 0 AND task_count > 0
    );

ALTER TABLE evaluation
    ADD CONSTRAINT pk_evaluation PRIMARY KEY (evaluation_id),
    ADD CONSTRAINT uq_evaluation_benchmark_model UNIQUE (benchmark_id, model_id),
    ADD CONSTRAINT ck_evaluation_score CHECK (score_pct BETWEEN 0 AND 100),
    ADD CONSTRAINT fk_evaluation_model FOREIGN KEY (model_id)
        REFERENCES model (model_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    ADD CONSTRAINT fk_evaluation_benchmark FOREIGN KEY (benchmark_id)
        REFERENCES benchmark (benchmark_id) ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE api_tariff
    ADD CONSTRAINT pk_api_tariff PRIMARY KEY (api_tariff_id),
    ADD CONSTRAINT ck_api_tariff_period CHECK (
        NOT isempty(valid_period) AND NOT lower_inf(valid_period)
        AND isfinite(lower(valid_period))
        AND (upper_inf(valid_period) OR isfinite(upper(valid_period)))
    ),
    ADD CONSTRAINT ck_api_tariff_price CHECK (
        input_usd >= 0 AND input_usd <> 'NaN'::numeric
        AND output_usd >= 0 AND output_usd <> 'NaN'::numeric
    ),
    ADD CONSTRAINT fk_api_tariff_model FOREIGN KEY (model_id)
        REFERENCES model (model_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    ADD CONSTRAINT ex_api_tariff_no_overlap
        EXCLUDE USING gist (model_id WITH =, valid_period WITH &&);
CREATE INDEX ix_model_release ON model (released_date DESC, model_id);
CREATE INDEX ix_benchmark_category ON benchmark (category, benchmark_code, version);
CREATE INDEX ix_evaluation_model ON evaluation (model_id, benchmark_id);
CREATE INDEX ix_api_tariff_history ON api_tariff (model_id, lower(valid_period) DESC);
