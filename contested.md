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
