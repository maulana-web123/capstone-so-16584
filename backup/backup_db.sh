#!/bin/bash
set -euo pipefail
umask 077
DB_NAME="db_16584"
BACKUP_DIR="/var/backups/db_16584"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
OUT_FILE="${BACKUP_DIR}/${DB_NAME}_${TIMESTAMP}.sql.gz"
TMP_FILE="${OUT_FILE}.tmp"

mkdir -p "$BACKUP_DIR"
trap 'rm -f "$TMP_FILE"' EXIT
mariadb-dump --single-transaction --routines --triggers "$DB_NAME" | gzip > "$TMP_FILE"
mv "$TMP_FILE" "$OUT_FILE"
find "$BACKUP_DIR" -name "${DB_NAME}_*.sql.gz" -mtime +7 -delete
echo "[$(date)] Backup berhasil: $OUT_FILE"
