# Format Comparison: README Says WSL Cannot Use an Android Emulator

- Feature: `specs/019-fix-readme-emulator/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/readme.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement`; the "Implementation Scope" actual column
> and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| Emulator path in section 3 (FR-001, FR-002) | found | found (flow diagram) | same |
| Phone path, Windows emulator viewing only (FR-003) | found | found | same |
| Every named configuration / task / script exists (FR-004) | found, with exact matching rules (R4–R6) | found, less precise | Spec Kit defines how names are matched |
| Feature summary, limitations, layout (FR-005–FR-007) | found (R7–R9) | found | same |
| Working on the Windows drive note | found (research D4) | missing | only the plan considered the owner's actual setup |
| Prose clarity reviewed by the owner (SC-003) | found | found | same |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| How to verify | README test in `test/tool/` | Option B, the same test | no | |
| Section 3 order | emulator first, phone second | same (flow diagram) | no | |
| Generate README parts | rejected (not listed) | Option C rejected | no | legacy recorded one more alternative |

Alternatives considered: Spec Kit: 2–3 per decision in research.md D1–D5 vs Legacy: 3 options for the whole fix.

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `README.md` | yes | yes | (after implementation) |
| `test/tool/readme_test.dart` | yes | yes | (after implementation) |
| `CLAUDE.md` (test list) | yes | yes | (after implementation) |
| `specs/README.md` | yes | no | (after implementation) |
| `docs/SESSION_LOG.md` | yes | no | (after implementation) |

Diagrams: the legacy flow diagram shows the developer's decision path (emulator or phone, retry on missing parts),
which the Spec Kit documents state only in prose.

## Effort

- Time or size of each format: Spec Kit about five short documents; legacy one document. Both small.
- Issues found by `/speckit-analyze` that the legacy document also / did not catch: six, all fixed before
  implementation: D1 (CRITICAL, FR-005 only partly automated: R7 widened to feature keywords), C1 (the reason for
  viewing only: R3 requires `adb`), C2 / C3 (`--list` and `WSLg` added to R2), U1 (SC-003 / SC-004 name their
  automated rules), I1 (research D3 now cites the contract). The legacy document caught none of them; its test plan
  listed "every market source and MVRV" as well, so it shared D1.

## Verdict

- Which document predicted the implementation better, and why: (after implementation)
- What the other format caught that this one missed: (after implementation)
- Recommendation: (after implementation)
