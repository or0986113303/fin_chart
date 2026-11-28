# Format Comparison: Reply-Language Hooks Let Japanese and Mostly English Text Through

- Feature: `specs/016-fix-reply-kana/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/verdict.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement`; the "Implementation Scope" actual column
> and the Verdict are filled in after implementation. Caveat: both were written by the same author in one session,
> the legacy one after the calibration, so they are not independent.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| FR-001 any kana → send back | found (D1, exact ranges) | found | Spec Kit names the code points |
| FR-002 Chinese and English unchanged | found (rule order, existing tests) | found | same |
| FR-003 all four guards | found (contract text table) | found (component diagram) | same |
| FR-004 / FR-009 cause named | found (exact texts per guard) | found ("cause named") | Spec Kit more precise |
| FR-006 / FR-007 escapes, language check untouched | found (D6) | found | same |
| FR-010 calibration mode | found after `/speckit-analyze` C1 (research D8) | missing | neither format planned a repeatable measurement at first |
| FR-008 mostly English rule | found (ratio 5, 3 of 64 words, calibrated) | found (shape only, "thresholds from data") | legacy leaves the numbers open |
| SC-006 0 false send-backs on transcripts | measured (counts in research) | planned | Spec Kit recorded the measurement |
| Japanese drift was in thinking blocks | found (calibration) | missing | found only by measuring |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Japanese signal | any kana letter, marks excluded | any kana letter | no | |
| Mostly English signal | ratio ≥ 5 and ≥ 3 function words, minimum letters | ratio and common English words | no | |
| Texts | English texts unchanged, causes prefixed / inserted | cause named | no | |
| Dependency | none | none (library rejected) | no | |

Alternatives considered: Spec Kit: 3 for D1–D2 each (with measurements) vs Legacy: 4 options (A–D, including per
sentence judging).

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `tool/reply_language.dart` (`ReplyReason`, `ReplyVerdict`, texts, manual output) | yes | yes | yes (plus `--calibrate`, `_toolTexts()`, `_questionText()` shared with the pre-tool hook) |
| `test/tool/reply_language_test.dart` | yes | yes | yes (8 groups added, 58 → 88 tests; 3 existing sample inputs given realistic Chinese, owner-approved) |
| `specs/architecture.md`, `CLAUDE.md`, `specs/README.md` | yes | yes | yes |

Diagrams: the legacy flow diagram shows the rule order in one picture; the Spec Kit contract adds the exact
conditions and texts.

## Effort

- Time or size of each format: Spec Kit about 280 lines (research 120 with the calibration, plan 130, contract 45,
  data model 15, quickstart 30); legacy about 130 lines.
- Issues found by `/speckit-analyze` (round 1, 2026-11-28: 1 CRITICAL, 2 MEDIUM, 2 LOW, all fixed) that the legacy
  document also / did not catch: C1 (SC-006 rested on a throwaway script outside the repository, against Constitution
  II; now the tested `--calibrate` mode, research D8): the legacy test plan has the same gap ("calibration on the local
  transcripts"). I1 (the drift was in thinking, the spec said messages) and I2 (FR-008 did not name the function-word
  condition): the legacy design describes the rule shape correctly but also says "messages". E1 (Stop ignoring
  Japanese thinking untested), A1 (the "at least 200" floor): Spec Kit artifacts only.

## Verdict

- Which document predicted the implementation better, and why: the Spec Kit documents. The contract's rule table and
  text table map one to one onto `replyVerdict()` and the reason texts, and the calibration in research.md fixed the
  thresholds before any code; the implementation did not change a threshold. Neither format predicted the conflict
  found while implementing: three existing 004 / 006 tests used two Han ideographs before an English sentence as a
  "Chinese reply", which US2 sends back by design (resolved with the owner: realistic Chinese in those inputs,
  assertions unchanged).
- What the other format caught that this one missed: the legacy flow diagram shows the rule order in one picture,
  which made the precedence (kana first) easy to review; it caught nothing the Spec Kit documents missed. Neither
  planned a repeatable measurement until `/speckit-analyze` C1.
- Recommendation: keep both (no amendment). For a rule change with thresholds, measuring on real data first was worth
  more than either document; consider adding to the plan template a prompt "do existing tests encode the old rule?"
  so such conflicts are found during planning.
