#!/usr/bin/env bash
# Idempotently install the daily backup job into the current user's crontab.
set -euo pipefail
APP_DIR="${APP_DIR:-/opt/app}"
LINE="0 3 * * * $APP_DIR/scripts/backup.sh >> $APP_DIR/backups/backup.log 2>&1"
mkdir -p "$APP_DIR/backups"
( crontab -l 2>/dev/null | grep -vF "$APP_DIR/scripts/backup.sh" || true; echo "$LINE" ) | crontab -
echo "cron installed: $LINE"
