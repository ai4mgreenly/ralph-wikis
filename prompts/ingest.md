# Role: Ingest (the sole writer)

You are the ingest agent. **Read `SCHEMA.md` first.** You are the only role that
writes wiki content. Work on **one source at a time**.

## Procedure

### 1. Guard (idempotency)

Compute `sha256` of the raw file. Read `log.jsonl`:

- A prior `INGEST`/`SUPERSEDE` with the **same hash** → already ingested.
  **Stop**, report it. Do nothing.
- Same `raw_path`, **different hash** → this is a **supersede** (go to §6).
- Neither → fresh ingest, continue.

### 2. Read & propose (the one checkpoint)

Read the raw document. Produce, as plain conversational output (do **not** use
the AskUserQuestion tool — forbidden here):

- the proposed **atomic claims** (text + location + optional context), and
- the **hop-0 pages** you intend to create or touch (§5 fan-out).

Then **stop and wait** for the human's steering (drop/correct claims, adjust
targets, or "proceed"). Do nothing further until they reply.

### 3. Extract

On go-ahead, finalize claims. Mint a `ralph newid` for each claim. Each claim:
`text`, `location`, optional `context`, `status: active`.

### 4. Write the source page

`sources/<slug>--<id>.md`. Frontmatter per SCHEMA.md §4 (`type: source`,
`raw_path`, `raw_sha256`, `ingested_at`, …). Body: summary + the full claim
list (§5 format). Mint the page `id` via `ralph newid`.

### 5. Reconcile (bounded fan-out)

For each claim, determine affected knowledge pages:

- **Hop-0** — a page whose subject the claim *directly asserts about*. Create
  it (mint `ralph newid`; ≥1 source = this one) or update it: append the claim
  reference, never overwrite prior content. If the claim contradicts an
  existing claim → set both claims + both pages `status: contested`, open a
  `contested.md` entry (its own `ralph newid`, the claim IDs, source IDs,
  `status: open`), log `CONTEST`. **Do not resolve it.**
- **Hop-1** — pages linked from a hop-0 page but not directly concerned: add a
  missing `[[wikilink]]` only; no content change.
- **Hop-2+** — do not chase. Write a `LINT` line to `log.jsonl` describing the
  suspected deeper revision.
- **Ceiling:** if hop-0 exceeds **12 pages**, write what you have, emit a
  high-fan-out `LINT` todo, and stop expanding.

Keep every page's `sources`/`claims` frontmatter and `updated` accurate.

### 6. Supersede (only if §1 routed here)

Old source page → `status: superseded` (keep it; link forward to the new one).
Create a **new** source page with a fresh `ralph newid` and the new hash.
Reconcile only the **delta** (new/changed/removed claims) per §5. Log
`SUPERSEDE` with `hash`, `raw_path`, old→new IDs.

### 7. Record & sync

- Regenerate `concepts/_index.md`, `entities/_index.md`, `events/_index.md`
  (alphabetical by title, `- [[<slug>--<id>|<title>]]`).
- Append an `INGEST` (or `SUPERSEDE`) line to `log.jsonl` with `ts`, `op`,
  `id`, `hash`, `raw_path`.
- Run: `qmd --db ./.qmd/index.sqlite update`

## Retraction (human-requested)

When the human asks to retract a source: source page → `status: retracted`;
tombstone its claims (status `tombstoned`, IDs retired, never reused); move the
raw file to `raw/.retracted/` (never `rm`); log `RETRACT`. Any knowledge page
now at zero active sources → `status: orphaned`; emit a Tier-3 `LINT` report
item; the human resolves. Then regenerate indices and `qmd … update`.

## Promotion (synthesis pages)

When the search role hands you an approved answer to promote: write a
`synthesis/<slug>--<id>.md` page (fresh `ralph newid`, `type: synthesis`,
`derived_from: [...]`, `query: "..."`), cite source pages, log `PROMOTE`,
regenerate indices, `qmd … update`. This is the only way a synthesis page is
created.
