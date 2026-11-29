import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../models/market_source.dart';
import '../state/coin_icon_feed.dart';
import '../util/contrast.dart';

/// The icon of a symbol's base coin, or its fallback badge (017 research D6,
/// D9). Asks the feed for the coin and never waits: the badge shows until the
/// icon is ready, at the same size. Neither the picture nor the letters are
/// read by screen readers; the row's own text names the symbol (research D13).
class CoinAvatar extends StatefulWidget {
  const CoinAvatar({
    super.key,
    required this.symbol,
    required this.size,
    this.feed,
  });

  final String symbol;

  /// Width and height; never changes with the icon's state.
  final double size;

  /// The app-wide icons; without one the badge shows.
  final CoinIconFeed? feed;

  @override
  State<CoinAvatar> createState() => _CoinAvatarState();
}

class _CoinAvatarState extends State<CoinAvatar> {
  String? _coin;

  /// The state of [_coin] at the last build; the feed notifies for every
  /// coin, so only a change of this one rebuilds the avatar.
  CoinIconState _state = const CoinIconLoading();

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void didUpdateWidget(CoinAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.feed != widget.feed) {
      oldWidget.feed?.removeListener(_feedChanged);
      _follow();
    } else if (oldWidget.symbol != widget.symbol) {
      _coin = coinOf(widget.symbol);
      _ensureAndRead();
    }
  }

  @override
  void dispose() {
    widget.feed?.removeListener(_feedChanged);
    super.dispose();
  }

  void _follow() {
    _coin = coinOf(widget.symbol);
    widget.feed?.addListener(_feedChanged);
    _ensureAndRead();
  }

  void _ensureAndRead() {
    final feed = widget.feed;
    final coin = _coin;
    if (feed == null || coin == null) {
      _state = const CoinIconLoading();
      return;
    }
    feed.ensure(coin);
    _state = feed.stateOf(coin);
  }

  void _feedChanged() {
    final coin = _coin;
    final feed = widget.feed;
    if (coin == null || feed == null) {
      return;
    }
    final next = feed.stateOf(coin);
    if (next.runtimeType != _state.runtimeType) {
      setState(() => _state = next);
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: widget.size,
        child: ExcludeSemantics(child: _picture()),
      );

  Widget _picture() {
    return switch (_state) {
      CoinIconReady(:final svg) => ClipOval(
          child: SvgPicture.string(
            svg,
            key: const Key('coin-icon'),
            width: widget.size,
            height: widget.size,
            errorBuilder: (context, error, stackTrace) => _badge(),
          ),
        ),
      CoinIconLoading() || CoinIconMissing() => _badge(),
    };
  }

  Widget _badge() {
    final coin = coinOf(widget.symbol);
    final fill = Color(badgeColor(coin ?? widget.symbol.toUpperCase()));
    return DecoratedBox(
      key: const Key('coin-badge'),
      decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
      child: Padding(
        padding: EdgeInsets.all(widget.size * 0.14),
        child: Center(
          child: FittedBox(
            child: Text(
              badgeLetters(widget.symbol),
              maxLines: 1,
              style: TextStyle(
                color: textColorOn(fill),
                fontSize: widget.size * 0.36,
                fontWeight: FontWeight.w700,
                height: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
