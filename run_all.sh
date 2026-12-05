#!/usr/bin/env bash
# Usage: ./run_all.sh <username>   (MySQL)
set -e
mysql -u "${1:-root}" -p < sql/01_schema.sql
mysql -u "${1:-root}" -p < sql/02_seed_data.sql
mysql -u "${1:-root}" -p < sql/03_analysis_queries.sql