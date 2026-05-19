# SCHEMA — Ralph-Wikis LLM Wiki

The single source of truth for this wiki's structure, invariants, and
conventions. Every role prompt (`prompts/ingest.md`, `prompts/search.md`,
`prompts/lint.md`) reads this file first. The full rationale for every rule
here lives in `DECISIONS.md` (the append-only Decision Log — see end).

Pattern: Andrej Karpathy's "LLM Wiki" idea file, implemented with the
modifications recorded in `DECISIONS.md`.

---

## 1. What this is

A persistent, compounding knowledge base. Raw documents are *compiled* once into
atomic, cited, cross-linked markdown. Queries read the compiled wiki, not the
raw sources. Knowledge accumulates and reconciles instead of being re-derived
per question.

Three layers:

- **Raw sources** (`raw/`) — immutable inputs. Read, never modified.
- **The wiki** (`sources/ concepts/ entities/ events/ synthesis/`) — LLM-owned,
  human-read.
- **The spec** (this file + `CLAUDE.md` + `prompts/`) — human-owned, co-evolved.

## 2. Directory layout

```
CLAUDE.md          auto-loaded dispatcher
SCHEMA.md          this file
DECISIONS.md       append-only Decision Log
log.jsonl          append-only operation log
contested.md       append-only contradiction ledger
raw/               immutable canonical ingestible artifacts (§9)
  .retracted/      retracted originals (kept, out of qmd scope)
sources/           one source page per ingested raw document
concepts/          ideas/topics            + _index.md (generated)
entities/          people/orgs/tools       + _index.md (generated)
events/            things that happened    + _index.md (generated)
synthesis/         promoted query answers
prompts/           ingest.md  search.md  lint.md
scripts/           setup-qmd.sh  reindex.sh
.qmd/              (gitignored) index.sqlite
```

`raw/` is physically separate from `sources/` so the never-modify-raw
invariant is structurally obvious.

## 3. Identity

Every page and every claim has an ID minted by the `ralph newid` command
(e.g. `R-9MKK-F9D6`), **once at creation, never derived, never reused**. A
deleted/tombstoned claim's ID is retired, never recycled or renumbered.

- Page filename: `<slug>--<id>.md` (e.g.
  `retrieval-augmented-generation--R-9MKK-F9D6.md`).
- All inter-page links use Obsidian wikilink format, full filename, optionally
  with a display alias: `[[retrieval-augmented-generation--R-9MKK-F9D6|RAG]]`.
- A slug change is a defined rename op that rewrites inbound links; the `id`
  component never changes, so links never break.

## 4. Page types & frontmatter

Shared core (every page):

```yaml
id:       R-XXXX-XXXX        # ralph newid, immutable
type:     source|concept|entity|event|synthesis
title:    Human Readable Title
created:  2026-05-18T14:30:00
updated:  2026-05-18T14:30:00
status:   active|contested|superseded|retracted|orphaned
```

Per-type additions:

- **source**: `raw_path`, `raw_sha256`, `ingested_at`
- **concept | entity | event**: `sources: [id…]` (≥1), `claims: [id…]`
- **event** also: `occurred: <date the event happened>`
- **synthesis**: `derived_from: [id…]`, `query: "<the question>"`

## 5. Claims

The unit of knowledge is the **atomic claim**: one verifiable assertion. Claims
are recorded on the source page that produced them and referenced by ID from
concept/entity/event pages.

Claim record (on a source page):

```
- id: R-XXXX-XXXX
  text: <one verifiable assertion>
  location: <where in the raw doc — page/section/line/timestamp>
  context: <optional qualifying conditions>
  status: active|contested|superseded|tombstoned
```

## 6. Invariants (hard rules — never violated)

1. **Raw is immutable.** No agent edits, renames, or deletes anything in
   `raw/`. Retraction moves files to `raw/.retracted/` (§9).
2. **≥1 source.** A concept/entity/event page exists only as a side-effect of
   ingesting a source whose claims bear on it. Zero active sources →
   `status: orphaned`, never auto-deleted.
3. **Append-never-destroy.** Prior claims/pages are never overwritten or
   deleted. Superseded knowledge is marked, kept, and linked from its successor.
4. **Surface, don't resolve.** Contradictions are recorded (§8), never
   silently adjudicated. The human rules on meaning.
5. **One writer.** Only the ingest role writes wiki content. Search is
   read-only. Lint writes only within its tiered boundary (§ `prompts/lint.md`).
6. **Identity is permanent.** §3 — IDs minted once, never reused.

