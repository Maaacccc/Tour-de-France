
DROP TABLE IF EXISTS fact_results CASCADE;
DROP TABLE IF EXISTS dim_rider CASCADE;
DROP TABLE IF EXISTS dim_team CASCADE;
DROP TABLE IF EXISTS dim_stage CASCADE;
DROP TABLE IF EXISTS dim_date CASCADE;


CREATE TABLE dim_date (
    date_key        SERIAL PRIMARY KEY,
    full_date       DATE NOT NULL UNIQUE,
    year            INT NOT NULL,
    month           INT NOT NULL,
    day             INT NOT NULL,
    day_of_week     TEXT NOT NULL
);

CREATE TABLE dim_team (
    team_key        SERIAL PRIMARY KEY,
    team_name       TEXT NOT NULL UNIQUE,
    country_name    TEXT
);

CREATE TABLE dim_rider (
    rider_key       SERIAL PRIMARY KEY,
    bib             INT NOT NULL UNIQUE,
    rider_name      TEXT NOT NULL,
    dob             DATE,
    team_name       TEXT, -- Denormalized for easy filtering
    country_name    TEXT  -- Denormalized for easy filtering
);

CREATE TABLE dim_stage (
    stage_key       SERIAL PRIMARY KEY,
    stage_id        INT NOT NULL UNIQUE,
    stage_date      DATE NOT NULL,
    stage_type      TEXT NOT NULL,
    length_km       FLOAT NOT NULL,
    start_location  TEXT,
    end_location    TEXT
);

CREATE TABLE fact_results (
    result_id               SERIAL PRIMARY KEY,
    -- Foreign keys to dimensions
    rider_key               INT REFERENCES dim_rider(rider_key),
    team_key                INT REFERENCES dim_team(team_key),
    stage_key               INT REFERENCES dim_stage(stage_key),
    date_key                INT REFERENCES dim_date(date_key),
    -- Measures
    total_time_seconds      INT NOT NULL,
    bonus_seconds           INT NOT NULL,
    penalty_seconds         INT NOT NULL,
    adjusted_time_seconds   INT, -- Calculated for performance
    stage_rank              INT NOT NULL
);

INSERT INTO dim_date (full_date, year, month, day, day_of_week)
SELECT
    date AS full_date,
    EXTRACT(YEAR FROM date) AS year,
    EXTRACT(MONTH FROM date) AS month,
    EXTRACT(DAY FROM date) AS day,
    TO_CHAR(date, 'Day') AS day_of_week
FROM stage
GROUP BY date;

-- Populate dim_team by joining team and country
INSERT INTO dim_team (team_name, country_name)
SELECT
    t.t_name,
    c.c_name
FROM team t
LEFT JOIN country c ON t.t_ISO = c.ISO;

-- Populate dim_rider by joining rider, team, and country
INSERT INTO dim_rider (bib, rider_name, dob, team_name, country_name)
SELECT
    r.bib,
    r.r_name,
    r.dob,
    r.r_team,
    c.c_name
FROM rider r
LEFT JOIN country c ON r.r_ISO = c.ISO;

-- Populate dim_stage directly from the stage table
INSERT INTO dim_stage (stage_id, stage_date, stage_type, length_km, start_location, end_location)
SELECT
    stage_id,
    date,
    type,
    length,
    start_loc,
    end_loc
FROM stage;

-- Populate the central fact_results table
-- This query joins the transactional tables to look up the dimension surrogate keys
INSERT INTO fact_results (
    rider_key,
    team_key,
    stage_key,
    date_key,
    total_time_seconds,
    bonus_seconds,
    penalty_seconds,
    adjusted_time_seconds,
    stage_rank
)
SELECT
    dr.rider_key,
    dt.team_key,
    ds.stage_key,
    dd.date_key,
    res.total_time,
    res.bonus,
    res.penalty,
    (res.total_time - res.bonus + res.penalty) AS adjusted_time,
    res.rank
FROM results res
-- Join to find the dimension keys
JOIN dim_stage ds ON res.stage_id = ds.stage_id
JOIN dim_date dd ON ds.stage_date = dd.full_date
JOIN dim_rider dr ON res.bib = dr.bib
JOIN dim_team dt ON dr.team_name = dt.team_name;