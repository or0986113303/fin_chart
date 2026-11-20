# Format Comparison: English Source Text

- Feature: `specs/002-english-source-text/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/language-check.md`, `quickstart.md` (`tasks.md` not yet generated)
- Legacy document: `legacy-design.md`
- Transition feature: 1 of 3 (Constitution "Transition Period")
- Date: 2026-11-20, before `/speckit-tasks`; the "Actual" column and the final verdict are filled in after implementation.

## Method

1. Map the legacy template sections to the Spec Kit documents.
2. Trace every spec requirement (FR, SC, user story scenario, edge case) to where each format covers it.
3. List every design decision an implementer needs and check which format makes it.
4. Fact-check every number and claim against the repository (`git grep` on `develop` `9484f02`).
5. Predict the implementation scope from each format separately.

Caveat: one author wrote both, `plan.md` first. The legacy document was derived from the spec and its
own template questions, but it is not fully independent, so differences understate the real gap.

## 1. Structure mapping

| Legacy section | Spec Kit counterpart | Observation |
| --- | --- | --- |
| Background and Goals | `spec.md` user stories (why this priority), `plan.md` Summary | Spec Kit splits "why" (spec) from "what we build" (plan) |
| Requirements and Constraints | `spec.md` FR / SC / edge cases / assumptions, `plan.md` Technical Context | Spec Kit numbers requirements and makes them measurable; legacy is a short list |
| Options | `research.md` Decisions 1–6 (decision, rationale, alternatives) | Spec Kit has more decisions, each with rejected alternatives; legacy has two tables |
| Design: component diagram | `plan.md` Project Structure (text tree), Design Delta table | No diagram in Spec Kit |
| Design: flow diagram | `contracts/language-check.md` (prose + exit code table) | Legacy flow is closer to the algorithm |
| Design: class diagram | none | N/A for this feature in both |
| Data and persistence | `data-model.md` (entry fields, validation, lifecycle state diagram) | Spec Kit far more detailed |
| Impact on Existing Code | `plan.md` Design Delta + Source Code tree | Spec Kit names files; legacy counts them |
| Test Plan | `research.md` Decision 4, `quickstart.md` | Spec Kit verification is runnable commands |
| — | `plan.md` Constitution Check | No legacy counterpart |
| — | `contracts/` | No legacy counterpart |
| — | `checklists/requirements.md` | No legacy counterpart |
| Decision Log | none until implementation | Both empty for now |

## 2. Requirement traceability

"Explicit" = the design document addresses it directly; "ID" = it cites the requirement ID.

| Requirement | Spec Kit design docs | Legacy | Note |
| --- | --- | --- | --- |
| FR-001 comments | explicit (research inventory, plan tree) | explicit | |
| FR-002 test names | explicit | explicit | |
| FR-003 developer messages | explicit (inventory row, `throwsArgumentError` evidence) | explicit | Spec Kit shows why the messages are safe to change |
| FR-004 UI text unchanged | explicit + verification (quickstart 5) | constraint only, no verification | |
| FR-005 scan lib/ and test/ | explicit (contract scope) | explicit | |
| FR-006 tolerate only inventory | explicit, ID (research D1) | explicit (A1 rejected for this reason) | |
| FR-007 only shrinks, removable | explicit, ID (research D2, data-model lifecycle) | explicit (A2 note, open item) | |
| FR-008 behavior unchanged | explicit (Technical Context, Constitution Check) | explicit (non-functional, test plan) | |
| FR-009 terminology | explicit (research D6 glossary) | **missing** | |
| FR-010 guidance update | explicit (plan tree: `CLAUDE.md`) | explicit (impact) | |
| SC-001 zero CJK in comments etc. | quickstart 2 | **missing** | |
| SC-002 117 tests, English names | quickstart 1, 4 | implicit (test plan) | |
| SC-003 byte-identical UI text | quickstart 5, ID | **missing** | |
| SC-004 guard fails / passes | research D4, quickstart 6, ID | explicit (test plan) | |
| SC-005 reviewable inventory | research D1, quickstart 3, ID | explicit (manual review) | |
| US3 scenario 2 (comment next to UI text) | research D4 test case | explicit (test plan) | |
| US3 scenario 3 (new UI string) | research D4 test case | implicit | |
| Edge: comment quotes UI text | **not carried into the design** | **missing** | Translation rule exists only in `spec.md` |
| Edge: full-width punctuation in comments | **not carried into the design** | **missing** | same |
| Edge: test name describes a Chinese label | not carried | missing | same |
| Edge: assertions matching UI text tolerated | explicit (inventory row) | explicit (component, test plan) | |

Coverage: Spec Kit design documents 18 of 21 items explicit (3 edge-case translation rules left only in
the spec); legacy 14 of 21 (7 missing or implicit only). Requirement IDs are cited sparsely in both
(plan cites 2, research 4, quickstart 5, data-model 0, legacy 1); full traceability is expected from `tasks.md`.

## 3. Decision coverage

