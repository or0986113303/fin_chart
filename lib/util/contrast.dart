import 'dart:ui' show Color;

/// Black or white, whichever reads better on [fill]: the text colour of the
/// axis price box of a line (013 research D11) and of the coin badge (017
/// research D6).
Color textColorOn(Color fill) => fill.computeLuminance() > 0.5
    ? const Color(0xFF000000)
    : const Color(0xFFFFFFFF);
