import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/indicators/volume_delta.dart';
import 'package:fin_chart/l10n/app_strings.dart';
import 'package:fin_chart/l10n/app_strings_en.dart';
import 'package:fin_chart/l10n/app_strings_zh_hant.dart';
import 'package:fin_chart/models/app_language.dart';
import 'package:fin_chart/models/holder_supply.dart';
import 'package:fin_chart/models/listing.dart';
import 'package:fin_chart/models/market_source.dart';
import 'package:fin_chart/models/moon_phase.dart';
import 'package:fin_chart/models/pane_order.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// How often [needle] occurs in [text].
int occurrences(String text, String needle) => needle.allMatches(text).length;

void main() {
  final zh = AppStringsZhHant();
  final en = AppStringsEn();

  group('about texts (030)', () {
    test('the menu entry, the version line and the development build', () {
      expect(en.aboutMenu, 'About');
      expect(en.appVersion('0.2.0', '2'), '0.2.0 (build 2)');
      expect(en.developmentBuild, 'Development build');
      for (final s in [zh, en]) {
        final text = s.appVersion('<version>', '<build>');
        expect(occurrences(text, '<version>'), 1);
        expect(occurrences(text, '<build>'), 1);
      }
      expect(zh.aboutMenu, isNotEmpty);
      expect(zh.developmentBuild, isNotEmpty);
      expect(zh.aboutMenu, isNot(en.aboutMenu));
      expect(zh.developmentBuild, isNot(en.developmentBuild));
      expect(zh.appVersion('0.2.0', '2'), isNot(en.appVersion('0.2.0', '2')));
    });
  });

  group('moon phase legend (023)', () {
    test('phase names and the legend in both languages', () {
      expect(en.moonPhaseName(MoonPhase.newMoon), 'New moon');
      expect(en.moonPhaseName(MoonPhase.fullMoon), 'Full moon');
      expect(
        en.moonPhaseLegend('Full moon', '2026-12-24 01:28'),
        'Full moon 2026-12-24 01:28 UTC',
      );
      for (final s in [zh, en]) {
        expect(
          s.moonPhaseName(MoonPhase.newMoon),
          isNot(s.moonPhaseName(MoonPhase.fullMoon)),
        );
        final text = s.moonPhaseLegend('<name>', '<moment>');
        expect(occurrences(text, '<name>'), 1);
        expect(occurrences(text, '<moment>'), 1);
        expect(text, contains('UTC'));
      }
      for (final phase in MoonPhase.values) {
        expect(zh.moonPhaseName(phase), isNot(en.moonPhaseName(phase)));
      }
    });
  });

  group('moon phase texts (023)', () {
    test('the switch title and hint in both languages', () {
      expect(en.moonPhasesTitle, 'Moon phases');
      expect(en.moonPhasesHint, 'New and full moons, on every chart');
      expect(zh.moonPhasesTitle, isNotEmpty);
      expect(zh.moonPhasesHint, isNotEmpty);
      expect(zh.moonPhasesTitle, isNot(en.moonPhasesTitle));
      expect(zh.moonPhasesHint, isNot(en.moonPhasesHint));
    });
  });

  group('vertical line tool text (026)', () {
    test('the tool name in both languages', () {
      expect(en.toolVerticalLine, 'Vertical line');
      expect(zh.toolVerticalLine, isNotEmpty);
      expect(zh.toolVerticalLine, isNot(en.toolVerticalLine));
    });
  });

  group('holder texts (029)', () {
    test('every text exists in both languages', () {
      for (final s in <AppStrings>[en, zh]) {
        for (final text in [
          s.holdersTitle,
          s.holdersHint,
          s.holdersFormTime,
          s.holdersFormAmount,
          s.holdersMoreThanYear,
          s.holdersLessThanYear,
          s.holdersUnsupported,
          s.holdersBtcOnly,
          s.holdersLoading,
          s.holdersUnavailable,
        ]) {
          expect(text, isNotEmpty);
        }
      }
      expect(en.holdersTitle, 'Holders');
      expect(zh.holdersTitle, isNot(en.holdersTitle));
      expect(zh.holdersMoreThanYear, isNot(en.holdersMoreThanYear));
      expect(zh.holdersBtcOnly, isNot(en.holdersBtcOnly));
    });

    test('the dates are placed in both languages', () {
      for (final s in <AppStrings>[en, zh]) {
        expect(s.holdersDay('2026-12-08'), contains('2026-12-08'));
        expect(s.holdersDaily('2026-12-08'), contains('2026-12-08'));
        expect(s.holdersLatest('2026-12-08'), contains('2026-12-08'));
      }
    });

    test('group names: holding time translated, balance bands not', () {
      for (final form in HolderForm.values) {
        final names = {for (final g in form.groups) en.holderGroupName(g)};
        expect(names, hasLength(form.groups.length), reason: '$form');
      }
      expect(
          zh.holderGroupName(HolderGroup.moreThanYear), zh.holdersMoreThanYear);
      expect(zh.holderGroupName(HolderGroup.from1To10),
          en.holderGroupName(HolderGroup.from1To10));
      expect(en.holdersSource, 'BGeometrics');
      expect(zh.holdersSource, 'BGeometrics');
    });
  });

  group('date line texts (025)', () {
    test('the switch title and hint in both languages', () {
      expect(en.dateLinesTitle, 'Date lines');
      expect(
        en.dateLinesHint,
        'Day, week, month or year starts by interval, on every chart',
      );
      expect(zh.dateLinesTitle, isNotEmpty);
      expect(zh.dateLinesHint, isNotEmpty);
      expect(zh.dateLinesTitle, isNot(en.dateLinesTitle));
      expect(zh.dateLinesHint, isNot(en.dateLinesHint));
    });
  });

  group('AppLanguage', () {
    test('tags are the BCP 47 language tags', () {
      expect(AppLanguage.zhHant.tag, 'zh-Hant');
      expect(AppLanguage.en.tag, 'en');
      expect(AppLanguage.values, [AppLanguage.zhHant, AppLanguage.en]);
    });

    test('Traditional Chinese is the default', () {
      expect(AppLanguage.defaultLanguage, AppLanguage.zhHant);
    });

    test('fromTag matches tags exactly', () {
      expect(AppLanguage.fromTag('zh-Hant'), AppLanguage.zhHant);
      expect(AppLanguage.fromTag('en'), AppLanguage.en);
      expect(AppLanguage.fromTag('zh'), isNull);
      expect(AppLanguage.fromTag('EN'), isNull);
      expect(AppLanguage.fromTag(''), isNull);
    });
  });

  group('appLocale', () {
    test('Traditional Chinese uses the Hant script', () {
      final locale = appLocale(AppLanguage.zhHant);
      expect(locale.languageCode, 'zh');
      expect(locale.scriptCode, 'Hant');
      expect(locale.countryCode, isNull);
    });

    test('English is plain en', () {
      expect(appLocale(AppLanguage.en), const Locale('en'));
    });
  });

  group('AppStrings.forLanguage', () {
    test('returns the strings class of each language', () {
      expect(
          AppStrings.forLanguage(AppLanguage.zhHant), isA<AppStringsZhHant>());
      expect(AppStrings.forLanguage(AppLanguage.en), isA<AppStringsEn>());
    });

    test('each language is named in its own language', () {
      expect(en.languageName, 'English');
      expect(zh.languageName, isNotEmpty);
      expect(zh.languageName, isNot(en.languageName));
    });

    test('the not-live indication has a text in each language', () {
      expect(zh.liveReconnecting, isNotEmpty);
      expect(en.liveReconnecting, isNotEmpty);
      expect(zh.liveReconnecting, isNot(en.liveReconnecting));
    });
  });

  group('paneName', () {
    test('Traditional Chinese maps every pane to its member', () {
      expect(zh.paneName(ChartPane.price), zh.panePrice);
      expect(zh.paneName(ChartPane.volume), zh.paneVolume);
      expect(zh.paneName(ChartPane.delta), zh.paneDelta);
      expect(zh.paneName(ChartPane.rsi), zh.paneRsi);
      expect(zh.paneName(ChartPane.macd), zh.paneMacd);
    });

    test('English pane names', () {
      expect(en.paneName(ChartPane.price), 'Price chart (candles)');
      expect(en.paneName(ChartPane.volume), 'Volume');
      expect(en.paneName(ChartPane.delta), 'Delta/CVD');
      expect(en.paneName(ChartPane.rsi), 'RSI');
      expect(en.paneName(ChartPane.macd), 'MACD');
    });

    test('indicator abbreviations are not translated', () {
      expect(zh.paneRsi, 'RSI');
      expect(zh.paneMacd, 'MACD');
    });

    test('pane names differ from each other in both languages', () {
      for (final strings in [zh, en]) {
        final names = ChartPane.values.map(strings.paneName).toSet();
        expect(names, hasLength(ChartPane.values.length));
      }
    });
  });

  group('cvdLabel', () {
    test('Traditional Chinese maps every reset mode to its member', () {
      expect(zh.cvdLabel(CvdReset.none), zh.cvdLabelNone);
      expect(zh.cvdLabel(CvdReset.daily), zh.cvdLabelDaily);
      expect(zh.cvdLabel(CvdReset.weekly), zh.cvdLabelWeekly);
    });

    test('English labels', () {
      expect(en.cvdLabel(CvdReset.none), 'CVD');
      expect(en.cvdLabel(CvdReset.daily), 'CVD (daily)');
      expect(en.cvdLabel(CvdReset.weekly), 'CVD (weekly)');
    });

    test('labels without reset are the plain abbreviation', () {
      expect(zh.cvdLabelNone, 'CVD');
      expect(zh.cvdLabelDaily, startsWith('CVD'));
      expect(zh.cvdLabelWeekly, startsWith('CVD'));
    });
  });

  group('marketKind and sourceAndKind', () {
    test('Traditional Chinese maps every kind to its member', () {
      expect(zh.marketKind(MarketKind.spot), zh.marketKindSpot);
      expect(zh.marketKind(MarketKind.perpetual), zh.marketKindPerpetual);
      expect(zh.marketKindSpot, isNot(zh.marketKindPerpetual));
    });

    test('English kinds', () {
      expect(en.marketKind(MarketKind.spot), 'Spot');
      expect(en.marketKind(MarketKind.perpetual), 'Perpetual');
    });

    test('the source name is placed as is, before the kind', () {
      expect(en.sourceAndKind('Binance', en.marketKindSpot), 'Binance · Spot');
      expect(
        zh.sourceAndKind('Binance', zh.marketKindSpot),
        'Binance · ${zh.marketKindSpot}',
      );
    });
  });

  // 018 research D14.
  group('market source texts', () {
    test('English texts', () {
      expect(en.perpetualMark, 'Perp');
      expect(en.searchAll, 'All');
      expect(en.searchFailed('Bybit'), 'Could not search Bybit');
      expect(en.searchRetry, 'Retry');
      expect(en.rowNotLive, 'Not live');
    });

    test('Traditional Chinese texts exist, differ and place the source', () {
      for (final text in [
        zh.perpetualMark,
        zh.searchAll,
        zh.searchRetry,
        zh.rowNotLive,
      ]) {
        expect(text, isNotEmpty);
      }
      expect(zh.perpetualMark, isNot(en.perpetualMark));
      expect(zh.searchAll, isNot(en.searchAll));
      expect(zh.searchFailed('Bybit'), contains('Bybit'));
      expect(zh.searchFailed('Bybit'), isNot(en.searchFailed('Bybit')));
      expect(occurrences(zh.searchFailed('Coinbase'), 'Coinbase'), 1);
    });

    test('listingTitle adds the kind only when given', () {
      expect(en.listingTitle('BTCUSDT', 'Bybit', null), 'BTCUSDT · Bybit');
      expect(en.listingTitle('BTCUSDT', 'Bybit', 'Perpetual'),
          'BTCUSDT · Bybit · Perpetual');
      expect(zh.listingTitle('BTCUSDT', 'Bybit', null), 'BTCUSDT · Bybit');
      expect(zh.listingTitle('BTCUSDT', 'Bybit', zh.marketKindPerpetual),
          'BTCUSDT · Bybit · ${zh.marketKindPerpetual}');
    });

    test('titleOf names the source of a key and the kind of a perpetual', () {
      expect(en.titleOf('BTCUSDT'), 'BTCUSDT · Binance');
      expect(en.titleOf('bybit-spot:KASUSDT'), 'KASUSDT · Bybit');
      expect(
          en.titleOf('bybit-perpetual:BTCUSDT'), 'BTCUSDT · Bybit · Perpetual');
      expect(
          en.titleOf('hyperliquid-spot:HYPE/USDC'), 'HYPE/USDC · Hyperliquid');
      expect(zh.titleOf('hyperliquid-perpetual:BTC'),
          'BTC · Hyperliquid · ${zh.marketKindPerpetual}');
      expect(en.titleOf('nope:X'), 'nope:X');
    });
  });

  group('errorText', () {
    test('network errors show the library message', () {
      const error = MarketDataException.network('Connection refused');
      expect(en.errorText(error), en.networkError('Connection refused'));
      expect(zh.errorText(error), zh.networkError('Connection refused'));
      expect(en.errorText(error), contains('Connection refused'));
      expect(zh.errorText(error), contains('Connection refused'));
    });

    test('status errors show the status and the server body', () {
      const error = MarketDataException.status(503, 'busy');
      for (final strings in [zh, en]) {
        final text = strings.errorText(error);
        expect(text, strings.serverError(503, 'busy'));
        expect(text, contains('503'));
        expect(text, contains('busy'));
      }
    });

    test('other errors use toString()', () {
      final error = StateError('boom');
      expect(en.errorText(error), error.toString());
      expect(zh.errorText(error), error.toString());
    });
  });

  group('texts with values', () {
    test('every value appears exactly once in both languages', () {
      for (final strings in [zh, en]) {
        final symbol = strings.symbolAlreadyInWatchlist('XYZUSDT');
        expect(occurrences(symbol, 'XYZUSDT'), 1);

        final ohlc = strings.ohlcLegend('V1', 'V2', 'V3', 'V4');
        for (final v in ['V1', 'V2', 'V3', 'V4']) {
          expect(occurrences(ohlc, v), 1, reason: '$v in $ohlc');
        }

        final band = strings.bandLegend('BB(20, 2)', 'V1', 'V2', 'V3');
        expect(band, startsWith('BB(20, 2) '));
        for (final v in ['V1', 'V2', 'V3']) {
          expect(occurrences(band, v), 1, reason: '$v in $band');
        }

        final ma = strings.maPeriodError(2, 999);
        expect(occurrences(ma, '2'), 1);
        expect(occurrences(ma, '999'), 1);

        expect(strings.paneOff('MACD'), startsWith('MACD'));
        final market = strings.marketName(Market.bybitPerpetual);
        expect(market,
            strings.sourceAndKind('Bybit', strings.marketKindPerpetual));
        final prices = strings.pricesError(market, 'detail');
        expect(occurrences(prices, market), 1);
        expect(occurrences(prices, 'detail'), 1);
      }
    });

    test('English wording of texts with values', () {
      expect(
        en.symbolAlreadyInWatchlist('BTCUSDT'),
        'BTCUSDT is already in the watchlist',
      );
      expect(en.ohlcLegend('1', '2', '3', '4'), 'O 1  H 2  L 3  C 4');
      expect(en.bandLegend('BB', '1', '2', '3'), 'BB U 1  M 2  L 3');
      expect(en.periodRangeError(2, 999), 'Period must be 2–999');
      expect(
        en.bollingerError(2, 999, '0.1', '10'),
        'Period must be 2–999, multiplier 0.1–10',
      );
      expect(en.paneOff('MACD'), 'MACD (off)');
    });

    test('group texts place each value once', () {
      for (final strings in [zh, en]) {
        expect(occurrences(strings.deleteGroupMessage('Qwerty'), 'Qwerty'), 1);
        final already = strings.symbolAlreadyInGroup('XYZUSDT', 'Qwerty');
        expect(occurrences(already, 'XYZUSDT'), 1);
        expect(occurrences(already, 'Qwerty'), 1);
        expect(occurrences(strings.groupNameTooLong(40), '40'), 1);
      }
      expect(en.symbolAlreadyInGroup('BTCUSDT', 'Majors'),
          'BTCUSDT is already in Majors');
      expect(en.groupNameTooLong(40), 'At most 40 characters');
      expect(en.listAll, 'All');
    });

    test('reset and default dialogs place the symbol once', () {
      for (final strings in [zh, en]) {
        expect(occurrences(strings.resetChartMessage('XYZUSDT'), 'XYZUSDT'), 1);
        expect(
            occurrences(strings.makeDefaultMessage('XYZUSDT'), 'XYZUSDT'), 1);
      }
      expect(
        en.resetChartMessage('BTCUSDT'),
        'The indicators of BTCUSDT return to the default setup, and all of '
        'its charts to the default view.',
      );
      expect(
        en.makeDefaultMessage('ETHUSDT'),
        'Symbols opened for the first time from now on start with the setup '
        'of ETHUSDT; other symbols stay unchanged.',
      );
    });

    test('alert texts place each value once', () {
      for (final strings in [zh, en]) {
        expect(occurrences(strings.alertTitle('XYZUSDT'), 'XYZUSDT'), 1);
        final body = strings.alertBody('51000.00', '51010.50');
        expect(occurrences(body, '51000.00'), 1);
        expect(occurrences(body, '51010.50'), 1);
        final fired = strings.alertFired('XYZUSDT', '51000.00', '51010.50');
        expect(occurrences(fired, 'XYZUSDT'), 1);
        expect(occurrences(fired, '51000.00'), 1);
        expect(occurrences(fired, '51010.50'), 1);
      }
      expect(
        en.alertFired('BTCUSDT', '51000.00', '51010.50'),
        'BTCUSDT reached 51000.00 (now 51010.50)',
      );
    });
  });

  group('delegate', () {
    test('supports exactly the two app locales', () {
      expect(AppStrings.delegate.isSupported(appLocale(AppLanguage.zhHant)),
          isTrue);
      expect(
          AppStrings.delegate.isSupported(appLocale(AppLanguage.en)), isTrue);
      expect(AppStrings.delegate.isSupported(const Locale('fr')), isFalse);
    });

    test('loads the strings of the locale', () async {
      expect(
        await AppStrings.delegate.load(appLocale(AppLanguage.zhHant)),
        isA<AppStringsZhHant>(),
      );
      expect(
        await AppStrings.delegate.load(appLocale(AppLanguage.en)),
        isA<AppStringsEn>(),
      );
    });
  });
}