| # | Decision an implementer needs | Spec Kit | Legacy |
| --- | --- | --- | --- |
| 1 | What to do with UI text now | taken as given by the spec (no alternatives) | **3 options compared** (keep / constants file / translate now) |
| 2 | Tolerance granularity | 4 alternatives (file, marker, string literal, line number) | 3 alternatives (file, line list, marker) |
| 3 | Match key: content vs. line number | explicit (D1) | implicit ("path + line text") |
| 4 | Stale entries fail | yes (D2) | yes |
| 5 | Malformed entries fail | data-model, contract; **missing in D4 test list** (fixed after comparison) | yes (test plan) |
| 6 | Duplicate lines → one entry | yes (data-model) | **missing** |
| 7 | Allow list file excluded from its own scan | yes (D3) | **missing** — the check would flag the list itself |
| 8 | Missing allow list file behavior | yes (contract) | missing |
| 9 | Adding new entries needs approval | yes (data-model lifecycle) | missing |
| 10 | Guard test approach | throwaway repos, no new dependency | same |
| 11 | CJK fixtures generated at run time | yes (plan Structure Decision) | **missing** — the test script would contain CJK and fail the check it tests |
| 12 | Output format, exit codes, log file | yes (contract) | partial (exit 0/1 in flow) |
| 13 | `check.sh` integration and summary line | yes (contract) | component arrow only |
| 14 | Translation method and order | yes (D5) | yes (flow) |
| 15 | Terminology (period vs. interval) | yes (D6) | missing |
| 16 | Conflict with the 001 design | yes (Design Delta) | missing |
| 17 | Performance budget | yes (< 5 s) | missing |

