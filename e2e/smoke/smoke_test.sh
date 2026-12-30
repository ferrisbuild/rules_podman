#!/usr/bin/env bash
set -euo pipefail

PODMAN_BIN=$1
POSTGRES_RUN=$2
POSTGRES_STOP=$3
POSTGRES_LOGS=$4
POSTGRES_BASH=$5
KUBE_PLAY=$6
KUBE_DOWN=$7

for f in "$PODMAN_BIN" "$POSTGRES_RUN" "$POSTGRES_STOP" "$POSTGRES_LOGS" "$POSTGRES_BASH" "$KUBE_PLAY" "$KUBE_DOWN"; do
    if [[ ! -x "$f" ]]; then
        echo "FAIL: expected executable $f" >&2
        exit 1
    fi
done

grep -q "docker.io/library/postgres:16" "$POSTGRES_RUN"
grep -q "POSTGRES_DB=smoke" "$POSTGRES_RUN"
grep -q -- "-p 5432:5432" "$POSTGRES_RUN"
grep -q "stop 'postgres'" "$POSTGRES_STOP"
grep -q "logs 'postgres'" "$POSTGRES_LOGS"
grep -q "exec -it 'postgres' bash" "$POSTGRES_BASH"
grep -q "play kube" "$KUBE_PLAY"
grep -q "manifest.yaml" "$KUBE_PLAY"
grep -q -- "--down" "$KUBE_DOWN"

echo "PASS: rules_podman e2e smoke targets verified without live daemon"
