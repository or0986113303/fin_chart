# Format Comparison: [FEATURE]

- Feature: `specs/NNN-slug/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Transition feature: [1 | 2 | 3] of 3 (Constitution "Transition Period")

> Written after both formats are complete and before `/speckit-implement`; the
> "Implementation Scope" actual column and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| [requirement or acceptance criterion] | [found / missing / different] | [found / missing / different] | [which one was right] |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| [e.g., where the state lives] | | | | |

Alternatives considered: [Spec Kit: n options in research.md] vs [Legacy: n options].

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/...` | [yes / no] | [yes / no] | [yes / no] |

Diagrams: what the legacy diagrams showed that the Spec Kit documents did not (or the reverse).

## Effort

- Time or size of each format: [rough comparison]
- Issues found by `/speckit-analyze` that the legacy document also / did not catch:

## Verdict

- Which document predicted the implementation better, and why:
- What the other format caught that this one missed:
- Recommendation for the end of the transition: [keep both | Spec Kit only | add X to the plan template]
