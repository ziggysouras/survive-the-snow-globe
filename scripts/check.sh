#!/usr/bin/env bash
# Runs every check. Same command locally and in CI.
set -euo pipefail
cd "$(dirname "$0")/.."
echo "== StyLua"; stylua --check src tests
echo "== Selene"; selene src
echo "== Rojo build"; rojo build default.project.json -o /tmp/snowglobe-check.rbxl >/dev/null && echo ok
echo "== Tests"; for t in tests/*.spec.luau; do echo "-- $t"; lune run "$t"; done
echo "All checks passed."
