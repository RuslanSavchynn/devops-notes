#!/usr/bin/env bash
# Deploy a given image tag with a health-gated automatic rollback.
#
#   ./scripts/deploy.sh sha-1a2b3c4
#
# State files in APP_DIR:
#   .image_tag       tag that is running now
#   .last_good_tag   last tag that passed the health check
#   deploy.log       history of deploys/rollbacks
set -euo pipefail

APP_DIR="${APP_DIR:-/opt/app}"
HEALTH_URL="${HEALTH_URL:-http://localhost/api/health}"
HEALTH_TIMEOUT="${HEALTH_TIMEOUT:-90}"   # seconds

cd "$APP_DIR"
NEW_TAG="${1:?usage: deploy.sh <image-tag>}"
PREV_TAG="$(cat .last_good_tag 2>/dev/null || true)"

log() { echo "$(date -u +%FT%TZ) $*" | tee -a deploy.log; }

compose() { IMAGE_TAG="$1" docker compose --env-file .env "${@:2}"; }

# Wait until /api/health answers 200 AND reports the expected version,
# so we never mistake the old container for the new one.
wait_healthy() {
  local tag="$1" deadline=$((SECONDS + HEALTH_TIMEOUT)) body
  while (( SECONDS < deadline )); do
    # No `curl | grep -q`: with pipefail, grep closing the pipe early can make
    # curl fail with SIGPIPE and turn a healthy release into a false rollback.
    body="$(curl -fsS --max-time 3 "$HEALTH_URL" 2>/dev/null || true)"
    if [[ "$body" == *"\"version\":\"$tag\""* ]]; then
      return 0
    fi
    sleep 3
  done
  return 1
}

switch_to() {
  local tag="$1"
  # A failed pull must not abort a rollback: older images are already cached locally.
  compose "$tag" pull --quiet backend frontend || log "pull failed for $tag, trying cached images"
  echo "$tag" > .image_tag
  # `up` exits non-zero when a dependency never becomes healthy (frontend waits
  # for a healthy backend). That is just a bad release: do not let `set -e` kill
  # the script before it can roll back; wait_healthy decides what happened.
  compose "$tag" up -d --remove-orphans || log "compose up reported an error for $tag"
}

log "deploy start: $NEW_TAG (previous good: ${PREV_TAG:-none})"
switch_to "$NEW_TAG"

if wait_healthy "$NEW_TAG"; then
  echo "$NEW_TAG" > .last_good_tag
  log "deploy OK: $NEW_TAG"
  docker image prune -f >/dev/null   # dangling layers only; tagged old releases stay for rollback
  exit 0
fi

log "deploy FAILED: $NEW_TAG did not become healthy in ${HEALTH_TIMEOUT}s"
compose "$NEW_TAG" logs --tail 50 backend || true

if [[ -z "$PREV_TAG" ]]; then
  log "no previous good tag, nothing to roll back to"
  exit 1
fi

log "rolling back to $PREV_TAG"
switch_to "$PREV_TAG"
if wait_healthy "$PREV_TAG"; then
  log "rollback OK: $PREV_TAG is serving"
else
  log "rollback FAILED: manual intervention needed"
fi
exit 1   # the pipeline must go red even when the rollback succeeded
