# Icons for Coins and Market Sources (legacy design format)

- Date: 2026-11-28
- Branch: `017-market-sources-icons`
- Status: Draft

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec on its own, without
> copying from `plan.md`, so `format-comparison.md` can compare the two. Spec Kit artifacts remain authoritative for
> implementation.

## Background and Goals

The watchlist, the symbol search and the chart page show symbols as plain text. The owner wants each coin recognised
by its logo (the Bitcoin orange circle with a white "B" as the example) and each symbol to show the market source it
comes from; the chart page names the source and the market kind. Only Binance exists today; Bybit, Hyperliquid and
Coinbase follow in 018, so the source display must already work for several sources. The owner chose downloaded icons
(none bundled) and accepted an icon set served by a public CDN.

## Requirements and Constraints

- Functional:
  - A coin icon with every symbol in the watchlist, the search and the chart page; a letter badge when there is none.
  - A source icon on the coin icon's bottom-right corner (lists, search); source name and translated market kind on the
    chart page.
  - Icons survive restarts and work offline once downloaded; failures retried at most daily.
- Non-functional: 200 symbols scroll as smoothly as now; nothing waits for icons; Android and web; the web build must
  be able to fetch icons cross-origin.
- Constraints:
  - Public service, no key (as Binance and Coin Metrics).
  - Screens never call HTTP directly: a repository interface, fake in tests.
  - Minimal dependencies (the icon set is SVG: drawing it needs a package).
  - Storage through `SettingsStore`, versioned JSON, unreadable values ignored.
  - Web storage (localStorage) holds about 5 MB for the whole app; writing past it throws.

## Options

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | One request per coin when it first shows; the SVG text kept in preferences; a shared loader per app | Only coins in use are fetched; works offline after the first show; simple failure rule per coin | One request per new coin; storage grows with coins seen |
| B | Download the icon set's index (or a sprite sheet) once, then cut icons from it | One request in total | Large first download (thousands of icons, MB); sprite sheets are not offered as SVG; wasteful for 20 coins |
| C | `Image.network` per row and rely on the HTTP cache | No storage code | No control offline (cache eviction, private windows); SVG still unsupported by `Image`; each row requests separately; hard to test |

**Choice**: Option A, because it fetches only what the user looks at, gives full control over offline use and
retries, and fits the existing feed-and-store pattern.

For the source icons: bundle the few SVG files (one per source) as assets; downloading them would make the first start
depend on the network for something always needed.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph screens
    WL["WatchlistScreen (rows)"]:::changed
    SS["SymbolSearchScreen (results)"]:::changed
    CS["ChartScreen (title)"]:::changed
  end
  subgraph widgets
    AV["CoinAvatar<br/>icon or badge + source mark"]:::new
  end
  subgraph state
    LD["IconLoader (app-wide)<br/>memory states, queue of 4, daily retry"]:::new
  end
  subgraph data
    IR["IconService (interface)"]:::new
    CDN["CdnIconService<br/>web3icons on jsDelivr"]:::new
    ST["SettingsStore<br/>icon keys"]:::changed
  end
  subgraph models
    SRC["Source / MarketKind<br/>coin and badge helpers"]:::new
  end
  APP["FinChartApp (owns the loader)"]:::changed
  APP --> LD
  WL --> AV
  SS --> AV
  CS --> AV
  AV --> LD
  AV --> SRC
  LD --> IR
  CDN -. implements .-> IR
  LD --> ST
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

