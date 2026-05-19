# Ralph-Wikis — Design Decisions

An append-only record of the design decisions for this LLM Wiki. Each entry: the
ruling, why, and what was rejected. This is the seed for the `SCHEMA.md`
Decision Log. Append new entries; never silently edit a prior ruling — supersede
it with a new dated entry.

Pattern source: Andrej Karpathy's "LLM Wiki" idea file
(<https://gist.github.com/karpathy/442a6bf555914893e9891c11519de94f>),
implemented here with modifications.

---

## Q1 — Single wiki, single database
**Ruling.** One wiki, one qmd db. Not multiple wikis under this root.
**Why.** `ralph-wikis` is just the project name (the `ralph-VERB` repo naming
joke); the content is one coherent knowledge base. A single bounded domain keeps
re-ranking and contradiction-lint meaningful.
**Rejected.** One-db-per-sub-wiki (no sub-wikis exist).

## Q2 — Database location
**Ruling.** `./.qmd/index.sqlite`, gitignored, passed explicitly via
`--db ./.qmd/index.sqlite` in every qmd invocation.
**Why.** Derived, rebuildable, binary artifact — co-located with content,
hidden from the visible wiki structure, deterministic path for both agents,
never committed/diffed. Respects the "stay in root, relative paths" rule.
**Rejected.** Bare `./qmd.sqlite` cwd default (fragile — a subdir run silently
creates a second empty index); storing outside the tree.

## Q3 — Index sync timing
**Ruling.** `qmd` rescan runs as the final step of ingest, plus a manual
reindex command. No auto-rescan in the search path.
**Why.** Ingest is the only operation that mutates markdown, so it owns
sync. Search stays fast and strictly read-only. Hand-edits outside ingest are
reconciled by the manual reindex.
**Rejected.** Rescan at start of every search (latency, needless rescans);
freshness-guard fallback in search (user chose ingest + manual only).

## Q4 — qmd vendoring
**Ruling.** Gitignored `vendor/akhenakh/qmd`; a pinned setup script clones an
exact upstream commit, builds, installs to `~/.local/bin`.
**Why.** Keeps the repo small and pure (no foreign source tree, no submodule
mechanics); pinned SHA = reproducible; the script documents provenance.
**Rejected.** Git submodule (friction-prone); committed third-party source copy.

## Q5 — Search backend
**Ruling.** BM25-only now. Embeddings (`qmd embed`, switch `qmd search` →
`qmd query`) documented as a later additive upgrade requiring no schema change.
**Why.** Gist stages this; `principles` — pay complexity only when forced.
LLM-distilled pages + query-expansion recover most recall without a model
dependency. Upgrade is non-destructive.
**Rejected.** Embeddings from day one (model dependency, cold-start latency,
unjustified at early scale).

## Q6 — Schema / prompt file split
**Ruling.** `SCHEMA.md` (shared standing spec) + thin `prompts/ingest.md`,
`prompts/search.md`, `prompts/lint.md`; every prompt reads `SCHEMA.md` first.
**Why.** The schema is the prompt; duplicating it into each role file
guarantees drift. One source of truth, role-specific procedures referencing it.
Mirrors the existing skill/library pattern.
**Rejected.** Schema folded into each prompt (drift risk).

## Q7 — Lint role
**Ruling.** Add `prompts/lint.md` — manual, read-only by default, produces a
report + proposes fixes. Three roles total: ingest (write), search (read),
lint (audit).
**Why.** Contradictions are *marked* at ingest but need a *review* stage;
without lint the "surface, don't resolve" rule has no second half. Folding a
graph health-check into ingest violates bounded fan-out.
**Rejected.** Two prompts only (contradiction review becomes undefined ad-hoc
work).

## Q8 — Claim granularity
**Ruling.** Atomic claims — one verifiable assertion each, with source location
and an optional `context` field.
**Why.** Contradiction-lint and per-claim citations only function at the atomic
level. Heavier ingest is the intended cost ("compile expensive, queries cheap").
**Rejected.** Claim-clusters (lighter ingest, but weak/unreliable contradiction
detection and non-auditable citations).

## Q9 — Claim & page identity
**Ruling.** Every claim and every page gets an ID from the `ralph newid`
command, minted once at creation, never derived, never reused. Deleted claims
leave a dangling ID (lint-flagged); no renumbering.
**Why.** Globally unique, opaque, stable against reordering *and* content edits;
no per-source counter bookkeeping. One uniform identity scheme for everything
addressable.
**Rejected.** Sequential-per-source (reorder-fragile); content hash (changes on
typo fix, breaks inbound links).

## Q10 — Directory layout
**Ruling.**
```
CLAUDE.md  SCHEMA.md  log.jsonl
raw/        (immutable originals; incl. raw/.retracted/)
sources/    (LLM-written source pages)
concepts/  entities/  events/  synthesis/
prompts/   scripts/
vendor/    (gitignored)   .qmd/ (gitignored)
```
**Why.** `raw/` physically separate from `sources/` makes the
never-modify-raw invariant structurally obvious and lets qmd index only wiki
pages. Flat type-dirs keep wikilinks and qmd paths simple.
**Rejected.** Raw inlined into source pages; raw stored outside the tree.

## Q11 — qmd index scope
**Ruling.** Index `sources/ concepts/ entities/ events/ synthesis/`. Exclude
`raw/`, `prompts/`, `scripts/`, `vendor/`, `.qmd/`, `SCHEMA.md`, `CLAUDE.md`,
`log.jsonl`, and all `_index.md`.
**Why.** The collection should be exactly the retrievable knowledge surface;
raw noise and operational/structural files would dilute re-ranking.
**Rejected.** Indexing `raw/` as a fallback retrieval layer.

## Q12 — Synthesis-page promotion
**Ruling.** Human-triggered. Search *proposes*; the **ingest** agent writes the
synthesis page through the one audited write path. Search never mutates.
**Why.** Keeps the read/write boundary absolute, avoids Q&A sludge, routes every
write (including synthesis) through one disciplined procedure. One writer, ever.
**Rejected.** Auto-promotion (sludge); search writes its own pages (breaks
read-only boundary).

## Q13 — Contradiction storage
**Ruling.** Both — inline `status: contested` on the conflicting claims/pages,
*and* an append-only `contested.md` ledger (each entry its own `ralph newid`,
the two claim IDs, sources, status, and the human's ruling on resolution).
Losing claim becomes `superseded`, never deleted.
**Why.** Lint needs an O(1) worklist (ledger); search/readers need local signal
(inline); audit needs decision history (ledger). No single location serves all
three.
**Rejected.** Inline-only (no single view, full-crawl lint); ledger-only
(disputed pages don't signal in context).

## Q14 — Operation log format
**Ruling.** `log.jsonl` — JSONL, one object per line, closed `op` vocabulary,
required keys `ts`/`op`/`id`, op-specific keys (`hash`+`raw_path` on `INGEST`).
Append-only. Renamed from `log.md` (it is not markdown).
**Why.** Free-text summaries break positional parsing; JSON eliminates that bug
class, is extensible, fails loudly on malformation, and is `jq`-queryable. It's
machine plumbing (excluded from qmd/knowledge), so human scannability doesn't
matter.
**Rejected.** Positional `<ts> <OP> <id> <summary>` text (fragile field
splitting).

## Q15 — Index pages
**Ruling.** No global index. Generated `_index.md` in `concepts/`, `entities/`,
`events/` only — alphabetical by display title, one line per entry, Obsidian
`[[slug--id|Title]]` links, fully generated (rebuilt end-of-ingest and by
reindex), excluded from qmd. None for `sources/` or `synthesis/`.
**Why.** With readable filenames (Q16), Obsidian UI covers navigation and the
filesystem is the completeness oracle — a global index is redundant. A per-type
alphabetic landing page is the one thing neither provides; it also gives lint a
cheap per-dir completeness check.
**Rejected.** Global `index.md` (redundant against qmd + Obsidian UI +
filesystem + log); indices for sources/synthesis (not browsed / low cardinality).

## Q16 — Filenames & frontmatter
**Ruling.** Filename `<slug>--<ralph-id>.md`; wikilinks use the full name.
Shared frontmatter core: `id`, `type`, `title`, `created`, `updated`,
`status`. Per-type: source → `raw_path`, `raw_sha256`, `ingested_at`;
concept/entity/event → `sources[]`, `claims[]`; event → `occurred`;
synthesis → `derived_from[]`, `query`.
**Why.** Obsidian's flat namespace + opaque IDs are in tension; a compound name
is the only thing that is both stable/unique (ID) and human/BM25-searchable
(slug). Uniform core makes lint/search type-agnostic for common checks;
per-type fields carry only what an invariant or procedure needs. `event.occurred`
is what justifies events as a distinct type.
**Rejected.** Pure-ID filenames (unreadable, weak BM25); pure-slug (collisions,
fragile links).

## Q17 — Lint mutation boundary
**Ruling.** Three tiers. **Auto** (no ask): regenerate `_index.md`, repair a
wikilink whose target was renamed, add a missing reciprocal back-link.
**Propose, apply on explicit yes**: create an implied missing page, add
provably-correct missing `sources`/`claims` entries, open a `contested` entry.
**Report-only, never mutate**: resolving contradictions, judging
stale/superseded, merging pages. Discriminator: *lint may write only what is
mechanically derivable from existing accepted content; anything requiring a
judgment of truth or meaning is report-only.*
**Why.** An audit tool that silently rewrites knowledge is the worst failure
mode; the human rules on meaning (`principles` — fail loudly when uncertain).
**Rejected.** Strictly report-only (loses cheap safe derivable fixes like index
regen).

## Q18 — Schema decision log
**Ruling.** `SCHEMA.md` ends with an append-only Decision Log, seeded by
Q1–Q23 (this file). Changes append a superseding entry; never silent edit.
**Why.** The schema co-evolves and is the file most tempting to "improve"; the
rationale must live where the rule lives so no agent can read a rule without
seeing it was deliberate. Cheaper and drift-proof vs. a separate devlog.
**Rejected.** Rationale in a separate devlog entry (can drift from the spec).

## Q19 — Bounded fan-out
**Ruling.** Reconcile fan-out: **hop-0** (claim directly asserts about the
subject) → full reconcile. **hop-1** (linked from a hop-0 page, not directly
concerned) → add wikilink only. **hop-2+** → don't chase; emit a `LINT` todo.
Hard ceiling **N = 12** hop-0 pages; over it, write what's done and emit a
high-fan-out `LINT` todo for human-directed follow-up.
**Why.** "Directly asserts about" is mechanically decidable from an atomic
claim's subject (the reason Q8 chose atomic). The ceiling makes worst-case
ingest cost bounded and terminating; deep restructuring routes to the human.
**Rejected.** No ceiling / unbounded crawl; depth-based instead of count-based.

## Q20 — Ingest interactivity
**Ruling.** One pre-extraction checkpoint: ingest reads raw, presents proposed
atomic claims + intended hop-0 pages as plain conversational output, and stops.
On human go-ahead it runs steps 4–7 autonomously, no further pausing. (No
`AskUserQuestion` — forbidden in this project; checkpoint is a conversational
turn.) Degrades cleanly to batch.
**Why.** Human leverage is on *what is extracted and where it lands* (meaning);
post-checkpoint bookkeeping is mechanical and bounded (Q19), so further pauses
add only friction.
**Rejected.** Fully autonomous (no extraction review); fully interactive (pause
each reconcile).

## Q21 — Re-ingest on changed hash
**Ruling.** Guard logic: hash match → skip (idempotent); path match + hash
differ → **supersede**; neither → fresh ingest. Supersede = old source page
`status: superseded` (kept), new page with fresh `ralph newid` + new hash,
reconcile against the delta, `SUPERSEDE` op logged old→new.
**Why.** Only option consistent with all invariants — claim IDs stay stable,
prior knowledge auditable not lost, lint can later flag stale citations.
**Rejected.** Skip-on-path (misses updates); in-place overwrite (destroys
extraction, breaks cited claim IDs).

## Q22 — Bootstrap / dispatch
**Ruling.** Root `CLAUDE.md` = auto-loaded dispatcher, distinct from `SCHEMA.md`
and the prompts: states this is an LLM Wiki, points at `SCHEMA.md` and the three
role prompts, restates hard invariants (raw/ immutable, write only via rules).
**Why.** Separates routing (auto-loaded) / spec / role procedures / content.
Makes terse triggers ("ingest <path>") work because dispatcher+schema are
already in context. Matches the skill/library mental model; self-bootstrapping
per the gist's "idea file" premise.
**Rejected.** `SCHEMA.md` *is* `CLAUDE.md` (conflates routing with spec).

## Q23 — Raw source removal
**Ruling.** No raw deletes by any agent. Retraction is a human-requested,
ingest-handled op: source page `status: retracted` (kept), claims tombstoned,
`RETRACT` logged, raw moved to `raw/.retracted/` (not unlinked — preserves hash
history). Any knowledge page left with zero active sources → `status: orphaned`,
emitted as a Tier-3 report-only lint item; the human resolves (re-source or
delete the page). Never auto-deleted.
**Why.** Keeps every invariant intact under removal; zero-source goes from
"impossible" to "possible-but-flagged-and-human-resolved"; audit chain survives.
Ambiguous knowledge-loss fails loudly to the human (`principles`).
**Rejected.** Hard-block retraction until re-sourced; silent cascade delete.

## Q24 — `_index.md` is indexed by qmd (build-time constraint)
**Ruling.** `qmd add` recursively indexes all `.md` in a directory and has no
exclude-mask support, so `concepts/_index.md`, `entities/_index.md`, and
`events/_index.md` are unavoidably in the qmd collection, partially relaxing
Q11/Q15's "exclude `_index.md` from qmd". Accepted as-is; documented, not worked
around.
**Why.** The alternatives are worse: renaming them non-`.md` breaks Obsidian
linking/rendering (violates Q15's intent); relocating them outside the type
dirs contradicts Q15's co-location ruling. The cost is negligible — `_index`
files are short `[[link|title]]` lists; a BM25 hit on one is low-signal and
search already does query-expansion and reads candidate pages.
**Rejected.** Non-`.md` rename; relocation outside the tree; patching qmd to
add exclude masks (out of scope, breaks the pinned-commit reproducibility).
**Discovered.** 2026-05-18, during build-out, from akhenakh/qmd CLI behavior.

## Q26 — qmd is an external prerequisite (supersedes Q4)
**Ruling.** `qmd` is installed by the human out-of-tree (e.g.
`~/projects/git/akhenakh/qmd`) and expected on `PATH`. This repo no longer
vendors, pins, clones, or builds it. `vendor/` is removed from the layout and
from `.gitignore`. `scripts/setup-qmd.sh` is reduced to two steps: verify
`command -v qmd`, then initialize `./.qmd/index.sqlite` via `qmd add`. This
also implicitly updates the directory diagrams in §2 / Q10 (no `vendor/`) and
the exclude list in Q11 (no `vendor/` to exclude since it no longer exists).
**Why.** Building a Go CLI from source is not this project's concern.
Treating qmd as an installed tool (like `git` or `ralph`) keeps the wiki
focused on knowledge plumbing, removes a Go/C-compiler prerequisite from
contributors who only want to read or ingest, and eliminates a vendored tree
that was always gitignored anyway. Reproducibility of the search backend is
the upstream tool's problem, not the wiki's.
**Rejected.** Continuing to vendor + build (Q4 — added a build-time
dependency without commensurate benefit); a git submodule (the same friction
Q4 already rejected, with the new downside of pulling Go toolchain
requirements into the wiki's setup path).
**Supersedes.** Q4.

## Q25 — `raw/` holds the canonical ingestible artifact
**Ruling.** `raw/` stores the canonical artifact that ingest actually reads.
If a source needs conversion to be ingestible (web article → clipped markdown,
`.docx`/`.epub` → markdown, audio/video → transcript), the **converted file**
is what lands in `raw/`. That file is what gets hashed (`raw_sha256`, Q21) and
what claims cite by `location`. Pre-ingest conversion is the human's
responsibility; the pre-conversion original, if kept, lives outside the wiki
and is noted in the source page's provenance, not stored in `raw/`.
**Why.** `raw/` is not qmd-indexed (Q11), so format is constrained only by
"can the ingest agent read it to extract claims." Markdown/plain text is
preferred (clean extraction, diff-able, hash-stable); PDF and images are
directly ingestible; everything else converts first. Defining the converted
file as the artifact of record keeps the idempotency guard (Q21) and claim
`location` citations well-defined and format-agnostic.
**Rejected.** Storing un-ingestible originals in `raw/` (breaks the
"ingest can read it" premise and muddies what `raw_sha256`/`location` refer
to); auto-conversion inside ingest (conversion is lossy and source-specific —
a human curation decision, per the gist's division of labor).

---

## Closed operation vocabulary (for `log.jsonl`)

`INGEST` · `REINDEX` · `PROMOTE` · `LINT` · `CONTEST` · `RESOLVE` · `SCHEMA` ·
`SUPERSEDE` · `RETRACT`
