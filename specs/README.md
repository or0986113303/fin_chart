# Specifications and Design Documents

The workflow is defined in `.specify/memory/constitution.md` and `CLAUDE.md` ("Spec-Driven Workflow").
Each feature lives in `specs/NNN-slug/`, created by `/speckit-specify` together with the `NNN-slug`
branch. Add a row to the feature table when a feature directory is created.

## Project-wide

| Document | Content | Status |
| --- | --- | --- |
| [architecture.md](architecture.md) | Overall architecture: components, main flows, class dependencies and inheritance; the reference for every plan's Design Delta | Describes `develop` |

## Features

| Feature | Content | Status |
| --- | --- | --- |
| [001-spec-kit-integration](001-spec-kit-integration/design.md) | Spec Kit adoption, rule consolidation, English-only repository (legacy format; predates Spec Kit) | Implemented |
| [002-english-source-text](002-english-source-text/spec.md) | English comments, test names and developer messages in `lib/` and `test/`; language check covers them (transition feature 1 of 3) | Implemented |
| [003-i18n-language-setting](003-i18n-language-setting/spec.md) | UI text from translation resources (Traditional Chinese default, English), in-app language selector, allow list removed (transition feature 2 of 3) | Implemented |
| [004-dev-guardrails](004-dev-guardrails/spec.md) | Reply-language reminder and end-of-reply check, report of changed or removed test assertions, written conventions for edits, check runs and temporary files (transition feature 3 of 3) | Implemented |
| [005-live-updates](005-live-updates/spec.md) | Live newest candle and watchlist prices over WebSocket, reconnect with catch-up, not-live indication, empty area right of the newest candle (both formats kept, see its `format-comparison.md`) | Implemented |
| [006-reply-language-guards](006-reply-language-guards/spec.md) | Reply-language checks for questions, command descriptions, messages between steps and the whole turn; lock file report in `scripts/check.sh`; first feature under the permanent dual design documents (constitution v1.1.0) | Implemented |
| [007-per-symbol-settings](007-per-symbol-settings/spec.md) | Indicator setup per symbol (shared by its intervals), remembered view per symbol and interval, "Reset this chart" and "Make default"; legacy settings read as the default setup | Implemented |
| [008-watchlist-sort-groups](008-watchlist-sort-groups/spec.md) | Watchlist change since 00:00 UTC (day opens with 3 retries and a midnight refetch), manual order and a lasting sort per list (held under a finger), groups as separate lists switched by chips | Implemented |
| [009-chart-drawings-alerts](009-chart-drawings-alerts/spec.md) | Horizontal lines and trend lines per symbol (moments and prices, every interval), price alerts on lines (once / every time) told in the app and by system notifications (`flutter_local_notifications` on Android and the web), alert list `/alerts` | Implemented |
| [010-dart-edit-order-guard](010-dart-edit-order-guard/spec.md) | Development guard: one Edit / Write per Dart file per assistant message (PreToolUse), "not used yet" analyzer warnings as information between edits, VS Code forwarded ports cleared on reload | Implemented |
| [011-fibonacci-text-drawings](011-fibonacci-text-drawings/spec.md) | Fibonacci retracements (two points in the order set, eleven levels with ratio and price labels) and text notes (anchor and up to 100 characters, placed and edited in a dialog) per symbol; alerts on lines only (`LineDrawing`) | Implemented |
| [012-mvrv-zscore](012-mvrv-zscore/spec.md) | MVRV Z-Score sub-pane per symbol for every base asset with on-chain data (Coin Metrics Community API, app-wide `MvrvFeed`), on every interval (UTC day, weekly by the latest published day), zones below 0 and above 7 (BTC only), latest published day in the legend | Implemented |
| [013-drawing-color-size](013-drawing-color-size/spec.md) | Colour (9 offered) and size (line width or note text size, 4 steps) per drawing through a style sheet; the style last chosen per kind is remembered app-wide for new drawings and their previews; a waiting alert dashes a line in its own colour | Implemented |
| [014-integration-tests](014-integration-tests/spec.md) | Automated integration tests on the Android emulator and in headless Chrome (`scripts/integration_test.sh`): the notification wrapper, the real Binance and Coin Metrics services and the app against them, with negative controls, an owner-data guard and a time budget; run by the merge hook before every merge into `develop` and `main` | Implemented |
| [015-fix-web-day-opens](015-fix-web-day-opens/spec.md) | Bug fix: day opens on the web despite an unknown symbol (a rejection without the cross-origin header told from an outage by `/api/v3/ping`) | Implemented |
| [016-fix-reply-kana](016-fix-reply-kana/spec.md) | Bug fix: the reply-language hooks send back Japanese (any kana) and mostly English text with a few Chinese words, calibrated on the session transcripts; `--calibrate` mode | Implemented |
| [017-market-sources-icons](017-market-sources-icons/spec.md) | Coin icons (web3icons from jsDelivr, stored on the device, letter badge otherwise) in the watchlist, search and chart title; the source icon on every symbol; the chart page names the source and the translated market kind (Binance only; the new sources follow in 018) | Implemented |
| [018-more-market-sources](018-more-market-sources/spec.md) | Bybit spot and perpetual, Hyperliquid spot and perpetual and Coinbase spot next to Binance: search across every market, entries identified by listing keys (old data stay Binance spot, no migration), per-market prices, live data, day opens and alerts, a failing market affecting only itself; Coinbase REST on the Exchange API with live candles folded from trades | Implemented |
| [019-fix-readme-emulator](019-fix-readme-emulator/spec.md) | Bug fix: README said WSL cannot use an Android emulator and named a removed launch configuration; README now describes the emulator inside WSL and the real phone with the existing scripts and configurations, and the app of `develop`; a README test checks its names, options and summary against the repository | Implemented |
| [020-github-ci-checks](020-github-ci-checks/spec.md) | Separate local and GitHub check flows: one item list drives `scripts/check.sh` (every local item, integration tests included, on every commit), the GitHub workflows (`ci/<item>`, `ci/session-log`), the per-item reports (`local/<item>`) and the protection of `develop` / `main` (pull requests with every required check green); the GitHub side verified by scripts; the repository published as a new public one with its history rewritten to the noreply address | Implemented |
| [021-commit-checks-by-change](021-commit-checks-by-change/spec.md) | Commit checks chosen by the kind of change: the pre-commit hook hands over the parent tree too; a commit of `.md` documents only runs the items that check documents (`consistency`, `language`) and carries the parent tree's recorded successes of the others, any code change runs every item, and every item runs when the kind cannot be trusted; manual runs and GitHub run everything; the README, item-list and manifest tests became the `consistency` item (`test/consistency/`, required on GitHub) | Implemented |
| [022-price-vertical-pan](022-price-vertical-pan/spec.md) | Vertical movement of the price pane: a drag past 10 px moves the prices with the pointer into ranges no candle reaches (limits at zero and 10 × the highest high), the moved range stays fixed during pans, zooms and live updates, a "fit prices" button returns to the fitted range; drawings work at every shown price; never stored | Implemented |
| [023-moon-phase-marks](023-moon-phase-marks/spec.md) | Moon phase marks: a small symbol along the bottom of the price pane at every new and full moon moment in view (empty area included), computed on the device to within 10 minutes; one app-wide switch in the indicator settings, off by default; the crosshair legend names the phase and its UTC moment | Implemented |
| [024-stablecoin-supply-flows](024-stablecoin-supply-flows/spec.md) | Daily stablecoin issuance and redemption: a sub-pane per symbol with the USDT and USDC amounts created and destroyed each UTC day from the key-free Coin Metrics Community API (redeemed = created − supply change, never below zero), stacked bars in two colours, issued / redeemed or net form, weekly candles summing their days; one request per run shared by every chart, loading and retry in the legend; the MVRV Z legend credits Coin Metrics too | Implemented |
| [025-vertical-date-lines](025-vertical-date-lines/spec.md) | Vertical date lines: a faint dashed line at every period start in view through the price pane and every sub-pane, behind everything (UTC days on 15m / 1h, Monday weeks on 4h, months on 1d, years on 1w; empty area included, inside a candle where the moment falls); one app-wide switch in the indicator settings after the moon phases, off by default; no labels; the hand-placed vertical line is a later feature | Implemented |
| [026-vertical-line-tool](026-vertical-line-tool/spec.md) | Vertical line drawing tool: a fifth drawing kind placed with one tap at the start of the candle under the finger (also left of the first and right of the newest candle), drawn through the price pane and every sub-pane above their contents, selected and dragged one candle at a time in any pane it crosses, styled like the other lines (style remembered), deleted, no alert; its moment labelled on the time axis in the axis labels' format; the drawing row made compact so it fits a 360 px phone | Implemented |
| [027-local-timing-checks](027-local-timing-checks/spec.md) | Timing checks run locally only: the `test-timing` item runs on the owner's machine only (no `ci/test-timing` job on GitHub; `local/test-timing` stays required and reported), and the chart painter's paint-time cases moved to a `*_perf_test.dart` file so they run alone in the timing run; consistency tests pin both | Implemented |
| [028-pane-height-resize](028-pane-height-resize/spec.md) | Adjustable pane heights: drag the border between two neighbouring panes (price pane or sub-pane) to resize only those two, within limits (price pane 30-90 %, each sub-pane 8-50 % of the plot height); one app-wide share per sub-pane kind, kept on every symbol, market and interval and after a restart, left alone by reset and make default; a double tap on a border restores the default layout; the dragged border highlighted, a resize cursor with a mouse | Implemented |
| [029-wallet-count-pane](029-wallet-count-pane/spec.md) | Holder supply sub-pane ("wallet chart") for BTC and ETH: the coins held by holding time (more / less than a year) and, for BTC only, by wallet balance in five bands, as lines on one axis, from the keyless BGeometrics API (10 requests an hour, 15 a day per address); a switch and form per symbol, disabled for other coins; the days stored on the device and refreshed incrementally within an app-wide budget of 6 an hour and 12 a day; ETH a week late; loading, failure and retry in the legend, which credits BGeometrics | Implemented |

## Legacy (before Spec Kit)

Written in the legacy design format; unnumbered so the Spec Kit numbering ignores them.

| Document | Content | Status |
| --- | --- | --- |
| [legacy/volume-delta-cvd.md](legacy/volume-delta-cvd.md) | Volume Delta and CVD (one sub-pane) | Implemented (written after the fact) |
| [legacy/pane-order.md](legacy/pane-order.md) | Vertical order of the price pane and sub-panes | Implemented (written after the fact) |
| [legacy/web-route-restore.md](legacy/web-route-restore.md) | Restoring the chart page after a web reload (URL routing) | Implemented |

## Templates

Spec Kit templates resolve from `.specify/templates/overrides/` first:

- `plan-template.md`, `tasks-template.md`: project overrides of the built-in templates
- `legacy-design-template.md`, `format-comparison-template.md`: dual design documents (every feature, constitution v1.1.0)
