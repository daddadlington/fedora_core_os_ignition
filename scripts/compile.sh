#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

# Prefer podman if available, otherwise fall back to docker
if command -v podman >/dev/null 2>&1; then
  ENGINE="podman"
elif command -v docker >/dev/null 2>&1; then
  ENGINE="docker"
else
  echo "Error: neither podman nor docker is installed." >&2
  exit 1
fi

shopt -s nullglob
configs=(hosts/*/config.bu)

if [ "${#configs[@]}" -eq 0 ]; then
  echo "No hosts/*/config.bu files found." >&2
  exit 1
fi

for bu_file in "${configs[@]}"; do
  host_dir="$(dirname "$bu_file")"
  ign_file="$host_dir/config.ign"

  echo "Compiling $bu_file -> $ign_file"
  "$ENGINE" run --rm -i \
    -v "$REPO_ROOT:/work:z" \
    --workdir /work \
    quay.io/coreos/butane:release \
    --pretty --strict "$bu_file" -o "$ign_file"

  echo "Validating $ign_file"
  "$ENGINE" run --rm -i \
    quay.io/coreos/ignition-validate:release \
    - < "$ign_file"
done