Spec Kit makes 16 of 17 decisions (all except re-examining #1); legacy makes 9 (#1–5, #10, #14 and
partially #12, #13). Two legacy gaps (#7, #11) would have made the first `scripts/check.sh` run fail.

## 4. Fact check

| Claim | Where | Repository | Result |
| --- | --- | --- | --- |
| 81 tolerated lines | research, plan, quickstart | 81 lines | correct |
| "81 entries" in the allow list | research D1, plan Summary / tree, quickstart 2 | 78 distinct (path, line) pairs; 3 lines repeat in the same file | **wrong in Spec Kit** — entries = 78 (fixed); legacy says "about 80", vague but not wrong |
| 44 comment lines in 12 files | research | 44 / 12 | correct |
| 18 files (14 lib, 4 test) | plan | 18 (14 / 4) | correct |
| 10 other `lib/` files with comments | plan Design Delta | 10 | correct (an earlier draft said 11, fixed while writing) |
| Translation step "state" | research D5, legacy flow | `lib/state/` has no CJK | **wrong in both** (harmless empty step; fixed in research) |
| No mixed lines, no multi-line test names | research | none found | correct |
| `ArgumentError` text never asserted | research | tests use `throwsArgumentError` only | correct |

Count drift: inventory numbers are repeated in 5 documents (spec, research, plan, quickstart, legacy).
Two counts had to be corrected while writing and one more was wrong here, all in Spec Kit documents,
because the same number lives in several files. The legacy document repeats numbers once.

## 5. Predicted implementation scope

| File / class | Spec Kit | Legacy | Actual |
| --- | --- | --- | --- |
| 11 `lib/` files with comments (named) | named one by one | counted, 1 named | yes, exactly these 11 (44 lines; 4 comments became two lines) |
| `ArgumentError` messages in `moving_average.dart` | yes | yes | yes, 2 lines |
| 4 test files | named | counted, 1 named | yes, exactly these 4 (29 names; 4 long names split into adjacent strings) |
| 3 UI-only files untouched in source | named | not stated | yes, untouched |
| `scripts/check_language.sh` | yes, with contract | yes | yes, rewritten (matching in embedded Python) |
| `scripts/check.sh` | yes | yes | yes, plus a log file `language-check-tests-latest.log` neither predicted |
| `scripts/language_allowlist.txt` | yes, 78 entries | yes, "about 80" | yes, 78 entries / 81 lines |
| `scripts/test_check_language.sh` | yes, 11 cases (8 before `/speckit-analyze`) | yes, 7 cases | yes, 11 cases |
| `CLAUDE.md` | yes | yes | yes, plus the roadmap line and Constitution III note neither named |
| `specs/001-spec-kit-integration/design.md` | yes | no | yes |
| `specs/README.md` | yes | no | yes |

Result: 20 files changed, all predicted by Spec Kit; legacy predicted 18 of 20 by count and named 2 of
them. No file changed that neither format predicted.

Implementation surprises neither format predicted:

- **T027 was stricter than planned**: all 11 cases failed against the old script, not only cases 1 and 8,
  because each case also asserts the reported line or message, which the old script never prints. The
  `/speckit-analyze` fix (I1) was correct but conservative.
- **Escape decoding in the authoring tool**: a Unicode escape for U+6E2C (backslash, `u`, four hex digits)
  written into a document was decoded to the CJK character itself, which failed the language check twice
  while writing the quickstart and once more in this very paragraph (caught by T042). Fixtures and the
  validation regex therefore build CJK characters from integer code points (`chr(0x6e2c)`). The plan's
  "generated at run time" decision anticipated the need but not the cause.
- **CJK regex in Bash**: `grep -P` with code points above U+00FF depends on the locale, so the allow list
  matching and validation were written in embedded Python rather than Bash; the contract did not prescribe
  the language, so no document had to change.

## 6. Diagrams

| Format | Diagrams | Value for this feature |
| --- | --- | --- |
| Spec Kit | 1 (allow list lifecycle, state diagram) | shows the "only shrinks" rule clearly |
| Legacy | 3 (component, matching algorithm flow, translation order) | the matching flow is the most implementable description of the check in either format |

## 7. Effort and readability

| | Spec Kit | Legacy |
| --- | --- | --- |
| Documents / lines | 6 / 533 (spec 118, plan 136, research 114, data-model 55, quickstart 59, contract 51) | 1 / 141 |
| Places to read for the whole design | 6 files | 1 file |
| Runnable verification | yes (quickstart) | no |
| Requirement IDs | yes (spec), sparse in design | no |

### `/speckit-analyze` findings (2026-11-20) and whether the legacy document caught them

| ID | Severity | Finding | Legacy caught it? |
| --- | --- | --- | --- |
| C1 | HIGH | `Allow list entry.path` / `.content` rules not enforced by any validation row; no test case | no (no field rules at all) |
| I1 | MEDIUM | T027 predicted the wrong failing cases (old script scans the allow list) | not applicable (no "tests fail first" step) |
| U1 | MEDIUM | throwaway repos need a `.gitignore` for `.dev/`, or the check's own log is scanned | no |
| U2 | MEDIUM | duplicate entries had no validation result | no (uniqueness not mentioned) |
| E1 | MEDIUM | performance goal had no measuring task | not applicable (no performance goal) |
| G1 | MEDIUM | design confirmation not recorded in the plan | not applicable (no gate) |
| B1 | LOW | baseline: 81 lines or 78 entries | no |
| B2 | LOW | entry split at the first tab not stated | no |
| T1 | LOW | three names for the allow list | not applicable (one name) |

All nine were fixed in data-model.md, tasks.md, research.md, plan.md and the contract before
implementation. None was caught by the legacy document; four arise from Spec Kit-only content (tasks,
performance goal, gates, several documents naming the same thing), so they are partly a cost of the
larger format, but C1, U1 and U2 would have been bugs in either format.

## 8. Interim findings

1. **Spec Kit is more complete for implementation**: 16 of 17 decisions, 18 of 21 requirement items, a
   contract and runnable verification. The legacy document would have produced two failing first runs
   (#7, #11).
2. **Legacy found what Spec Kit missed**: the malformed-entry test case, and it questioned a spec
   assumption (#1) that Spec Kit took as given. Its algorithm flow diagram is clearer than the contract prose.
3. **Both missed**: the three edge-case translation rules (left only in `spec.md`), and both planned an
   empty "state" step. The legacy template has no place for edge cases; the Spec Kit plan template does
   not ask to carry spec edge cases into the design.
4. **Spec Kit risk**: repeated numbers across documents drift (3 corrections so far).

## 9. Actions taken before `/speckit-tasks`

- `research.md` D4: malformed-entry case added (from finding 2).
- `research.md` D1, `plan.md`, `quickstart.md`: "81 entries" corrected to "78 entries covering 81 lines".
- `research.md` D5: empty "state" step removed; translation rules from the spec edge cases added (finding 3).
- `legacy-design.md` left as written, so the comparison stays reproducible.
- Candidate template change for the end of the transition (not applied now): ask the plan template to
  carry spec edge cases into the design, and to state counts in one document only.

## Verdict

- **Which document predicted the implementation better**: Spec Kit. It named all 20 changed files, every
  decision the implementation needed except one, and its quickstart verified each success criterion with a
  command. Following the legacy document alone would have failed the first check run twice (allow list file
  not excluded; CJK in the test script) and missed two documentation updates.
- **What the legacy format caught that Spec Kit missed**: the malformed-entry test case (it became cases 7,
  9 and 10), and it was the only format to question the spec's premise about the UI text. Its matching-flow
  diagram described the algorithm more directly than the contract prose.
- **What neither caught**: the three edge-case translation rules (until the comparison), the empty
  "state" step, the 78-vs-81 entry count, and the validation gaps found by `/speckit-analyze` (C1, U1, U2).
  The comparison and `/speckit-analyze` found more defects than either design format on its own.
- **Cost**: Spec Kit 7 documents (774 lines with tasks) vs. legacy 1 document (141 lines); the
  repeated counts across Spec Kit documents caused 3 corrections.
- **Recommendation after feature 1 of 3**: keep both formats for `003-i18n-language-setting`, a UI feature
  where component and flow diagrams should matter more than here. Candidate plan template changes to decide
  at the end of the transition:
  1. carry the spec's edge cases into the design (both formats missed them);
  2. state inventory counts in one document and reference them elsewhere;
  3. for non-trivial algorithms, include a Mermaid flow diagram in the contract (the legacy format's
     strongest contribution here).
