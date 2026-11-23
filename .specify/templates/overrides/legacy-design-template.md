# [Topic] (legacy design format)

- Date: YYYY-MM-DD
- Branch: `NNN-slug`
- Status: Draft / Confirmed / Implemented

> Required for every feature (Constitution "Dual Design Documents"). Write this document from the spec
> on your own, without copying from `plan.md`, so `format-comparison.md` can compare the two.
> Spec Kit artifacts remain authoritative for implementation.

## Background and Goals

Why the change is made and what the user will see. Referenced products or documents.

## Requirements and Constraints

- Functional requirements (what the user can do)
- Non-functional requirements (performance, data volume, platforms)
- Constraints (what the data source provides, existing architecture principles such as
  indicators being pure functions)

## Options

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | | | |
| B | | | |

**Choice**: Option ?, because ...

## Design

### Component diagram

Mark new components with `:::new` and changed ones with `:::changed`.

```mermaid
flowchart TB
  subgraph screens
    S["ChartScreen"]:::changed
  end
  subgraph widgets
    W["NewWidget"]:::new
  end
  S --> W
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

```mermaid
flowchart TD
  A["User action"] --> B{"Condition?"}
  B -- yes --> C["Handle"]
  B -- no --> D["Skip"]
```

### Class diagram (inheritance and dependencies)

`<|--` inheritance / implementation, `*--` composition, `-->` association (field),
`..>` dependency (parameter, call, creation).

```mermaid
classDiagram
  class Base {
    <<abstract>>
  }
  Base <|-- Impl
  Impl ..> Helper : uses
```

### Data and persistence

New settings keys, JSON format, defaults, and handling of corrupt data.

## Impact on Existing Code

Files to change and why; compatibility with existing stored data.

## Test Plan

- Unit tests:
- State / persistence:
- Widget flows:

## Open Items

## Decision Log

Where the implementation differs from this design, and why.
