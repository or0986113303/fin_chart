import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/models/indicator_config.dart';
import 'package:fin_chart/models/macd_config.dart';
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

  test('首次啟動使用預設自選與 MA100、MA200', () async {
    final state = await loadState();
    expect(state.watchlist, AppState.defaultWatchlist);
    expect(state.indicators.map((i) => i.label), ['MA100', 'MA200']);
  });

  test('加入商品：轉大寫、去重複、可持久化', () async {
    final state = await loadState();
    expect(await state.addSymbol(' solusdt '), isTrue);
    expect(await state.addSymbol('SOLUSDT'), isFalse);
    expect(await state.addSymbol('  '), isFalse);
    expect(state.watchlist, ['BTCUSDT', 'ETHUSDT', 'SOLUSDT']);

    final reloaded = await loadState();
    expect(reloaded.watchlist, ['BTCUSDT', 'ETHUSDT', 'SOLUSDT']);
  });

  test('移除商品後持久化', () async {
    final state = await loadState();
    await state.removeSymbol('BTCUSDT');
    expect(state.watchlist, ['ETHUSDT']);
    expect((await loadState()).watchlist, ['ETHUSDT']);
  });

  test('新增均線：依週期排序、拒絕重複與不合法週期', () async {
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

  test('移除均線後持久化', () async {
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

  test('變更時通知監聽者', () async {
    final state = await loadState();
    var notified = 0;
    state.addListener(() => notified++);
    await state.addSymbol('BNBUSDT');
    await state.removeSymbol('BNBUSDT');
    expect(notified, 2);
  });
}
