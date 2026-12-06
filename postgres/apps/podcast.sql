SELECT 'CREATE ROLE podcast LOGIN' WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'podcast') \gexec
ALTER ROLE podcast PASSWORD :'pw' CONNECTION LIMIT 50;
SELECT 'CREATE DATABASE podcast OWNER podcast' WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'podcast') \gexec
