#!/usr/bin/env bash
# Verify qmd is installed and initialize this wiki's collection.
# Idempotent: safe to re-run. qmd itself is an external prerequisite — see
# SCHEMA.md §12 / DECISIONS.md Q26. Install from https://github.com/akhenakh/qmd
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if ! command -v qmd >/dev/null; then
  echo "ERROR: 'qmd' not found on PATH." >&2
  echo "Install akhenakh/qmd first: https://github.com/akhenakh/qmd" >&2
  exit 1
fi

DB="$ROOT/.qmd/index.sqlite"
mkdir -p "$ROOT/.qmd"

# Register the wiki collection (knowledge dirs only — raw/ and operational
# files are excluded by not being added; see SCHEMA.md §12).
( cd "$ROOT" && qmd --db "./.qmd/index.sqlite" add \
    sources concepts entities events synthesis )

echo "qmd collection initialized at $DB"
echo "Done. Reindex anytime with scripts/reindex.sh"
