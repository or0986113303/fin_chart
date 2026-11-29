/// Market sources, market kinds and the coin of a symbol (017).
///
/// Pure Dart: no Flutter import, so the rules are unit tested directly.
library;

import 'dart:convert';

import 'package:characters/characters.dart';

import 'indicator_config.dart';
import 'mvrv_day.dart';

/// A provider of symbols, prices and candles.
enum MarketSource {
  binance('binance', 'Binance', 'assets/sources/binance.svg');

  const MarketSource(this.id, this.displayName, this.iconAsset);

  /// Stable identifier (stored by 018).
  final String id;

  /// Shown as is in every language (spec FR-008).
  final String displayName;

  /// The source icon shipped with the app (research D8).
  final String iconAsset;
}

/// The kind of market a symbol trades on.
enum MarketKind { spot, perpetual }

/// Where the data of [symbol] comes from. Every symbol is Binance spot until
/// 018 adds the source and market to the stored identity (research D7).
({MarketSource source, MarketKind kind}) listingOf(String symbol) =>
    (source: MarketSource.binance, kind: MarketKind.spot);

/// The base coin of [symbol] in upper case, or null without a known quote
/// suffix (research D5): the rule of [baseAssetOf], shared with MVRV Z.
String? coinOf(String symbol) => baseAssetOf(symbol)?.toUpperCase();

/// The most letters a fallback badge shows.
const int badgeMaxLetters = 3;

/// The letters of the fallback badge (research D6): the coin, or the symbol
/// without one, cut to its first [badgeMaxLetters] user-perceived characters,
/// in upper case.
String badgeLetters(String symbol) => (coinOf(symbol) ?? symbol.toUpperCase())
    .characters
    .take(badgeMaxLetters)
    .toString();

/// The badge colour of [key] as ARGB (research D6): an entry of
/// [IndicatorConfig.palette] chosen by [fnv1a32], so the same key has the same
/// colour on every run and platform (unlike `String.hashCode`).
int badgeColor(String key) =>
    IndicatorConfig.palette[fnv1a32(key) % IndicatorConfig.palette.length];

/// FNV-1a 32-bit hash of the UTF-8 bytes of [text].
///
/// The multiplication by the FNV prime 0x01000193 is split into
/// `hash * 0x193 + (hash & 0xff) << 24`, so every intermediate value stays
/// below 2^53 and the web build computes the same result.
int fnv1a32(String text) {
  var hash = 0x811c9dc5;
  for (final byte in utf8.encode(text)) {
    hash ^= byte;
    hash = (hash * 0x193 + (hash & 0xff) * 0x1000000) % 0x100000000;
  }
  return hash;
}
