#!/bin/bash
set -euo pipefail
: "${DB_HOST:?}" "${DB_USER:?}" "${DB_PASS:?}" "${DB_NAME:?}"
PGPASSWORD="$DB_PASS" psql "host=$DB_HOST port=5432 dbname=$DB_NAME user=$DB_USER sslmode=require" -v ON_ERROR_STOP=1 -f "$1"