```mermaid
flowchart TD
  A["CoinAvatar built for a symbol"] --> B{"coin found from the symbol?"}
  B -- no --> BX["badge with the symbol's letters"]
  B -- yes --> C{"loader state of the coin"}
  C -- ready --> D["draw the SVG (parsed once, cached)"]
  C -- other --> E["badge; ask the loader to ensure the coin"]
  E --> F{"stored icon?"}
  F -- yes --> G["ready, notify"]
  F -- no --> H{"failed less than 24 h ago?"}
  H -- yes --> I["missing (badge stays)"]
  H -- no --> J["queue the download (max 4 at once, one per coin)"]
  J --> K{"200, SVG, at most 32 KB, and parses?"}
  K -- yes --> L{"store succeeded?"}
  L -- yes --> G
  L -- "no (web storage full)" --> M["ready for this run only; not stored"]
  K -- no --> N["store the failure time; missing"]
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class IconService {
    <<abstract>>
    +fetch(coin) Future~String?~
  }
  class CdnIconService {
    +fetch(coin) Future~String?~
  }
  class IconLoader {
    +stateOf(coin) IconState
    +ensure(coin)
    -queue
    -now()
  }
  class IconState {
    <<sealed>>
  }
  class IconLoading
  class IconReady {
    +String svg
  }
  class IconMissing
  class CoinAvatar {
    +String symbol
    +double size
  }
  class Source {
    <<enumeration>>
    binance
    +name
    +asset
  }
  class MarketKind {
    <<enumeration>>
    spot
    perpetual
  }
  IconService <|-- CdnIconService
  IconState <|-- IconLoading
  IconState <|-- IconReady
  IconState <|-- IconMissing
  IconLoader --> IconService
  IconLoader ..> SettingsStore : icons, failures
  CoinAvatar ..> IconLoader : ensure, stateOf
  CoinAvatar ..> Source : listing of the symbol
```

### Data and persistence

- `coinIcon.<COIN>`: `{"v":1,"svg":"..."}`; written after a download that is SVG, at most 32 KB **and parses** with
  the SVG renderer (an SVG with unsupported features must not be stored and then fail in every row).
- `coinIconFailures`: `{"v":1,"<COIN>":<ms>}`; a success removes the coin.
- A write that fails (web storage full) is caught: the icon is used for this run only; the app never stops on it.
- Corrupt or wrong-version values are ignored (downloaded again).

## Impact on Existing Code

- `FinChartApp`: creates and owns the loader, passes it to the watchlist, search and chart screens.
- Watchlist row: `leading` avatar; the row key and text stay, so existing finders work.
- Search results: `leading` avatar.
- Chart title: avatar + symbol + source line; the symbol remains a `Text`.
- `SettingsStore`: icon keys.
- `AppStrings`: spot, perpetual, and the "source · kind" placement.
- `pubspec.yaml`: the SVG package and the source asset.
- Not changed: stored symbols, setups, views, drawings, alerts; the alerts screen (could show avatars later; the spec
  does not ask for it).

## Test Plan

- Unit tests: coin from symbol (quote suffixes, none), badge letters and colour stable across runs, SVG check (not
  SVG, too large, does not parse), loader (once per coin, 4 at once, daily retry with a fake clock, stored icon read
  without a request, storage failure tolerated).
- State / persistence: store round trip of icons and failures; corrupt values ignored.
- Widget flows: rows and search results show an avatar of a fixed size, the badge first and the icon after the fake
  service answers; the source mark at the bottom-right; the chart title text in both languages; semantics read the
  symbol, source and kind once (the badge letters are not read twice); 200 rows: one request per coin; scroll timing
  within 10 % of the list without icons.
- Integration: the CDN service on the emulator and in Chrome (BTC loads, an unknown coin is missing, cross-origin works
  in the browser).

## Open Items

- Whether the alerts screen rows should show the avatar too (consistency); not in the spec.
- The pinned version and path of the icon set, and whether it has Binance's exchange icon, are checked when
  implementation starts.

## Decision Log

Where the implementation differs from this design, and why.

- Names follow the Spec Kit documents: `CoinIconFeed` (here `IconLoader`), `CoinIconRepository` /
  `JsDelivrCoinIconRepository` (`IconService` / `CdnIconService`), `MarketSource` (`Source`), `coinIconMisses`
  (`coinIconFailures`).
- The icon service answers with ES modules, not SVG files (this design and the plan both assumed `.svg`): a pure
  `svgFromModule()` takes the SVG out and accepts no other shape.
- The "background" variant replaced "branded": the owner's example is Bitcoin's white "B" on an orange circle.
- The SVG check "parses with the renderer" became `CoinIconFeed.renders()`, injectable for tests.
- The avatar rebuilds only when its own coin's state changes and the compiled SVG cache was raised to 256 entries,
  both found while measuring the 200-row list; neither was in this design.
- The performance check of the test plan ("scroll timing within 10 %") became 1 ms per row for building and scrolling,
  with the owner's approval, because the relative check was not stable beside the other test files; live updates keep
  10 %.
- The chart title's screen reader text has its own `AppStrings` member (`chartTitleSemantics()`), because the
  Traditional Chinese placement uses a full-width comma.
- The alerts screen open item: left out (research D14), as recommended here.
