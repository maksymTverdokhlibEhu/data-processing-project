SET client_encoding = 'UTF8';

CREATE EXTENSION IF NOT EXISTS postgres_fdw;

DROP SERVER IF EXISTS source_server CASCADE;
CREATE SERVER source_server
FOREIGN DATA WRAPPER postgres_fdw
OPTIONS (host 'localhost', dbname 'course-project', port '5432');

DROP USER MAPPING IF EXISTS FOR CURRENT_USER SERVER source_server;
CREATE USER MAPPING FOR CURRENT_USER
SERVER source_server
OPTIONS (user 'postgres', password 'root');





IMPORT FOREIGN SCHEMA public
FROM SERVER source_server 
INTO public;





DROP TABLE IF EXISTS fact_incidents CASCADE;
DROP TABLE IF EXISTS fact_server_performance CASCADE;
DROP TABLE IF EXISTS bridge_server_apps CASCADE;
DROP TABLE IF EXISTS dim_applications_scd2 CASCADE;
DROP TABLE IF EXISTS dim_servers CASCADE;





CREATE TABLE dim_servers (
    server_name VARCHAR(50) PRIMARY KEY,
    dc_location VARCHAR(50) NOT NULL,
    dc_country VARCHAR(50) NOT NULL,
    os_type VARCHAR(50) NOT NULL,
    cpu_cores INT NOT NULL,
    ram_mb INT NOT NULL
);

CREATE TABLE dim_applications_scd2 (
    app_key SERIAL PRIMARY KEY,
    app_code VARCHAR(50) NOT NULL,
    valid_from TIMESTAMP NOT NULL,
    valid_to TIMESTAMP,
    is_current BOOLEAN NOT NULL,
    app_name VARCHAR(100) NOT NULL,
    programming_language VARCHAR(50) NOT NULL,
    framework VARCHAR(50) NOT NULL,
    developer_team VARCHAR(50) NOT NULL
);

CREATE TABLE bridge_server_apps (
    server_name VARCHAR(50),
    app_key INT,
    status VARCHAR(20) NOT NULL,
    PRIMARY KEY (server_name, app_key),
    FOREIGN KEY (server_name) REFERENCES dim_servers(server_name),
    FOREIGN KEY (app_key) REFERENCES dim_applications_scd2(app_key)
);

CREATE TABLE fact_server_performance (
    timestamp TIMESTAMP,
    server_name VARCHAR(50),
    app_key INT,
    cpu_usage_pct INT NOT NULL,
    ram_usage_mb INT NOT NULL,
    rps INT NOT NULL,
    response_time_ms INT NOT NULL,
    load_severity_index INT NOT NULL,
    PRIMARY KEY (timestamp, server_name, app_key),
    FOREIGN KEY (server_name) REFERENCES dim_servers(server_name),
    FOREIGN KEY (app_key) REFERENCES dim_applications_scd2(app_key)
);

CREATE TABLE fact_incidents (
    timestamp TIMESTAMP,
    server_name VARCHAR(50),
    app_key INT,
    error_code VARCHAR(100) NOT NULL,
    severity VARCHAR(20) NOT NULL,
    severity_weight INT NOT NULL,
    PRIMARY KEY (timestamp, server_name, app_key),
    FOREIGN KEY (server_name) REFERENCES dim_servers(server_name),
    FOREIGN KEY (app_key) REFERENCES dim_applications_scd2(app_key)
);





INSERT INTO dim_servers
SELECT 
    s.server_name, 
    s.dc_location, 
    l.country, 
    s.os_type, 
    s.cpu_cores, 
    s.ram_mb
FROM servers s
JOIN dict_locations l ON s.dc_location = l.dc_location;

INSERT INTO dim_applications_scd2 (app_code, valid_from, valid_to, is_current, app_name, programming_language, framework, developer_team)
SELECT 
    a.app_code,
    '2026-01-01 00:00:00'::TIMESTAMP as valid_from,
    NULL as valid_to,
    TRUE as is_current,
    a.app_name,
    l.language_name,
    f.framework_name,
    a.developer_team
FROM applications a
JOIN dict_frameworks f ON a.framework_name = f.framework_name
JOIN dict_languages l ON f.language_code = l.language_code;

INSERT INTO bridge_server_apps (server_name, app_key, status)
SELECT 
    sa.server_name, 
    dim_app.app_key,
    sa.status 
FROM server_apps sa
JOIN dim_applications_scd2 dim_app ON sa.app_code = dim_app.app_code AND dim_app.is_current = TRUE;

INSERT INTO fact_server_performance (timestamp, server_name, app_key, cpu_usage_pct, ram_usage_mb, rps, response_time_ms, load_severity_index)
SELECT 
    m.timestamp, 
    m.server_name, 
    dim_app.app_key,
    m.cpu_usage_pct, 
    m.ram_usage_mb, 
    m.rps, 
    m.response_time_ms,
    CASE 
        WHEN m.cpu_usage_pct > 85 OR m.response_time_ms > 500 THEN 3  
        WHEN m.cpu_usage_pct > 60 OR m.response_time_ms > 200 THEN 2  
        ELSE 1                                                        
    END as load_severity_index
FROM metrics_log m
JOIN dim_applications_scd2 dim_app ON m.app_code = dim_app.app_code AND dim_app.is_current = TRUE;

INSERT INTO fact_incidents (timestamp, server_name, app_key, error_code, severity, severity_weight)
SELECT 
    i.timestamp, 
    i.server_name, 
    dim_app.app_key,
    i.error_code, 
    i.severity,
    CASE 
        WHEN i.severity = 'Critical' THEN 3
        WHEN i.severity = 'Medium' THEN 2
        ELSE 1
    END as severity_weight
FROM incidents i
JOIN dim_applications_scd2 dim_app ON i.app_code = dim_app.app_code AND dim_app.is_current = TRUE;