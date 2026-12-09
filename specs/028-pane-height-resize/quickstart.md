# Quickstart: Adjustable Pane Heights

**Feature**: `028-pane-height-resize` | **Date**: 2026-12-09

Every behaviour below is covered by automated tests; the walk-through only supplements them.

## Automated verification

```bash
scripts/test.sh test/models/pane_heights_test.dart        # PaneHeights, resolveSubShares(), resizeBorder() (L, S1-S4)
scripts/test.sh test/widget/pane_layout_test.dart         # PaneLayout with shares, borderAt()
scripts/test.sh test/data/settings_store_test.dart        # paneHeights key (P2, P3)
scripts/test.sh test/state/app_state_test.dart            # setPaneHeights(), reset / make default leave it (S5, P1)
scripts/test.sh test/widget/pane_resize_flow_test.dart    # gestures, limits, double tap, cursor, other charts (B, S, P)
scripts/test.sh test/widget/pane_resize_perf_test.dart    # SC-003
scripts/check.sh                                          # every check item
```

## Walk-through (web or Android)

1. Start the app ("Web (no debugging, reload-safe)" or `flutter run -d web-server --web-port 8080`), open BTCUSDT and
   turn on RSI and MACD.
2. Drag the border between the price pane and the volume pane up: volume grows, the price pane shrinks, RSI and MACD
   keep their heights (B1, L3). Keep dragging: it stops when the price pane reaches 30 % (B2).
3. Drag the border between RSI and MACD: only those two change (B1); with a mouse the cursor shows the resize arrows
   (B10), and the border is highlighted while pressed (B11).
4. Open ETHUSDT with RSI on: RSI has the height chosen on BTCUSDT (P1, S2). Restart: unchanged (P2).
5. Choose a drawing tool and drag a border: the panes resize, nothing is drawn (B6).
6. Double-tap a border: every chart is back to the default layout (B9).
