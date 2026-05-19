# Ralph-Wikis — LLM Wiki (dispatcher)

This directory is a persistent LLM Wiki (Karpathy "LLM Wiki" pattern, modified).
This file is the **dispatcher** — it routes you; it is not the spec.

## Before doing anything

Read **`SCHEMA.md`**. It is the single source of truth for structure,
invariants, identity, frontmatter, and conventions. Rationale for every rule is
in `DECISIONS.md`.

## Pick a role

- **Ingest** a new/changed/retracted source → read `prompts/ingest.md` and
  follow it. Triggered by e.g. `ingest raw/<file>`.
- **Search / answer a question** from the wiki → read `prompts/search.md`.
  Read-only.
- **Audit / health-check** the wiki → read `prompts/lint.md`. Manual.

## Hard invariants (full list in SCHEMA.md §6)

- `raw/` is **immutable** — never edit, rename, or delete it. Retraction is a
  defined op (SCHEMA.md §9), not `rm`.
- **One writer:** only the ingest role writes wiki content. Search never
  mutates. Lint stays within its tiered boundary.
- **Append-never-destroy:** nothing is overwritten or deleted; superseded
  knowledge is marked and kept.
- **Surface, don't resolve:** contradictions are recorded, never silently
  adjudicated — the human rules on meaning.
- Every page/claim ID comes from `ralph newid`, minted once, never reused.

If a task seems to require violating an invariant, stop and tell the human.
