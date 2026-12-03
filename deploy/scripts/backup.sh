#!/usr/bin/env bash
# Dump the Postgres DB, keep a local copy and upload it to Azure Blob Storage.
# Runs daily from cron (installed by install-cron.sh), can also be run by hand.
set -euo pipefail
umask 077   # dumps contain all user data: readable by the owner only

APP_DIR="${APP_DIR:-/opt/app}"
cd "$APP_DIR"
set -a; source .env; set +a

BACKUP_DIR="$APP_DIR/backups"
KEEP_DAYS="${BACKUP_KEEP_DAYS:-7}"
STAMP="$(date -u +%Y%m%d-%H%M%S)"
FILE="$BACKUP_DIR/notes-$STAMP.sql.gz"
mkdir -p "$BACKUP_DIR"

log() { echo "$(date -u +%FT%TZ) backup: $*"; }

# --clean --if-exists makes the dump self-contained: restoring it drops and
# recreates the objects, so restore.sh does not need to wipe the DB first.
IMAGE_TAG="$(cat .image_tag)" docker compose --env-file .env exec -T db \
  pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" --clean --if-exists --no-owner \
  | gzip > "$FILE.part"
mv "$FILE.part" "$FILE"      # only complete dumps get the final name
log "created $FILE ($(du -h "$FILE" | cut -f1))"

if [[ -n "${AZURE_STORAGE_ACCOUNT:-}" && -n "${AZURE_STORAGE_KEY:-}" ]] && command -v az >/dev/null; then
  az storage blob upload --only-show-errors --no-progress \
    --account-name "$AZURE_STORAGE_ACCOUNT" --account-key "$AZURE_STORAGE_KEY" \
    --container-name "${AZURE_STORAGE_CONTAINER:-pg-backups}" \
    --name "$(basename "$FILE")" --file "$FILE" --overwrite >/dev/null
  log "uploaded to blob ${AZURE_STORAGE_CONTAINER:-pg-backups}/$(basename "$FILE")"
else
  log "WARNING: Azure storage not configured or az CLI missing, local copy only"
fi

# Local rotation. Old blobs are removed by the storage lifecycle policy (Terraform).
find "$BACKUP_DIR" -name 'notes-*.sql.gz' -mtime +"$KEEP_DAYS" -print -delete
