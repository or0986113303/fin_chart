# Contract: Vertical Movement of the Price Pane (UI)

**Feature**: `022-price-vertical-pan` | **Date**: 2026-12-07

What the chart promises to the user and to the tests. Ids are referenced by `tasks.md` and the tests.

## G. Gestures

| Id | Given | When | Then |
| --- | --- | --- | --- |
| G1 | any state | one-pointer drag starting in the price pane (axis column included), not on the selected drawing, vertical distance from the press ≤ 10 px for the whole drag | only the horizontal pan of today; the range state is unchanged |
| G2 | any state | the same drag passes 10 px vertically | from then on the range is the range shown at that moment moved by the whole vertical distance since the press (prices follow the pointer: down shows higher prices); the state becomes moved; the horizontal part pans as today |
| G3 | moved | the drag ends | the range stays |
| G4 | any | a drag starts in a sub-pane or on the time axis | no vertical move, whatever its distance |
| G5 | any | a drag starts on the selected drawing | the drawing moves (009); the range is unchanged |
| G6 | any | a second pointer joins (pinch) | the vertical part of that gesture ends; zoom as today; the range stays where it is |
| G7 | moved | mouse wheel, pinch, horizontal pan | time zoom / pan as today; the range is unchanged |

## L. Limits

| Id | Rule |
| --- | --- |
| L1 | The range's height never changes by moving. |
| L2 | Moving never brings the lowest price below `min(0, lowest price when the drag activated)` (spec FR-004). |
| L3 | Moving never brings the lowest price above `max(lowest price when the drag activated, 10 × highest high of the loaded candles)` (spec FR-004). |
| L4 | At a limit the range stops; moving back moves it away at once (no dead zone). |

## R. Range state

| Id | Event | Fitted | Moved |
| --- | --- | --- | --- |
| R1 | live update, catch-up | refits | unchanged |
| R2 | load (`viewResetCount` change): first load, interval switch, Reset this chart | fitted | → fitted |
| R3 | chart page opened again, web page reloaded | fitted | → fitted (never stored) |
| R4 | `price-fit` tapped | — (not shown) | → fitted |

## U. Visible elements

| Id | Element |
| --- | --- |
| U1 | `Key('price-fit')`: an icon button in the bottom-right corner of the price pane, left of the price axis; present exactly in the moved state. |
| U2 | Its tooltip (also its semantics label) is `AppStrings.fitPrices`: English `Fit prices to candles`, Traditional Chinese from `AppStringsZhHant` (the text resource). |
| U3 | The grid lines and the five price axis labels span the shown range in both states. |
| U4 | Candles, overlays, bands, drawings, previews and the crosshair outside the range are clipped by the price pane; alert marks outside it are not drawn (as today). |

## D. Drawings

| Id | Rule |
| --- | --- |
| D1 | Placing, selecting and moving drawings use the shown range: a drawing placed at height y is stored at `priceAt(y)` (snapped as today), also where no candle is. |
| D2 | Stored drawings and alerts never depend on the range state. |
