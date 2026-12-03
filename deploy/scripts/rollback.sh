#!/usr/bin/env bash
# Manual rollback to an earlier image tag.
#
#   ./scripts/rollback.sh              # list recent deploys
#   ./scripts/rollback.sh sha-1a2b3c4  # roll back to this tag
#
# Reuses deploy.sh, so the target tag also has to pass the health check.
set -euo pipefail
APP_DIR="${APP_DIR:-/opt/app}"
cd "$APP_DIR"

if [[ $# -eq 0 ]]; then
  echo "running now:   $(cat .image_tag 2>/dev/null || echo '?')"
  echo "last good:     $(cat .last_good_tag 2>/dev/null || echo '?')"
  echo "recent deploys:"
  grep -E "deploy OK|rollback OK" deploy.log 2>/dev/null | tail -10 || echo "  (no history)"
  echo
  echo "usage: $0 <image-tag>"
  exit 0
fi

echo "$(date -u +%FT%TZ) manual rollback requested to $1" >> deploy.log
exec "$APP_DIR/scripts/deploy.sh" "$1"
