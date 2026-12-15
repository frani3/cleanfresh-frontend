-- Crea las 5 bases de Clean&Fresh (orders, catalog, notificaciones, reportes y auditoria; EP5, Specs 044 y 047): una base y un usuario por servicio.
-- Se puede repetir sin efectos. Lo ejecuta rds-crear-bases.sh con el usuario maestro de la RDS; pasa las claves como variables de psql:
--   psql -v ord_pass=... -v cat_pass=... -v not_pass=... -v rep_pass=... -v aud_pass=... -f rds-crear-bases.sql
--
-- En RDS el usuario maestro no es superusuario: para CREATE DATABASE ... OWNER x tiene que ser miembro de x (GRANT x TO CURRENT_USER).
-- Cada base queda cerrada a los demás (REVOKE ... FROM PUBLIC): cada servicio solo ve la suya.

-- orders
SELECT format('CREATE ROLE orders_user LOGIN PASSWORD %L', :'ord_pass')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'orders_user') \gexec
GRANT orders_user TO CURRENT_USER;
SELECT 'CREATE DATABASE orders_db OWNER orders_user'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'orders_db') \gexec
REVOKE ALL ON DATABASE orders_db FROM PUBLIC;

-- catalog
SELECT format('CREATE ROLE catalog_user LOGIN PASSWORD %L', :'cat_pass')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'catalog_user') \gexec
GRANT catalog_user TO CURRENT_USER;
SELECT 'CREATE DATABASE catalog_db OWNER catalog_user'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'catalog_db') \gexec
REVOKE ALL ON DATABASE catalog_db FROM PUBLIC;

-- notificaciones
SELECT format('CREATE ROLE notificaciones_user LOGIN PASSWORD %L', :'not_pass')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'notificaciones_user') \gexec
GRANT notificaciones_user TO CURRENT_USER;
SELECT 'CREATE DATABASE notificaciones_db OWNER notificaciones_user'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'notificaciones_db') \gexec
REVOKE ALL ON DATABASE notificaciones_db FROM PUBLIC;

-- reportes
SELECT format('CREATE ROLE reportes_user LOGIN PASSWORD %L', :'rep_pass')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'reportes_user') \gexec
GRANT reportes_user TO CURRENT_USER;
SELECT 'CREATE DATABASE reportes_db OWNER reportes_user'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'reportes_db') \gexec
REVOKE ALL ON DATABASE reportes_db FROM PUBLIC;

-- auditoria
SELECT format('CREATE ROLE auditoria_user LOGIN PASSWORD %L', :'aud_pass')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'auditoria_user') \gexec
GRANT auditoria_user TO CURRENT_USER;
SELECT 'CREATE DATABASE auditoria_db OWNER auditoria_user'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'auditoria_db') \gexec
REVOKE ALL ON DATABASE auditoria_db FROM PUBLIC;

\echo 'Bases listas: orders_db, catalog_db, notificaciones_db, reportes_db y auditoria_db'
