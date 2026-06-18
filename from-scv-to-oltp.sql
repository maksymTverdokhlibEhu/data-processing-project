DROP TABLE IF EXISTS incidents; 
DROP TABLE IF EXISTS metrics_log;
DROP TABLE IF EXISTS server_apps;
DROP TABLE IF EXISTS applications;
DROP TABLE IF EXISTS servers;
DROP TABLE IF EXISTS dict_locations;
DROP TABLE IF EXISTS dict_frameworks;
DROP TABLE IF EXISTS dict_languages;





CREATE TABLE dict_languages (
    language_code VARCHAR(10) PRIMARY KEY,
    language_name VARCHAR(50) NOT NULL
);

CREATE TABLE dict_frameworks (
    framework_name VARCHAR(50) PRIMARY KEY,
    language_code VARCHAR(10) NOT NULL,
    FOREIGN KEY (language_code) REFERENCES dict_languages(language_code)
);

CREATE TABLE dict_locations (
    dc_location VARCHAR(50) PRIMARY KEY,
    country VARCHAR(50) NOT NULL
);

CREATE TABLE servers (
    server_name VARCHAR(50) PRIMARY KEY,
    dc_location VARCHAR(50) NOT NULL,
    os_type VARCHAR(50) NOT NULL,
    cpu_cores INT NOT NULL,
    ram_mb INT NOT NULL,
    FOREIGN KEY (dc_location) REFERENCES dict_locations(dc_location)
);

CREATE TABLE applications (
    app_code VARCHAR(50) PRIMARY KEY,
    app_name VARCHAR(100) NOT NULL,
    framework_name VARCHAR(50) NOT NULL,
    developer_team VARCHAR(50) NOT NULL,
    FOREIGN KEY (framework_name) REFERENCES dict_frameworks(framework_name)
);

CREATE TABLE server_apps (
    server_name VARCHAR(50),
    app_code VARCHAR(50),
    status VARCHAR(20) NOT NULL,
    PRIMARY KEY (server_name, app_code),
    FOREIGN KEY (server_name) REFERENCES servers(server_name),
    FOREIGN KEY (app_code) REFERENCES applications(app_code)
);

CREATE TABLE metrics_log (
    timestamp TIMESTAMP,
    app_code VARCHAR(50),
    server_name VARCHAR(50),
    cpu_usage_pct INT NOT NULL,
    ram_usage_mb INT NOT NULL,
    rps INT NOT NULL,
    response_time_ms INT NOT NULL,
    PRIMARY KEY (timestamp, app_code, server_name),
    FOREIGN KEY (server_name) REFERENCES servers(server_name),
    FOREIGN KEY (app_code) REFERENCES applications(app_code)
);

CREATE TABLE incidents (
    timestamp TIMESTAMP,
    app_code VARCHAR(50),
    server_name VARCHAR(50),
    error_code VARCHAR(100) NOT NULL,
    severity VARCHAR(20) NOT NULL,
    PRIMARY KEY (timestamp, app_code, server_name),
    FOREIGN KEY (server_name) REFERENCES servers(server_name),
    FOREIGN KEY (app_code) REFERENCES applications(app_code)
);





CREATE TEMP TABLE temp_servers (
    server_name VARCHAR(50),
    dc_location VARCHAR(50),
    os_type VARCHAR(50),
    cpu_cores INT,
    ram_mb INT
);

COPY temp_servers (server_name, dc_location, os_type, cpu_cores, ram_mb)
FROM 'C:/WEB/ehu/data-processing/course-project/servers.csv'
DELIMITER ',' CSV HEADER;

INSERT INTO dict_locations (dc_location, country)
SELECT DISTINCT 
    dc_location, 
    CASE 
        WHEN dc_location = 'Frankfurt' THEN 'Germany'
        WHEN dc_location = 'New York' THEN 'USA'
        WHEN dc_location = 'Warsaw' THEN 'Poland'
        ELSE 'Unknown'
    END
FROM temp_servers;

INSERT INTO servers (server_name, dc_location, os_type, cpu_cores, ram_mb)
SELECT server_name, dc_location, os_type, cpu_cores, ram_mb FROM temp_servers;
DROP TABLE temp_servers;





CREATE TEMP TABLE temp_apps (
    app_code VARCHAR(50),
    app_name VARCHAR(100),
    programming_language VARCHAR(50),
    framework VARCHAR(50),
    developer_team VARCHAR(50)
);

COPY temp_apps (app_code, app_name, programming_language, framework, developer_team)
FROM 'C:/WEB/ehu/data-processing/course-project/applications.csv'
DELIMITER ',' CSV HEADER;

INSERT INTO dict_languages (language_code, language_name)
SELECT DISTINCT UPPER(LEFT(programming_language, 10)), programming_language FROM temp_apps;

INSERT INTO dict_frameworks (framework_name, language_code)
SELECT DISTINCT framework, UPPER(LEFT(programming_language, 10)) FROM temp_apps;

INSERT INTO applications (app_code, app_name, framework_name, developer_team)
SELECT app_code, app_name, framework, developer_team FROM temp_apps;

DROP TABLE temp_apps;





CREATE TEMP TABLE temp_metrics_init (
    timestamp TIMESTAMP,
    app_code VARCHAR(50),
    server_name VARCHAR(50),
    cpu_usage_pct INT,
    ram_usage_mb INT,
    rps INT,
    response_time_ms INT
);

COPY temp_metrics_init (timestamp, app_code, server_name, cpu_usage_pct, ram_usage_mb, rps, response_time_ms)
FROM 'C:/WEB/ehu/data-processing/course-project/metrics_log.csv'
DELIMITER ',' CSV HEADER;

INSERT INTO server_apps (server_name, app_code, status)
SELECT DISTINCT server_name, app_code, 'Active' FROM temp_metrics_init;


INSERT INTO metrics_log (timestamp, app_code, server_name, cpu_usage_pct, ram_usage_mb, rps, response_time_ms)
SELECT timestamp, app_code, server_name, cpu_usage_pct, ram_usage_mb, rps, response_time_ms FROM temp_metrics_init;

DROP TABLE temp_metrics_init;





COPY incidents (timestamp, app_code, server_name, error_code, severity)
FROM 'C:/WEB/ehu/data-processing/course-project/incidents.csv'
DELIMITER ',' CSV HEADER;