#!/usr/bin/env bash
# Restore the wiki to a virgin state.
#
# WIPES (returns to a fresh-checkout baseline):
#   - sources/  concepts/  entities/  events/  synthesis/   (all *.md)
#       _index.md files are recreated with their stock header
#   - raw/      (all contents; .gitkeep + empty .retracted/ are recreated)
#   - log.jsonl                  (truncated to empty)
#   - contested.md               (restored to header-only template)
#   - .qmd/                      (index removed — rebuildable)
#
# LEAVES UNTOUCHED:
#   CLAUDE.md  SCHEMA.md  DECISIONS.md  AGENTS.md
#   prompts/   scripts/   .gitignore    .obsidian/   .git/
#
# Interactive: prints the plan and requires the user to type 'yes'.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

cat <<EOF
About to reset the wiki at:
  $ROOT

This will DELETE:
  - all *.md in sources/ concepts/ entities/ events/ synthesis/
  - all contents of raw/ (including raw/.retracted/)
  - .qmd/ (index database)

And RESET to baseline:
  - concepts/_index.md  entities/_index.md  events/_index.md
  - log.jsonl  (empty)
  - contested.md  (header only)
  - raw/.gitkeep  raw/.retracted/.gitkeep

Spec files (CLAUDE.md, SCHEMA.md, DECISIONS.md, AGENTS.md, prompts/, scripts/)
are NOT touched.

This is destructive and not reversible by the script.
EOF

read -r -p "Type 'yes' to proceed: " CONFIRM
if [ "$CONFIRM" != "yes" ]; then
  echo "Aborted."
  exit 1
fi

# --- wipe content directories -------------------------------------------------
for d in sources concepts entities events synthesis; do
  if [ -d "$d" ]; then
    find "$d" -mindepth 1 -maxdepth 1 -name '*.md' -delete
  else
    mkdir -p "$d"
  fi
done

# --- wipe raw/ ---------------------------------------------------------------
rm -rf raw
mkdir -p raw/.retracted
: > raw/.gitkeep
: > raw/.retracted/.gitkeep

# --- truncate / template the operational files -------------------------------
: > log.jsonl

cat > contested.md <<'EOF'
# Contested — contradiction ledger

Append-only. One entry per contradiction. Opened by the ingest role; resolved
only by a human ruling (recorded as a `RESOLVE` op via ingest). See SCHEMA.md §8.

Entry format:

```
## <ralph-newid>   status: open|resolved
- claims:  [<claim-id>, <claim-id>, …]
- sources: [<source-id>, <source-id>, …]
- opened:  <ISO-8601>
- ruling:  <human decision + reasoning>      # only when resolved
- resolved: <ISO-8601>                        # only when resolved
```

---

<!-- entries appended below -->
EOF

# --- regenerate the _index.md headers ----------------------------------------
write_index() {
  local dir="$1" title="$2"
  cat > "$dir/_index.md" <<EOF
# $title — index

Generated alphabetically by the ingest role and scripts/reindex.sh. Do not hand-edit (SCHEMA.md §11).
EOF
}
write_index concepts Concepts
write_index entities Entities
write_index events Events

# --- drop the qmd index ------------------------------------------------------
rm -rf .qmd

echo
echo "Wiki reset complete."
echo "Next steps: re-add raw sources, then run scripts/setup-qmd.sh to reinitialize the index."