## 7. Status lifecycle

- `active` — current, citable.
- `contested` — in an open contradiction (§8); must not be cited as settled.
- `superseded` — replaced by a newer page/claim; kept for audit; links forward.
- `retracted` — source whose raw doc was retracted (§9).
- `orphaned` — knowledge page with zero active sources; awaits human resolution.

## 8. Contradiction handling

Recorded in **both** places:

- **Inline:** each conflicting claim and its page gets `status: contested` and
  a link to the ledger entry.
- **Ledger (`contested.md`):** append-only. Each entry has its own
  `ralph newid`, the two (or more) claim IDs, their source IDs, `status:
  open|resolved`, and — when resolved by the human — the ruling and reasoning.
  The losing claim becomes `superseded`, never deleted.

Ingest only *opens* entries. Resolution is a human decision recorded via the
lint role.

## 9. Lifecycle operations

**Raw artifact convention (Q25).** `raw/` holds the *canonical artifact ingest
actually reads*. Markdown/plain text preferred; PDF and images are directly
ingestible. Anything else (web articles, `.docx`/`.epub`, audio/video) is
converted by the human *before* ingest, and the **converted file** is what
lands in `raw/` — it is what `raw_sha256` hashes and what claim `location`s
cite. Pre-conversion originals, if kept, live outside the wiki and are noted in
the source page's provenance.

- **Ingest** — new raw doc → source page + reconcile (see `prompts/ingest.md`).
- **Supersede** — same path, different `raw_sha256`: old source page
  `status: superseded` (kept), new page with fresh ID + new hash, reconcile the
  delta, log `SUPERSEDE` (old→new).
- **Retract** — human-requested removal: source `status: retracted`, its claims
  tombstoned, raw moved to `raw/.retracted/` (never unlinked), log `RETRACT`.
  Knowledge pages left with zero active sources → `orphaned` + Tier-3 lint
  report; human resolves.

## 10. Operation log — `log.jsonl`

Append-only JSONL, one object per line. Required keys: `ts` (ISO-8601), `op`,
`id` (the relevant page/ledger ID). Op-specific keys as needed; `INGEST` and
`SUPERSEDE` lines carry `hash` and `raw_path`.

Closed `op` vocabulary:

```
INGEST  REINDEX  PROMOTE  LINT  CONTEST  RESOLVE  SCHEMA  SUPERSEDE  RETRACT
```

The ingest idempotency guard reads this file:
`hash` match → skip; `raw_path` match + `hash` differs → supersede;
neither → fresh ingest.

## 11. Generated indices

`concepts/_index.md`, `entities/_index.md`, `events/_index.md` only.
Each: alphabetical by `title`, one line per page,
`- [[<slug>--<id>|<title>]]`. Fully generated — rebuilt at the end of every
ingest and by `scripts/reindex.sh`. Never hand-edited; drift between an
`_index.md` and its directory is a lint error. No index for `sources/` or
`synthesis/`.

## 12. qmd integration

- Engine: `akhenakh/qmd` (MIT) — external prerequisite, expected on `PATH`.
  Install separately (see <https://github.com/akhenakh/qmd>); this repo no
  longer vendors or builds it. `scripts/setup-qmd.sh` verifies the binary and
  initializes the wiki's collection.
- DB: always `--db ./.qmd/index.sqlite` (gitignored). Never the bare default.
- Mode: **BM25 only** (`qmd search`). Embeddings are a documented later
  additive upgrade (`qmd embed`, switch to `qmd query`) requiring no schema
  change.
- Collection: `sources/ concepts/ entities/ events/ synthesis/`. `raw/` and all
  operational/structural files are excluded by not being added. `_index.md`
  files are unavoidably indexed (qmd has no exclude masks — see Decision Q24);
  their BM25 impact is negligible.
- Sync: `qmd update` runs as the final step of ingest, and on demand via
  `scripts/reindex.sh`. Search never triggers a rescan.

## 13. Roles

| Role   | Prompt              | Writes?                                   |
|--------|---------------------|-------------------------------------------|
| ingest | `prompts/ingest.md` | Yes — sole writer of wiki content         |
| search | `prompts/search.md` | No — read-only; proposes promotions       |
| lint   | `prompts/lint.md`   | Tiered (auto / propose / report-only)     |

---

## Decision Log

The append-only Decision Log is maintained in **`DECISIONS.md`** (canonical).
Every rule in this file traces to a numbered decision there. Changes append a
new dated, superseding entry — never a silent edit — consistent with the
append-never-destroy invariant.
