#!/usr/bin/env bash
# Manual reindex (SCHEMA.md §12 — ingest also runs this as its final step).
# Rescans all configured collections; updates the FTS index.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

command -v qmd >/dev/null || { echo "ERROR: qmd not found on PATH — install from https://github.com/akhenakh/qmd, then run scripts/setup-qmd.sh." >&2; exit 1; }

cd "$ROOT"
qmd --db "./.qmd/index.sqlite" update
echo "Reindexed: $ROOT/.qmd/index.sqlite"
