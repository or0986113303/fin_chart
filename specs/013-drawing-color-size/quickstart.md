# Quickstart: Colour and Size of Drawings

**Feature**: `013-drawing-color-size`

## Automated verification (the proof, Constitution II)

```bash
scripts/test.sh test/models   # DrawingStyle JSON, defaults, unreadable parts; withStyle keeps everything else
scripts/test.sh test/data     # drawings with and without style; drawingStyles key
scripts/test.sh test/state    # addDrawing applies the remembered style; setDrawingStyle restyles and remembers
scripts/test.sh test/widget   # strokeOf, note box size, style sheet flows, restart, paint cost with mixed styles
scripts/check.sh
```

Expected: zero analyzer issues, all tests pass, the assertion report lists no changed or removed existing assertion
(no existing test asserts the drawing blue, the amber line colour or the note font size; checked on 2026-11-28).

## Optional manual look (supplement only)

On the web or Android: select a trend line, tap `drawing-style`, a red swatch and the thickest width; switch to 1d and
back, reload: still red and thick; place a new trend line: red and thick; place a note: default blue and 12 pt.
