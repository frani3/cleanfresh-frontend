#!/bin/bash
# Crea las 5 bases de la RDS: orders_db, catalog_db, notificaciones_db, reportes_db y auditoria_db (EP5, Specs 044 y 047). Repetible.
# Se ejecuta en la EC2 de los microservicios, que es la única con acceso a la RDS.
#
#   RDS_HOST=<endpoint-rds> RDS_MASTER_USER=postgres RDS_MASTER_PASSWORD=... \
#   ORDERS_DB_PASSWORD=... CATALOG_DB_PASSWORD=... NOTIFICACIONES_DB_PASSWORD=... \
#   REPORTES_DB_PASSWORD=... AUDITORIA_DB_PASSWORD=... ./rds-crear-bases.sh
#
# Las claves de los 5 usuarios son las mismas que van en el .env de EP2/despliegue. Nada se imprime ni se guarda.
set -eu
cd "$(dirname "$0")"
: "${RDS_HOST:?definir RDS_HOST (endpoint de la RDS)}"
: "${RDS_MASTER_USER:?definir RDS_MASTER_USER}"
: "${RDS_MASTER_PASSWORD:?definir RDS_MASTER_PASSWORD}"
: "${ORDERS_DB_PASSWORD:?definir ORDERS_DB_PASSWORD}"
: "${CATALOG_DB_PASSWORD:?definir CATALOG_DB_PASSWORD}"
: "${NOTIFICACIONES_DB_PASSWORD:?definir NOTIFICACIONES_DB_PASSWORD}"
: "${REPORTES_DB_PASSWORD:?definir REPORTES_DB_PASSWORD}"
: "${AUDITORIA_DB_PASSWORD:?definir AUDITORIA_DB_PASSWORD}"

VARS=(-v ON_ERROR_STOP=1
      -v ord_pass="$ORDERS_DB_PASSWORD" -v cat_pass="$CATALOG_DB_PASSWORD" -v not_pass="$NOTIFICACIONES_DB_PASSWORD"
      -v rep_pass="$REPORTES_DB_PASSWORD" -v aud_pass="$AUDITORIA_DB_PASSWORD")

# En local (pruebas) PSQL_CMD puede apuntar a otro cliente; por defecto, el cliente de la imagen postgres:16.
if [ -n "${PSQL_CMD:-}" ]; then
  $PSQL_CMD "${VARS[@]}" -f - < rds-crear-bases.sql
else
  docker run --rm -i -e PGPASSWORD="$RDS_MASTER_PASSWORD" postgres:16 \
    psql -h "$RDS_HOST" -U "$RDS_MASTER_USER" -d postgres "${VARS[@]}" -f - < rds-crear-bases.sql
fi
