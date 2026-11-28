# Data Model: Day Opens on the Web with an Unknown Symbol

**Feature**: `015-fix-web-day-opens` | **Date**: 2026-11-28

No entity, field or stored key changes.

- **DayOpen** (`lib/models/day_open.dart`, 008): unchanged.
- **MarketDataException** (`lib/data/market_repository.dart`): unchanged; in the browser a rejected symbol shows up as
  `MarketDataErrorKind.network` (research D3).
- **BinanceRepository** (`lib/data/binance_repository.dart`): one new final field `opaqueRejections` (bool, from the
  constructor, default `kIsWeb`); runtime behaviour only, nothing persisted. Rules in
  [contracts/day-opens.md](contracts/day-opens.md).

No state transitions are added; `PriceFeed`'s retries (2, 4, 8 s) and midnight refetch are unchanged.
