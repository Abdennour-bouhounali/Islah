#!/usr/bin/env bash
# Seeds the FIRST ADMIN into the local Firebase emulators, as docs/first-admin.md
# describes, without the Emulator UI:
#   1. Auth emulator REST sign-up of <username>@islah.local
#   2. users/{uid} written through the Firestore emulator REST API with the
#      emulator's admin bypass (`Authorization: Bearer owner`), so the rules
#      (which only let an admin create users) do not block it.
#
# Emulator only. Never point this at a real project.
#
#   tool/seed_emulator.sh            # add the admin (idempotent)
#   tool/seed_emulator.sh --reset    # wipe ALL emulator Auth + Firestore data first
#
# Env: ADMIN_USERNAME (hamouda), ADMIN_PASSWORD (hamouda-123), ADMIN_NAME (Hamouda),
#      ADMIN_PHONE (0558471266), AUTH_EMULATOR (127.0.0.1:9099),
#      FIRESTORE_EMULATOR (127.0.0.1:8080), PROJECT_ID (demo-islah).
# Prints the admin uid on stdout.
set -euo pipefail

PROJECT_ID=${PROJECT_ID:-demo-islah}
AUTH=${AUTH_EMULATOR:-127.0.0.1:9099}
FS=${FIRESTORE_EMULATOR:-127.0.0.1:8080}
USERNAME=${ADMIN_USERNAME:-hamouda}
PASSWORD=${ADMIN_PASSWORD:-hamouda-123}
NAME=${ADMIN_NAME:-Hamouda}
PHONE=${ADMIN_PHONE:-0558471266}
EMAIL="$USERNAME@islah.local"

case "$PROJECT_ID" in
  demo-*) ;;
  *) echo "refusing: $PROJECT_ID is not a demo-* emulator project" >&2; exit 2 ;;
esac

if [[ "${1:-}" == "--reset" ]]; then
  curl -sSf -X DELETE "http://$FS/emulator/v1/projects/$PROJECT_ID/databases/(default)/documents" >/dev/null
  curl -sSf -X DELETE "http://$AUTH/emulator/v1/projects/$PROJECT_ID/accounts" >/dev/null
fi

body=$(jq -nc --arg e "$EMAIL" --arg p "$PASSWORD" '{email:$e,password:$p,returnSecureToken:true}')
idtk="http://$AUTH/identitytoolkit.googleapis.com/v1"
resp=$(curl -sS -H 'Content-Type: application/json' -d "$body" "$idtk/accounts:signUp?key=demo-api-key")
uid=$(jq -r '.localId // empty' <<<"$resp")
if [[ -z "$uid" ]]; then
  # Already exists (EMAIL_EXISTS): sign in to get the uid.
  resp=$(curl -sS -H 'Content-Type: application/json' -d "$body" "$idtk/accounts:signInWithPassword?key=demo-api-key")
  uid=$(jq -r '.localId // empty' <<<"$resp")
fi
if [[ -z "$uid" ]]; then
  echo "auth emulator sign-up failed: $resp" >&2
  exit 1
fi

now=$(date -u +%Y-%m-%dT%H:%M:%SZ)
doc=$(jq -nc --arg n "$NAME" --arg u "$USERNAME" --arg ph "$PHONE" --arg uid "$uid" --arg now "$now" '{fields:{
  displayName:{stringValue:$n}, username:{stringValue:$u}, phone:{stringValue:$ph},
  role:{stringValue:"admin"}, active:{booleanValue:true}, deleted:{booleanValue:false},
  lang:{stringValue:"ar"}, createdAt:{timestampValue:$now}, createdBy:{stringValue:$uid}}}')
curl -sSf -X PATCH -H 'Authorization: Bearer owner' -H 'Content-Type: application/json' -d "$doc" \
  "http://$FS/v1/projects/$PROJECT_ID/databases/(default)/documents/users/$uid" >/dev/null

echo "$uid"
