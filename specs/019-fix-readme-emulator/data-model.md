# Data Model: README Says WSL Cannot Use an Android Emulator

No app data, stored settings or classes change. The "entities" are the parts of `README.md` and the repository files
the README test compares them with.

| Entity | What it is | Read from | Used by rule |
| --- | --- | --- | --- |
| README sentence | README text split at `.`, `;`, `:` and line ends that end a paragraph or list item | `README.md` | R1, R8 |
| Launch configuration name | `configurations[].name` | `dev_config/vscode/launch.json` | R2–R4 |
| Task label | `tasks[].label` | `dev_config/vscode/tasks.json` | R5 |
| Script | a file `scripts/<name>.sh`; its usage lines = the lines that, after a leading `#` and spaces are removed, start with `Usage:` or with `scripts/<name>.sh` (comment headers and `usage()` texts alike) | `scripts/` | R2, R3, R6, R9 |
| Script reference | `scripts/<name>.sh` in README with the word that follows it in the same backticked span, if any | `README.md` | R6 |
| Market source name | `MarketSource.values[].displayName` (Binance, Bybit, Hyperliquid, Coinbase) | `lib/models/market_source.dart` | R7 |
| Feature list | README text before the heading of section 1 | `README.md` | R7 |
| Feature keyword | the fixed list of R7 (`live`, `MVRV`, ..., `English`), one per area of the Roadmap "Done" list | `contracts/readme.md` R7 | R7 |

Rules R1–R10 are defined in [contracts/readme.md](contracts/readme.md).
