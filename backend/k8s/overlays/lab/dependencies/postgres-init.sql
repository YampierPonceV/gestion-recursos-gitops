\set ON_ERROR_STOP on
\getenv api_password INVENTORY_API_PASSWORD
\getenv migrate_password INVENTORY_MIGRATE_PASSWORD

CREATE ROLE inventory_api LOGIN PASSWORD :'api_password';
CREATE ROLE inventory_migrate LOGIN PASSWORD :'migrate_password';

REVOKE CONNECT, TEMPORARY ON DATABASE inventory_db FROM PUBLIC;
GRANT CONNECT ON DATABASE inventory_db TO inventory_api, inventory_migrate;

REVOKE CREATE ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO inventory_api;
GRANT USAGE, CREATE ON SCHEMA public TO inventory_migrate;
