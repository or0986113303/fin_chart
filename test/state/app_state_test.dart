import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/indicators/volume_delta.dart';
import 'package:fin_chart/models/app_language.dart';
import 'package:fin_chart/models/bollinger_config.dart';
import 'package:fin_chart/models/cvd_config.dart';
import 'package:fin_chart/models/delta_config.dart';
import 'package:fin_chart/models/indicator_config.dart';
import 'package:fin_chart/models/macd_config.dart';
import 'package:fin_chart/models/pane_order.dart';
import 'package:fin_chart/models/rsi_config.dart';
import 'package:fin_chart/models/volume_config.dart';
import 'package:fin_chart/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<AppState> loadState() async {
    final state = AppState(SettingsStore());
    await state.load();
    return state;
  }

  test('first launch uses the default watchlist and MA100, MA200', () async {
    final state = await loadState();
    expect(state.watchlist, AppState.defaultWatchlist);
    expect(state.indicators.map((i) => i.label), ['MA100', 'MA200']);
  });

  test('adding a symbol upper-cases, deduplicates and persists it', () async {
    final state = await loadState();
    expect(await state.addSymbol(' solusdt '), isTrue);
    expect(await state.addSymbol('SOLUSDT'), isFalse);
    expect(await state.addSymbol('  '), isFalse);
    expect(state.watchlist, ['BTCUSDT', 'ETHUSDT', 'SOLUSDT']);

    final reloaded = await loadState();
    expect(reloaded.watchlist, ['BTCUSDT', 'ETHUSDT', 'SOLUSDT']);
  });

  test('removing a symbol is persisted', () async {
    final state = await loadState();
    await state.removeSymbol('BTCUSDT');
    expect(state.watchlist, ['ETHUSDT']);
    expect((await loadState()).watchlist, ['ETHUSDT']);
  });

  test(
      'adding a moving average sorts by period and rejects duplicates '
      'and invalid periods', () async {
    final state = await loadState();
    const ma50 =
        IndicatorConfig(type: MaType.sma, period: 50, colorValue: 0xFFE91E63);
    const ema200 =
        IndicatorConfig(type: MaType.ema, period: 200, colorValue: 0xFF4CAF50);
    const invalid =
        IndicatorConfig(type: MaType.sma, period: 1, colorValue: 0xFFFFFFFF);

    expect(await state.addIndicator(ma50), isTrue);
    expect(await state.addIndicator(ma50), isFalse);
    expect(await state.addIndicator(ema200), isTrue);
    expect(await state.addIndicator(invalid), isFalse);
    expect(
      state.indicators.map((i) => i.label),
      ['MA50', 'MA100', 'MA200', 'EMA200'],
    );

    final reloaded = await loadState();
    expect(reloaded.indicators, state.indicators);
  });

  test('removing a moving average is persisted', () async {
    final state = await loadState();
    await state.removeIndicator('sma-100');
    expect(state.indicators.map((i) => i.label), ['MA200']);
    expect((await loadState()).indicators.map((i) => i.label), ['MA200']);
  });

  group('MACD settings', () {
    test('defaults to hidden 12 / 26 / 9', () async {
      final state = await loadState();
      expect(state.macd, MacdConfig.defaults);
      expect(state.macd.enabled, isFalse);
      expect(state.macd.label, 'MACD(12, 26, 9)');
    });

    test('enabling and changing parameters is persisted', () async {
      final state = await loadState();
      const custom = MacdConfig(enabled: true, fast: 8, slow: 21, signal: 5);
      expect(await state.setMacd(custom), isTrue);
      expect(state.macd, custom);
      expect((await loadState()).macd, custom);
    });

    test('rejects invalid parameters and keeps previous settings', () async {
      final state = await loadState();
      const fastNotShorter = MacdConfig(enabled: true, fast: 26, slow: 26);
      const zeroSignal = MacdConfig(enabled: true, signal: 0);
      const tooLong = MacdConfig(enabled: true, slow: 1000);
      expect(await state.setMacd(fastNotShorter), isFalse);
      expect(await state.setMacd(zeroSignal), isFalse);
      expect(await state.setMacd(tooLong), isFalse);
      expect(state.macd, MacdConfig.defaults);
    });

    test('corrupted saved data falls back to defaults', () async {
      SharedPreferences.setMockInitialValues({'macd': 'not json'});
      expect((await loadState()).macd, MacdConfig.defaults);

      SharedPreferences.setMockInitialValues({
        'macd': '{"enabled":true,"fast":30,"slow":10,"signal":9}',
      });
      expect((await loadState()).macd, MacdConfig.defaults);
    });

    test('notifies only when settings actually change', () async {
      final state = await loadState();
      var notified = 0;
      state.addListener(() => notified++);
      await state.setMacd(MacdConfig.defaults);
      await state.setMacd(MacdConfig.defaults.copyWith(enabled: true));
      expect(notified, 1);
    });
  });

  group('RSI settings', () {
    test('defaults to hidden RSI(14)', () async {
      final state = await loadState();
      expect(state.rsi, RsiConfig.defaults);
      expect(state.rsi.enabled, isFalse);
      expect(state.rsi.label, 'RSI(14)');
    });

    test('enabling and changing period is persisted', () async {
      final state = await loadState();
      const custom = RsiConfig(enabled: true, period: 7);
      expect(await state.setRsi(custom), isTrue);
      expect(state.rsi, custom);
      expect((await loadState()).rsi, custom);
    });

    test('rejects out-of-range period and keeps previous settings', () async {
      final state = await loadState();
      expect(await state.setRsi(const RsiConfig(period: 1)), isFalse);
      expect(await state.setRsi(const RsiConfig(period: 1000)), isFalse);
      expect(state.rsi, RsiConfig.defaults);
    });

    test('corrupted saved data falls back to defaults', () async {
      SharedPreferences.setMockInitialValues({'rsi': '[1, 2]'});
      expect((await loadState()).rsi, RsiConfig.defaults);

      SharedPreferences.setMockInitialValues({
        'rsi': '{"enabled":true,"period":0}',
      });
      expect((await loadState()).rsi, RsiConfig.defaults);
    });
  });

  group('Volume settings', () {
    test('defaults to hidden with MA20', () async {
      final state = await loadState();
      expect(state.volume, VolumeConfig.defaults);
      expect(state.volume.enabled, isFalse);
      expect(state.volume.maLabel, 'MA20');
    });

    test('enabling and changing MA period is persisted', () async {
      final state = await loadState();
      const custom = VolumeConfig(enabled: true, maPeriod: 50);
      expect(await state.setVolume(custom), isTrue);
      expect(state.volume, custom);
      expect((await loadState()).volume, custom);
    });

    test('rejects out-of-range MA period', () async {
      final state = await loadState();
      expect(await state.setVolume(const VolumeConfig(maPeriod: 1)), isFalse);
      expect(state.volume, VolumeConfig.defaults);
    });

    test('corrupted saved data falls back to defaults', () async {
      SharedPreferences.setMockInitialValues({'volume': '{"maPeriod":"x"}'});
      expect((await loadState()).volume, VolumeConfig.defaults);
    });

    test('notifies only when settings actually change', () async {
      final state = await loadState();
      var notified = 0;
      state.addListener(() => notified++);
      await state.setVolume(VolumeConfig.defaults);
      await state.setRsi(RsiConfig.defaults);
      await state.setVolume(const VolumeConfig(enabled: true));
      await state.setRsi(const RsiConfig(enabled: true));
      expect(notified, 2);
    });
  });

  group('Bollinger settings', () {
    test('defaults to hidden BB(20, 2)', () async {
      final state = await loadState();
      expect(state.bollinger, BollingerConfig.defaults);
      expect(state.bollinger.enabled, isFalse);
      expect(state.bollinger.label, 'BB(20, 2)');
    });

    test('label keeps fractional multipliers', () {
      expect(const BollingerConfig(period: 10, multiplier: 2.5).label,
          'BB(10, 2.5)');
    });

    test('enabling and changing parameters is persisted', () async {
      final state = await loadState();
      const custom =
          BollingerConfig(enabled: true, period: 30, multiplier: 1.5);
      expect(await state.setBollinger(custom), isTrue);
      expect(state.bollinger, custom);
      expect((await loadState()).bollinger, custom);
    });

    test('rejects invalid parameters and keeps previous settings', () async {
      final state = await loadState();
      expect(
          await state.setBollinger(const BollingerConfig(period: 1)), isFalse);
      expect(
        await state.setBollinger(const BollingerConfig(multiplier: 0)),
        isFalse,
      );
      expect(
        await state.setBollinger(const BollingerConfig(multiplier: 10.5)),
        isFalse,
      );
      expect(state.bollinger, BollingerConfig.defaults);
    });

    test('corrupted saved data falls back to defaults', () async {
      SharedPreferences.setMockInitialValues({'bollinger': 'oops'});
      expect((await loadState()).bollinger, BollingerConfig.defaults);

      SharedPreferences.setMockInitialValues({
        'bollinger': '{"enabled":true,"period":20,"multiplier":-1}',
      });
      expect((await loadState()).bollinger, BollingerConfig.defaults);
    });

    test('integer multiplier in saved JSON is accepted', () async {
      SharedPreferences.setMockInitialValues({
        'bollinger': '{"enabled":true,"period":20,"multiplier":3}',
      });
      final loaded = (await loadState()).bollinger;
      expect(loaded.multiplier, 3.0);
      expect(loaded.enabled, isTrue);
    });
  });

  group('Delta and CVD settings', () {
    test('both are hidden by default; CVD does not reset', () async {
      final state = await loadState();
      expect(state.delta, DeltaConfig.defaults);
      expect(state.delta.enabled, isFalse);
      expect(state.cvd, CvdConfig.defaults);
      expect(state.cvd.enabled, isFalse);
      // The label of each reset mode is tested with AppStrings.cvdLabel()
      // in test/l10n/app_strings_test.dart.
      expect(state.cvd.reset, CvdReset.none);
    });

    test('enabling and changing the CVD reset is persisted', () async {
      final state = await loadState();
      expect(await state.setDelta(const DeltaConfig(enabled: true)), isTrue);
      const custom = CvdConfig(enabled: true, reset: CvdReset.weekly);
      expect(await state.setCvd(custom), isTrue);
      expect(state.cvd.reset, CvdReset.weekly);

      final reloaded = await loadState();
      expect(reloaded.delta.enabled, isTrue);
      expect(reloaded.cvd, custom);
    });

    test('corrupted saved data falls back to defaults', () async {
      SharedPreferences.setMockInitialValues({
        'delta': '{"enabled":"yes"}',
        'cvd': '{"enabled":true,"reset":"hourly"}',
      });
      final state = await loadState();
      expect(state.delta, DeltaConfig.defaults);
      expect(state.cvd, CvdConfig.defaults);
    });

    test('notifies only when settings actually change', () async {
      final state = await loadState();
      var notified = 0;
      state.addListener(() => notified++);
      await state.setDelta(DeltaConfig.defaults);
      await state.setCvd(CvdConfig.defaults);
      await state.setDelta(const DeltaConfig(enabled: true));
      await state.setCvd(const CvdConfig(reset: CvdReset.daily));
      expect(notified, 2);
    });
  });

  group('Pane order', () {
    test('defaults to price on top, then volume, delta, RSI, MACD', () async {
      final state = await loadState();
      expect(state.paneOrder, ChartPane.defaultOrder);
    });

    test('moving a pane is persisted', () async {
      final state = await loadState();
      expect(await state.movePaneBy(ChartPane.price, 1), isTrue);
      expect(await state.movePaneBy(ChartPane.macd, -4), isTrue);
      const expected = [
        ChartPane.macd,
        ChartPane.volume,
        ChartPane.price,
        ChartPane.delta,
        ChartPane.rsi,
      ];
      expect(state.paneOrder, expected);
      expect((await loadState()).paneOrder, expected);
    });

    test('moves past either end are rejected without notifying', () async {
      final state = await loadState();
      var notified = 0;
      state.addListener(() => notified++);
      expect(await state.movePaneBy(ChartPane.price, -1), isFalse);
      expect(await state.movePaneBy(ChartPane.macd, 1), isFalse);
      expect(
        await state.setPaneOrder(const [ChartPane.price, ChartPane.rsi]),
        isFalse,
      );
      expect(await state.setPaneOrder(ChartPane.defaultOrder), isTrue);
      expect(notified, 0);
      expect(state.paneOrder, ChartPane.defaultOrder);
    });

    test('corrupted saved order falls back to the default', () async {
      SharedPreferences.setMockInitialValues({
        'paneOrder': ['price', 'oops'],
      });
      expect((await loadState()).paneOrder, ChartPane.defaultOrder);

      SharedPreferences.setMockInitialValues({'paneOrder': 'price'});
      expect((await loadState()).paneOrder, ChartPane.defaultOrder);
    });
  });

  group('Language', () {
    test('defaults to Traditional Chinese', () async {
      final state = await loadState();
      expect(state.language, AppLanguage.defaultLanguage);
      expect(state.language, AppLanguage.zhHant);
    });

    test('changing the language notifies once and is persisted', () async {
      final state = await loadState();
      var notified = 0;
      state.addListener(() => notified++);

      expect(await state.setLanguage(AppLanguage.en), isTrue);
      expect(state.language, AppLanguage.en);
      expect(notified, 1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('language'), AppLanguage.en.tag);

      expect((await loadState()).language, AppLanguage.en);
    });

    test('setting the same language neither notifies nor writes', () async {
      final state = await loadState();
      await state.setLanguage(AppLanguage.en);
      final prefs = await SharedPreferences.getInstance();
      // A marker shows whether setLanguage writes again.
      await prefs.setString('language', 'marker');
      var notified = 0;
      state.addListener(() => notified++);

      expect(await state.setLanguage(AppLanguage.en), isTrue);
      expect(notified, 0);
      expect(prefs.getString('language'), 'marker');
    });

    test('an unknown or corrupt stored value falls back to the default',
        () async {
      for (final Object stored in ['fr', '', 'EN', 42, true]) {
        SharedPreferences.setMockInitialValues({'language': stored});
        expect(
          (await loadState()).language,
          AppLanguage.defaultLanguage,
          reason: 'stored $stored',
        );
      }
    });
  });

  test('notifies listeners on change', () async {
    final state = await loadState();
    var notified = 0;
    state.addListener(() => notified++);
    await state.addSymbol('BNBUSDT');
    await state.removeSymbol('BNBUSDT');
    expect(notified, 2);
  });
}
