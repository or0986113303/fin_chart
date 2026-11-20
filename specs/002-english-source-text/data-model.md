# Data Model: English Source Text

**Feature**: `002-english-source-text` | **Plan**: [plan.md](plan.md)

No app data changes: no stored settings keys, models or JSON formats are added or modified.
The only new data is the language check's allow list.

## Allow list entry

Terminology: the spec's "tolerated UI text inventory", the plan's and tasks' "allow list", and the file
`scripts/language_allowlist.txt` are the same thing; an "entry" is one line of that file.

Stored in `scripts/language_allowlist.txt`, one entry per line.

| Field | Type | Rule |
| --- | --- | --- |
| `path` | repository-relative path | Must be under `lib/` or `test/`; no tab characters |
| `content` | text | The source line with leading and trailing whitespace removed; contains at least one CJK character |

- Separator: the line is split at its **first** tab; everything before it is `path`, everything after it
  (including any further tabs) is `content`.
- Lines starting with `#` and blank lines are ignored.
- Uniqueness: the pair (`path`, `content`) appears at most once. Identical source lines in the same
  file (for example the same `expect` repeated) are covered by one entry.
- Order: sorted by `path`, then by first appearance in the file, so diffs stay readable.

### Validation (performed by `scripts/check_language.sh`)

| Situation | Result |
| --- | --- |
| A scanned line contains CJK and its (`path`, trimmed line) is an entry | Tolerated |
| A scanned line contains CJK and is not an entry | Failure: reported as `path:line:content` |
| An entry matches no line in the working tree | Failure: reported as a stale entry |
| A malformed entry: no tab, empty `path` or `content`, `path` not under `lib/` or `test/`, or `content` without a CJK character | Failure: reported with its line number in the allow list and the rule it breaks |
| A duplicate entry (same `path` and `content` as an earlier entry) | Failure: reported with both line numbers in the allow list |

Every rule in the field table and the separator / uniqueness rules above is enforced by one row of this
table. The order rule is a convention for readable diffs and is not validated.

### Lifecycle

```mermaid
stateDiagram-v2
  [*] --> Generated: 002 creates entries from the CJK lines left after translation
  Generated --> Reviewed: each entry confirmed as user-visible text
  Reviewed --> Removed: the text moves to localization files (003) or is deleted
  Removed --> [*]
  Reviewed --> Stale: source line changed or deleted without updating the list
  Stale --> Removed: check fails until the entry is deleted
```

The list never gains entries for new text: new user-visible strings are added to localization files
once 003 exists, and until then adding an entry requires the user's approval (Constitution III).

## Source text categories

| Category | Examples | Treatment in 002 |
| --- | --- | --- |
| Comment | `//`, `///`, block comments | Translated |
| Test name | `test(...)`, `testWidgets(...)`, `group(...)` descriptions | Translated |
| Developer-only message | `ArgumentError` messages | Translated |
| User-visible text | widget texts, tooltips, hints, model display labels, error messages shown on screen | Kept; one allow list entry per distinct line |
| User-visible assertion | `expect(find.text(...))` matching user-visible text | Kept; allow list entry |
