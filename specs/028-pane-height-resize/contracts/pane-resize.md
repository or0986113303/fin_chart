# Contract: Adjustable Pane Heights (UI)

**Feature**: `028-pane-height-resize` | **Date**: 2026-12-09

What the chart promises to the user and to the tests. Ids are referenced by `tasks.md` and the tests. Shares are of the
plot height (the chart height without the time axis).

## B. Border gestures

| Id | Given | When | Then |
| --- | --- | --- | --- |
| B1 | a chart with at least one sub-pane | a first pointer goes down within 12 px of a separator (any x, price axis included) and moves more than the touch slop | the separator follows the pointer (by the whole distance from the press): the pane above changes by the movement, the pane below by the opposite, others unchanged |
| B2 | a resize | the movement would bring either neighbour outside its limits | the separator stops at the first limit; moving back moves it at once |
| B3 | a resize | the pointer lifts or is cancelled | the shares at that moment stay; `onPaneHeightsChanged` is called once with them (when they changed) |
| B4 | a resize | a second pointer goes down or moves | the resize follows the first pointer only; no zoom, pan or price range move for the whole gesture |
| B5 | a press in a border zone | it lifts with or without movement | no tap action (no drawing placed, no selection change), no pan, no price range move, no drawing move, no crosshair |
| B6 | a drawing tool chosen, or a vertical line (026) selected | a press in a border zone | B1–B5 apply; the tool stays chosen, the selection unchanged |
| B7 | any | a press outside every border zone | every gesture as before this feature |
| B8 | a chart without sub-panes | any press | there is no border zone |
| B9 | a separator was tapped (press and lift within the touch slop) | a second tap on any border zone within 300 ms and 100 px | the heights become `PaneHeights.empty` (`onPaneHeightsChanged`); the chart shows today's layout |
| B10 | a mouse | hovering a border zone | the cursor is `resizeRow`; elsewhere the basic cursor |
| B11 | a resize | while it runs | the pressed separator is painted in the primary colour, 2 px wide; after it, as before |
| B12 | the pane below a separator shows a legend that takes taps (MVRV / stablecoin retry) | a press within 12 px below that separator | the legend's tap as today, no resize, no border tap; the 12 px above still resize (research D12) |

## L. Limits

| Id | Rule |
| --- | --- |
| L1 | Price pane between 30 % and 90 %; each sub-pane between 8 % and 50 %. |
| L2 | The panes fill the plot exactly: price share = 1 − sum of the sub-pane shares, always. |
| L3 | A drag never changes a pane that is not next to the dragged separator. |

## S. Shares of a chart (resolving)

| Id | Rule |
| --- | --- |
| S1 | Nothing stored: every chart is laid out exactly as before this feature (sub-panes 30 % for one, 50 % for two or more, equal; price the rest). |
| S2 | A shown kind with a stored share uses it; a shown kind without one uses today's equal share for the number of sub-panes shown. |
| S3 | When the shown shares sum to more than 70 %, the part of each above 8 % is scaled by the same factor so they sum to 70 % and none goes below 8 %; when one sub-pane is under 10 %, it is raised to 10 %. The stored value does not change. |
| S4 | The shares follow the kinds, not the positions: reordering panes or turning sub-panes on or off keeps each kind's share (S2, S3). |
| S5 | Pans, zooms, price range moves, live candles, interval switches, the crosshair, drawing changes, "Reset this chart" and "Make default" do not change the heights. |
| S6 | After a drag, every shown kind's displayed share is stored (research D5); kinds not shown keep theirs. |

## P. Persistence

| Id | Rule |
| --- | --- |
| P1 | The heights are app-wide: every symbol, market and interval uses them. |
| P2 | They survive a restart (key `paneHeights`). |
| P3 | A missing or unreadable value gives today's layout; an unreadable entry is dropped, the others kept. |
