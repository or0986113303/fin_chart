# Quickstart: Vertical Movement of the Price Pane

**Feature**: `022-price-vertical-pan` | **Date**: 2026-12-07

Every behaviour below is covered by automated tests (research D9); the walk-through only supplements them.

## Automated verification

```bash
scripts/test.sh test/widget/price_pan_test.dart        # movePriceRange(), PricePan (contract G2, L1-L4)
scripts/test.sh test/widget/chart_frame_test.dart      # priceRange in ChartFrame (D1)
scripts/test.sh test/widget/price_pan_flow_test.dart   # gestures, range state, fit button, drawings (G, R, U, D)
scripts/test.sh test/widget/price_pan_perf_test.dart   # SC-004
scripts/check.sh                                       # every check item
```

## Walk-through (web or Android)

1. Start the app ("Web (no debugging, reload-safe)" or `flutter run -d web-server --web-port 8080`) and open BTCUSDT.
2. Drag the price pane straight down by about half its height: higher prices appear above the candles (G2, U3) and the
   fit button appears in the bottom-right corner of the price pane (U1).
3. Swipe sideways with a little vertical wobble: the chart moves in time only (G1, G7).
4. Choose the horizontal line tool and tap above the candles: the line's label shows the price the axis gives at that
   height (D1).
5. Drag up past the candles until the range stops at zero (L2).
6. Tap the fit button: the range fits the candles again and the button disappears (R4).
7. Move the pane again, switch to 1h: the new chart starts fitted (R2). Reload the page: fitted (R3).
8. Drag vertically inside a sub-pane: nothing moves vertically (G4).
