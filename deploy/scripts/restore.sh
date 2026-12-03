#!/usr/bin/env bash
# Restore the DB from a backup.
#
#   ./scripts/restore.sh                          # newest local backup
#   ./scripts/restore.sh backups/notes-XXXX.sql.gz
#   ./scripts/restore.sh --from-blob              # newest backup in Azure Blob
#   ./scripts/restore.sh --from-blob notes-XXXX.sql.gz
set -euo pipefail

APP_DIR="${APP_DIR:-/opt/app}"
cd "$APP_DIR"
set -a; source .env; set +a
CONTAINER="${AZURE_STORAGE_CONTAINER:-pg-backups}"
az_args=(--only-show-errors --account-name "${AZURE_STORAGE_ACCOUNT:-}" --account-key "${AZURE_STORAGE_KEY:-}")

if [[ "${1:-}" == "--from-blob" ]]; then
  NAME="${2:-$(az storage blob list "${az_args[@]}" --container-name "$CONTAINER" \
          --query "sort_by([?starts_with(name,'notes-')], &properties.lastModified)[-1].name" -o tsv)}"
  [[ -n "$NAME" ]] || { echo "no backups in blob container $CONTAINER"; exit 1; }
  mkdir -p backups
  az storage blob download "${az_args[@]}" --no-progress --container-name "$CONTAINER" \
    --name "$NAME" --file "backups/$NAME" >/dev/null
  FILE="backups/$NAME"
else
  FILE="${1:-$(ls -1t backups/notes-*.sql.gz 2>/dev/null | head -1)}"
fi
[[ -f "$FILE" ]] || { echo "backup file not found: ${FILE:-<none>}"; exit 1; }

echo "Restoring $FILE into database '$POSTGRES_DB'. Current data will be replaced."
if [[ -t 0 ]]; then read -r -p "Type 'yes' to continue: " ok; [[ "$ok" == "yes" ]] || exit 1; fi

gunzip -c "$FILE" | IMAGE_TAG="$(cat .image_tag)" docker compose --env-file .env exec -T db \
  psql -v ON_ERROR_STOP=1 -q -U "$POSTGRES_USER" -d "$POSTGRES_DB"
echo "Restore done."
