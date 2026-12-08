#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

# 1. Load .env from project root if present
if [ -f ".env" ]; then
  set -a
  # shellcheck disable=SC1091
  source ".env"
  set +a
fi

# Prefer podman if available, otherwise fall back to docker
if command -v podman >/dev/null 2>&1; then
  ENGINE="podman"
elif command -v docker >/dev/null 2>&1; then
  ENGINE="docker"
else
  echo "Error: neither podman nor docker is installed." >&2
  exit 1
fi

VARS='$USER_PASSWORD_HASH $SSH_PUBLIC_KEY $SDB_UUID $IONOS_API_TOKEN $TAILSCALE_AUTH_KEY $MARIADB_ROOT_PASSWORD $MARIADB_DATABASE $MARIADB_USER $MARIADB_PASSWORD $PLANE_SECRET_KEY $PLANE_DB_PASSWORD $PLANE_S3_ACCESS_KEY $PLANE_S3_SECRET_KEY $PLANE_ADMIN_EMAIL $PLANE_ADMIN_USER $PLANE_ADMIN_PASSWORD $KASM_VNC_PW'

shopt -s nullglob

# 2. Compile common/*.bu first so merged .ign files exist
for common_bu in common/*.bu; do
  common_ign="${common_bu%.bu}.ign"
  echo "Compiling shared $common_bu -> $common_ign"
  envsubst "$VARS" < "$common_bu" | "$ENGINE" run --rm -i \
    -v "$REPO_ROOT:/work:z" \
    --workdir /work \
    quay.io/coreos/butane:release \
    --pretty --strict --files-dir /work -o "$common_ign"
done

# 3. Compile and validate each host config
configs=(hosts/*/config.bu)

if [ "${#configs[@]}" -eq 0 ]; then
  echo "No hosts/*/config.bu files found." >&2
  exit 1
fi

for bu_file in "${configs[@]}"; do
  host_dir="$(dirname "$bu_file")"
  ign_file="$host_dir/config.ign"

  echo "Compiling $bu_file -> $ign_file"
  envsubst "$VARS" < "$bu_file" | "$ENGINE" run --rm -i \
    -v "$REPO_ROOT:/work:z" \
    --workdir /work \
    quay.io/coreos/butane:release \
    --pretty --strict --files-dir /work -o "$ign_file"

  echo "Validating $ign_file"
  "$ENGINE" run --rm -i \
    quay.io/coreos/ignition-validate:release \
    - < "$ign_file"
done
