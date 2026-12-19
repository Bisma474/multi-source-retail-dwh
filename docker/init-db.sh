#!/bin/bash
set -e

SQLCMD="/opt/mssql-tools/bin/sqlcmd"
HOST="sqlserver"
USER="sa"
PASS="${MSSQL_SA_PASSWORD}"

echo "Waiting for SQL Server at $HOST..."
until $SQLCMD -S "$HOST" -U "$USER" -P "$PASS" -Q "SELECT 1" >/dev/null 2>&1; do
  sleep 2
done

echo "1/6 Creating Northwind_Source1 schema..."
$SQLCMD -S "$HOST" -U "$USER" -P "$PASS" -i /sql/01_sources/01_source1_schema.sql

echo "2/6 Seeding Northwind_Source1..."
$SQLCMD -S "$HOST" -U "$USER" -P "$PASS" -i /sql/01_sources/02_source1_seed.sql

echo "3/6 Creating Northwind_Source2 schema..."
$SQLCMD -S "$HOST" -U "$USER" -P "$PASS" -i /sql/01_sources/03_source2_schema.sql

echo "4/6 Seeding Northwind_Source2..."
$SQLCMD -S "$HOST" -U "$USER" -P "$PASS" -i /sql/01_sources/04_source2_seed.sql

echo "5/6 Creating DW_Northwind schema..."
$SQLCMD -S "$HOST" -U "$USER" -P "$PASS" -i /sql/02_warehouse/01_dw_northwind_schema.sql

echo "6/6 Loading DW_Northwind (Docker T-SQL ETL)..."
$SQLCMD -S "$HOST" -U "$USER" -P "$PASS" -i /sql/02_warehouse/02_etl_load_dw_docker.sql

echo "Database initialization complete."
