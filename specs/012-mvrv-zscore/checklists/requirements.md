# Specification Quality Checklist: MVRV Z-Score Sub-Pane

**Purpose**: Validate specification completeness and quality before proceeding to planning
**Created**: 2026-11-26
**Feature**: [spec.md](../spec.md)

## Content Quality

- [x] No implementation details (languages, frameworks, APIs)
- [x] Focused on user value and business needs
- [x] Written for non-technical stakeholders
- [x] All mandatory sections completed

## Requirement Completeness

- [x] No [NEEDS CLARIFICATION] markers remain
- [x] Requirements are testable and unambiguous
- [x] Success criteria are measurable
- [x] Success criteria are technology-agnostic (no implementation details)
- [x] All acceptance scenarios are defined
- [x] Edge cases are identified
- [x] Scope is clearly bounded
- [x] Dependencies and assumptions identified

## Feature Readiness

- [x] All functional requirements have clear acceptance criteria
- [x] User scenarios cover primary flows
- [x] Feature meets measurable outcomes defined in Success Criteria
- [x] No implementation details leak into specification

## Notes

- The three scope questions (sub-pane vs page, assets, intervals) were answered by the owner before the spec was
  written (2026-11-26), so no [NEEDS CLARIFICATION] marker was needed.
- The data source is named only as "a free on-chain data source without an account key"; a probe on 2026-11-26 showed
  that one public community API serves daily market value and the MVRV ratio for BTC (realized value itself needs a
  key there, but follows as market value / MVRV). The choice belongs to planning.
- The formula (FR-003) and the zone levels (FR-005) are domain definitions, not implementation details. Zones revised
  with the owner on 2026-11-26: 0 and the lower zone for every asset, the upper zone at 7 for BTC only (option A).
  Alerts on the Z-Score stay out of scope (confirmed by the owner).
- Items marked incomplete require spec updates before `/speckit-clarify` or `/speckit-plan`
