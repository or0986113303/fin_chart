import 'dart:convert';

import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/models/alert.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:fin_chart/models/holder_supply.dart';
import 'package:fin_chart/models/indicator_setup.dart';
import 'package:fin_chart/models/list_sort.dart';
import 'package:fin_chart/models/macd_config.dart';
import 'package:fin_chart/models/pane_heights.dart';
import 'package:fin_chart/models/pane_order.dart';
import 'package:fin_chart/models/remembered_view.dart';
import 'package:fin_chart/models/rsi_config.dart';
import 'package:fin_chart/models/watch_group.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('list sorts', () {
    test('nothing stored reads as null', () async {
      expect(await SettingsStore().loadListSorts(), isNull);
    });

    test('saved sorts are read back; manual ones are not stored', () async {
      await SettingsStore().saveListSorts({
        ListId.all: const ListSort(SortKey.change, descending: true),
        const ListId.group('g1'): const ListSort(SortKey.name),
        const ListId.group('g2'): ListSort.manual,
      });
      final prefs = await SharedPreferences.getInstance();
      expect(
        jsonDecode(prefs.getString('listSorts')!),
        {
          'v': 1,
          'sorts': {'all': 'change-desc', 'g1': 'name-asc'},
        },
      );
      expect(await SettingsStore().loadListSorts(), {
        ListId.all: const ListSort(SortKey.change, descending: true),
        const ListId.group('g1'): const ListSort(SortKey.name),
      });
    });

    test('an unreadable value reads as null', () async {
      for (final Object value in [
        '{',
        '[]',
        '{"v":2,"sorts":{"all":"name-asc"}}',
        '{"v":1}',
        '{"v":1,"sorts":[]}',
        42,
      ]) {
        SharedPreferences.setMockInitialValues({'listSorts': value});
        expect(await SettingsStore().loadListSorts(), isNull, reason: '$value');
      }
    });

    test('entries with an unknown list or sort are skipped', () async {
      SharedPreferences.setMockInitialValues({
        'listSorts': jsonEncode({
          'v': 1,
          'sorts': {
            'all': 'price-asc',
            'g1': 'volume-desc',
            '': 'name-asc',
            'g2': 7,
            'g3': 'change-asc',
          },
        }),
      });
      expect(await SettingsStore().loadListSorts(), {
        ListId.all: const ListSort(SortKey.price),
        const ListId.group('g3'): const ListSort(SortKey.change),
      });
    });
  });

  group('groups and shown list', () {
    const majors = WatchGroup(
      id: 'g1',
      name: 'Majors',
      symbols: ['BTCUSDT', 'ETHUSDT'],
    );
    const empty = WatchGroup(id: 'g3', name: 'Watching');

    Future<void> storeGroups(List<Object?> groups) async {
      SharedPreferences.setMockInitialValues({
        'groups': jsonEncode({'v': 1, 'groups': groups}),
      });
    }

    test('nothing stored reads as null', () async {
      expect(await SettingsStore().loadGroups(), isNull);
      expect(await SettingsStore().loadShownList(), isNull);
    });

    test('saved groups and the shown list are read back', () async {
      await SettingsStore().saveGroups([majors, empty]);
      await SettingsStore().saveShownList(const ListId.group('g3'));
      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString('groups')!), {
        'v': 1,
        'groups': [
          {
            'id': 'g1',
            'name': 'Majors',
            'symbols': ['BTCUSDT', 'ETHUSDT'],
          },
          {'id': 'g3', 'name': 'Watching', 'symbols': <String>[]},
        ],
      });
      expect(prefs.getString('shownList'), 'g3');
      expect(await SettingsStore().loadGroups(), [majors, empty]);
      expect(
        await SettingsStore().loadShownList(),
        const ListId.group('g3'),
      );
      await SettingsStore().saveShownList(ListId.all);
      expect(await SettingsStore().loadShownList(), ListId.all);
    });

    test('unreadable groups read as null', () async {
      for (final Object value in [
        '{',
        '[]',
        '{"v":2,"groups":[]}',
        '{"v":1}',
        '{"v":1,"groups":{}}',
        42,
      ]) {
        SharedPreferences.setMockInitialValues({'groups': value});
        expect(await SettingsStore().loadGroups(), isNull, reason: '$value');
      }
    });

    test('an unreadable shown list reads as null', () async {
      for (final Object value in ['', 42]) {
        SharedPreferences.setMockInitialValues({'shownList': value});
        expect(
          await SettingsStore().loadShownList(),
          isNull,
          reason: '$value',
        );
      }
    });

    test('groups with an invalid id or name are skipped', () async {
      await storeGroups([
        {'id': 'x1', 'name': 'Bad id', 'symbols': <String>[]},
        {'id': 'g0', 'name': 'Zero', 'symbols': <String>[]},
        {'id': 'g2', 'name': '   ', 'symbols': <String>[]},
        {'id': 'g4', 'name': 'n' * 41, 'symbols': <String>[]},
        {'id': 'g5', 'name': 7, 'symbols': <String>[]},
        'not a group',
        {'id': 'g6', 'name': 'Bad symbols', 'symbols': 'BTCUSDT'},
        {
          'id': 'g1',
          'name': ' Majors ',
          'symbols': ['BTCUSDT', 'ETHUSDT'],
        },
      ]);
      expect(await SettingsStore().loadGroups(), [majors]);
    });

    test('of groups sharing an id or a name the first is kept', () async {
      await storeGroups([
        {
          'id': 'g1',
          'name': 'Majors',
          'symbols': ['BTCUSDT', 'ETHUSDT'],
        },
        {'id': 'g1', 'name': 'Other', 'symbols': <String>[]},
        {'id': 'g2', 'name': 'MAJORS', 'symbols': <String>[]},
        {'id': 'g3', 'name': 'Watching', 'symbols': <String>[]},
      ]);
      expect(await SettingsStore().loadGroups(), [majors, empty]);
    });
  });

  group('indicator setups', () {
    final custom = IndicatorSetup.defaults.copyWith(
      rsi: const RsiConfig(enabled: true, period: 7),
      macd: const MacdConfig(enabled: true),
    );
    final customJson = jsonEncode(custom.toJson());

    test('an absent default setup is reported as absent', () async {
      final stored = await SettingsStore().loadDefaultSetup();
      expect((stored.present, stored.setup), (false, null));
    });

    test('an unreadable default setup is present without a setup', () async {
      for (final Object value in ['{', '{"v":2}', 42]) {
        SharedPreferences.setMockInitialValues({'defaultSetup': value});
        final stored = await SettingsStore().loadDefaultSetup();
        expect((stored.present, stored.setup), (true, null), reason: '$value');
      }
    });

    test('a saved default setup is read back', () async {
      await SettingsStore().saveDefaultSetup(custom);
      final stored = await SettingsStore().loadDefaultSetup();
      expect((stored.present, stored.setup), (true, custom));
    });

    test('the legacy keys give the setup of earlier versions', () async {
      SharedPreferences.setMockInitialValues({
        'rsi': '{"enabled":true,"period":7}',
        'macd': 'not json',
        'paneOrder': ['macd', 'price', 'volume', 'delta', 'rsi'],
      });
      expect(
        await SettingsStore().loadLegacySetup(),
        IndicatorSetup.defaults.copyWith(
          rsi: const RsiConfig(enabled: true, period: 7),
          paneOrder: const [
            ChartPane.macd,
            ChartPane.price,
            ChartPane.volume,
            ChartPane.delta,
            ChartPane.rsi,
            ChartPane.mvrv,
            ChartPane.stablecoins,
            ChartPane.holders,
          ],
        ),
      );
    });

    test('an empty store gives the built-in defaults as legacy setup',
        () async {
      expect(await SettingsStore().loadLegacySetup(), IndicatorSetup.defaults);
    });

    test('symbol setups are saved and loaded, skipping unreadable ones',
        () async {
      SharedPreferences.setMockInitialValues({
        'setup.ETHUSDT': '{',
        'setup.SOLUSDT': 7,
        'setup.': customJson,
        'defaultSetup': customJson,
      });
      await SettingsStore().saveSetup('BTCUSDT', custom);
      expect(await SettingsStore().loadSetups(), {'BTCUSDT': custom});
    });
  });

  group('remembered views', () {
    final time = DateTime.utc(2024, 3, 1);

    test('saved views are loaded per symbol and interval', () async {
      final store = SettingsStore();
      final views = {
        const ChartKey('BTCUSDT', '4h'): const RememberedView(visible: 40),
        const ChartKey('BTCUSDT', '1d'):
            RememberedView(visible: 60, lastTime: time),
        const ChartKey('ETHUSDT', '4h'):
            const RememberedView(visible: 30, rightGap: 5),
        const ChartKey('ETHUSDT', '1d'): const RememberedView(visible: 120),
      };
      for (final MapEntry(:key, :value) in views.entries) {
        await store.saveView(key, value);
      }
      expect(await SettingsStore().loadViews(), views);
      final prefs = await SharedPreferences.getInstance();
      expect(
          prefs.getKeys(), containsAll(['view.BTCUSDT.4h', 'view.ETHUSDT.1d']));
    });

    test('an unreadable view skips only its own key', () async {
      SharedPreferences.setMockInitialValues({
        'view.BTCUSDT.4h': '{"v":1,"visible":40,"rightGap":0}',
        'view.BTCUSDT.1d': 'not json',
        'view.ETHUSDT.4h': '{"v":2,"visible":40}',
        'view.ETHUSDT.1d': 42,
        'view.': '{"v":1,"visible":40,"rightGap":0}',
        'view.SOLUSDT': '{"v":1,"visible":40,"rightGap":0}',
        'watchlist': <String>['BTCUSDT'],
      });
      expect(await SettingsStore().loadViews(), {
        const ChartKey('BTCUSDT', '4h'): const RememberedView(visible: 40),
      });
    });

    test('nothing saved gives no views', () async {
      expect(await SettingsStore().loadViews(), isEmpty);
    });

    test('removeViews removes every interval of one symbol only', () async {
      SharedPreferences.setMockInitialValues({
        'view.BTCUSDT.4h': '{"v":1,"visible":40,"rightGap":0}',
        'view.BTCUSDT.1d': '{"v":1,"visible":50,"rightGap":0}',
        'view.BTCUSDT2.1d': '{"v":1,"visible":50,"rightGap":0}',
        'view.ETHUSDT.4h': '{"v":1,"visible":60,"rightGap":0}',
        'watchlist': <String>['BTCUSDT'],
      });
      await SettingsStore().removeViews('BTCUSDT');
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getKeys(),
        {'view.BTCUSDT2.1d', 'view.ETHUSDT.4h', 'watchlist'},
      );
    });
  });

  group('drawings', () {
    final trend = TrendLine(
      id: 'd2',
      a: ChartPoint(DateTime.utc(2024, 11, 24), 50000),
      b: ChartPoint(DateTime.utc(2024, 11, 25), 52000),
      alert: const Alert(repeat: AlertRepeat.everyTime),
    );
    const line = HorizontalLine(id: 'd1', price: 51000);

    test('nothing stored reads as no drawings', () async {
      expect(await SettingsStore().loadDrawings(), isEmpty);
    });

    test('drawings are saved per symbol and read back in order', () async {
      await SettingsStore().saveDrawings('BTCUSDT', [line, trend]);
      await SettingsStore().saveDrawings('ETHUSDT', const [
        HorizontalLine(id: 'd1', price: 3000),
      ]);
      final prefs = await SharedPreferences.getInstance();
      final json = jsonDecode(prefs.getString('drawings.BTCUSDT')!);
      expect((json as Map<String, dynamic>)['v'], 1);
      expect((json['drawings'] as List<dynamic>).length, 2);
      expect(await SettingsStore().loadDrawings(), {
        'BTCUSDT': [line, trend],
        'ETHUSDT': const [HorizontalLine(id: 'd1', price: 3000)],
      });
    });

    test('an empty list removes the key', () async {
      await SettingsStore().saveDrawings('BTCUSDT', [line]);
      await SettingsStore().saveDrawings('BTCUSDT', const []);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('drawings.BTCUSDT'), isFalse);
    });

    test('an unreadable key gives no drawings for that symbol only', () async {
      SharedPreferences.setMockInitialValues({
        'drawings.BTCUSDT': '{"v":1,"drawings":[{"id":"d1","type":"hline",'
            '"price":51000}]}',
        'drawings.ETHUSDT': 'not json',
        'drawings.SOLUSDT': '{"v":2,"drawings":[]}',
        'drawings.XRPUSDT': '{"v":1,"drawings":"none"}',
        'drawings.': '{"v":1,"drawings":[]}',
        'drawings.ADAUSDT': 7,
      });
      expect(await SettingsStore().loadDrawings(), {
        'BTCUSDT': [line],
      });
    });

    test('an unreadable entry is skipped, the others kept', () async {
      SharedPreferences.setMockInitialValues({
        'drawings.BTCUSDT': '{"v":1,"drawings":['
            '{"id":"d1","type":"hline","price":51000},'
            '{"id":"d2","type":"circle"},'
            '{"id":"d3","type":"hline","price":-1},'
            '{"id":"d4","type":"hline","price":52000}]}',
      });
      expect(await SettingsStore().loadDrawings(), {
        'BTCUSDT': const [line, HorizontalLine(id: 'd4', price: 52000)],
      });
    });

    test('styles of every kind are saved and read back (013)', () async {
      const red = DrawingStyle(color: 0xFFE91E63, size: 3);
      const green = DrawingStyle(color: 0xFF4CAF50, size: 2);
      final styled = <Drawing>[
        line.withStyle(red),
        trend.withStyle(green),
        FibRetracement(
          id: 'd3',
          first: ChartPoint(DateTime.utc(2024, 11, 20), 60000),
          second: ChartPoint(DateTime.utc(2024, 11, 22), 50000),
          style: red,
        ),
        TextNote(
          id: 'd4',
          at: ChartPoint(DateTime.utc(2024, 11, 23), 55000),
          text: 'note',
          style: green,
        ),
      ];
      await SettingsStore().saveDrawings('BTCUSDT', styled);
      expect(await SettingsStore().loadDrawings(), {'BTCUSDT': styled});
    });

    test('drawings stored before 013 read with the default style', () async {
      SharedPreferences.setMockInitialValues({
        'drawings.BTCUSDT': '{"v":1,"drawings":['
            '{"id":"d1","type":"hline","price":51000},'
            '{"id":"d4","type":"text","at":{"t":1732320000000,"p":55000},'
            '"text":"note"}]}',
      });
      final drawings = (await SettingsStore().loadDrawings())['BTCUSDT']!;
      expect(drawings.first, line);
      expect(drawings.last.style, DrawingStyle.noteDefault);
    });

    test('an unreadable style keeps the drawing and its neighbours', () async {
      SharedPreferences.setMockInitialValues({
        'drawings.BTCUSDT': '{"v":1,"drawings":['
            '{"id":"d1","type":"hline","price":51000,"style":"loud"},'
            '{"id":"d4","type":"hline","price":52000,'
            '"style":{"color":4293467747,"size":2}}]}',
      });
      expect(await SettingsStore().loadDrawings(), {
        'BTCUSDT': const [
          line,
          HorizontalLine(
            id: 'd4',
            price: 52000,
            style: DrawingStyle(color: 0xFFE91E63, size: 2),
          ),
        ],
      });
    });
  });

  group('remembered drawing styles (013)', () {
    test('every kind is saved and read back', () async {
      const styles = {
        DrawingKind.hline: DrawingStyle(color: 0xFFE91E63, size: 3),
        DrawingKind.trend: DrawingStyle(color: 0xFF4CAF50, size: 2),
        DrawingKind.fib: DrawingStyle(color: 0xFF42A5F5, size: 1),
        DrawingKind.text: DrawingStyle(color: 0xFFE91E63, size: 0),
      };
      await SettingsStore().saveDrawingStyles(styles);
      final prefs = await SharedPreferences.getInstance();
      final json = jsonDecode(prefs.getString('drawingStyles')!);
      expect((json as Map<String, dynamic>)['v'], 1);
      expect(await SettingsStore().loadDrawingStyles(), styles);
    });

    test('nothing stored, wrong version or not a map read as empty', () async {
      expect(await SettingsStore().loadDrawingStyles(), isEmpty);
      for (final value in [
        '{"v":2,"trend":{"color":4293467747,"size":2}}',
        '[1,2]',
        'not json',
        '"trend"',
      ]) {
        SharedPreferences.setMockInitialValues({'drawingStyles': value});
        expect(
          await SettingsStore().loadDrawingStyles(),
          isEmpty,
          reason: value,
        );
      }
    });

    test('an unreadable kind is left out, the others read', () async {
      SharedPreferences.setMockInitialValues({
        'drawingStyles': '{"v":1,"hline":"loud","circle":{"size":1},'
            '"trend":{"color":4293467747,"size":2}}',
      });
      expect(await SettingsStore().loadDrawingStyles(), {
        DrawingKind.trend: const DrawingStyle(color: 0xFFE91E63, size: 2),
      });
    });
  });

  group('moon phase marks (023)', () {
    test('saved and read back under moonPhases', () async {
      expect(await SettingsStore().loadMoonPhases(), isNull);
      await SettingsStore().saveMoonPhases(true);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('moonPhases'), isTrue);
      expect(await SettingsStore().loadMoonPhases(), isTrue);
      await SettingsStore().saveMoonPhases(false);
      expect(await SettingsStore().loadMoonPhases(), isFalse);
    });

    test('a value that is not a bool reads as null', () async {
      for (final Object stored in ['true', 1, 0.5]) {
        SharedPreferences.setMockInitialValues({'moonPhases': stored});
        expect(
          await SettingsStore().loadMoonPhases(),
          isNull,
          reason: 'stored $stored',
        );
      }
    });
  });

  group('vertical lines (026)', () {
    test('a vline entry round trips with the other drawings', () async {
      final drawings = <Drawing>[
        const HorizontalLine(id: 'd1', price: 51000),
        VerticalLine(id: 'd2', time: DateTime.utc(2024, 11, 5, 13)),
        VerticalLine(
          id: 'd3',
          time: DateTime.utc(2024, 11, 6),
          style: const DrawingStyle(color: 0xFFE91E63, size: 2),
        ),
      ];
      await SettingsStore().saveDrawings('BTCUSDT', drawings);
      expect((await SettingsStore().loadDrawings())['BTCUSDT'], drawings);
    });

    test('drawingStyles keeps a vline style', () async {
      const style = DrawingStyle(color: 0xFFE91E63, size: 3);
      await SettingsStore().saveDrawingStyles({DrawingKind.vline: style});
      expect(await SettingsStore().loadDrawingStyles(), {
        DrawingKind.vline: style,
      });
    });
  });

  group('date lines (025)', () {
    test('saved and read back under dateLines', () async {
      expect(await SettingsStore().loadDateLines(), isNull);
      await SettingsStore().saveDateLines(true);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('dateLines'), isTrue);
      expect(await SettingsStore().loadDateLines(), isTrue);
      await SettingsStore().saveDateLines(false);
      expect(await SettingsStore().loadDateLines(), isFalse);
    });

    test('a value that is not a bool reads as null', () async {
      for (final Object stored in ['true', 1, 0.5]) {
        SharedPreferences.setMockInitialValues({'dateLines': stored});
        expect(
          await SettingsStore().loadDateLines(),
          isNull,
          reason: 'stored $stored',
        );
      }
    });
  });

  group('pane heights (028)', () {
    test('saved and read back under paneHeights', () async {
      expect(await SettingsStore().loadPaneHeights(), isNull);
      final heights = PaneHeights({ChartPane.rsi: 0.22, ChartPane.mvrv: 0.1});
      await SettingsStore().savePaneHeights(heights);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('paneHeights'), isNotNull);
      expect(await SettingsStore().loadPaneHeights(), heights);
      await SettingsStore().savePaneHeights(PaneHeights.empty);
      expect(await SettingsStore().loadPaneHeights(), PaneHeights.empty);
    });

    test('an unreadable value reads as null (P3)', () async {
      for (final Object stored in [
        'not json',
        '[1, 2]',
        '{"v": 2, "shares": {}}',
        '{"v": 1}',
        7,
        true,
      ]) {
        SharedPreferences.setMockInitialValues({'paneHeights': stored});
        expect(
          await SettingsStore().loadPaneHeights(),
          isNull,
          reason: 'stored $stored',
        );
      }
    });

    test('a bad entry is dropped, the others kept (P3)', () async {
      SharedPreferences.setMockInitialValues({
        'paneHeights': '{"v": 1, "shares": {"rsi": 0.2, "macd": 0.9}}',
      });
      expect(
        await SettingsStore().loadPaneHeights(),
        PaneHeights({ChartPane.rsi: 0.2}),
      );
    });
  });

  group('coin icons (017)', () {
    const svg =
        '<svg xmlns="http://www.w3.org/2000/svg"><path d="M0 0"/></svg>';

    test('an icon round-trips under coinIcon.<COIN>', () async {
      expect(await SettingsStore().loadCoinIcon('BTC'), isNull);
      expect(await SettingsStore().saveCoinIcon('BTC', svg), isTrue);
      expect(await SettingsStore().loadCoinIcon('BTC'), svg);
      expect(await SettingsStore().loadCoinIcon('ETH'), isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(
          jsonDecode(prefs.getString('coinIcon.BTC')!), {'v': 1, 'svg': svg});
    });

    test('unreadable, other versions and non-SVG icons count as absent',
        () async {
      for (final value in [
        'not json',
        '[1]',
        jsonEncode({'v': 2, 'svg': svg}),
        '{"v":1,"svg":42}',
        '{"v":1,"svg":"<html></html>"}',
        '{"v":1}',
      ]) {
        SharedPreferences.setMockInitialValues({'coinIcon.BTC': value});
        expect(await SettingsStore().loadCoinIcon('BTC'), isNull,
            reason: value);
      }
      SharedPreferences.setMockInitialValues({'coinIcon.BTC': 7});
      expect(await SettingsStore().loadCoinIcon('BTC'), isNull);
    });

    test('misses round-trip as UTC moments under coinIconMisses', () async {
      final at = DateTime.utc(2026, 11, 29, 8, 30);
      expect(await SettingsStore().loadCoinIconMisses(), isEmpty);
      expect(
        await SettingsStore().saveCoinIconMisses({'KAS': at, 'XYZ': at}),
        isTrue,
      );
      expect(
          await SettingsStore().loadCoinIconMisses(), {'KAS': at, 'XYZ': at});
      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString('coinIconMisses')!), {
        'v': 1,
        'KAS': at.millisecondsSinceEpoch,
        'XYZ': at.millisecondsSinceEpoch,
      });
    });

    test('an empty miss map removes the key', () async {
      await SettingsStore()
          .saveCoinIconMisses({'KAS': DateTime.utc(2026, 11, 29)});
      expect(await SettingsStore().saveCoinIconMisses({}), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('coinIconMisses'), isFalse);
    });

    test('unreadable misses read as empty; a bad entry is left out', () async {
      for (final value in ['not json', '[1]', '{"v":2,"KAS":1}', '"x"']) {
        SharedPreferences.setMockInitialValues({'coinIconMisses': value});
        expect(await SettingsStore().loadCoinIconMisses(), isEmpty,
            reason: value);
      }
      SharedPreferences.setMockInitialValues({
        'coinIconMisses': '{"v":1,"KAS":"soon","XYZ":1000}',
      });
      expect(await SettingsStore().loadCoinIconMisses(), {
        'XYZ': DateTime.fromMillisecondsSinceEpoch(1000, isUtc: true),
      });
    });

    test('a failing storage returns false and reads nothing', () async {
      final store =
          SettingsStore(preferences: () async => _BrokenPreferences());
      expect(await store.saveCoinIcon('BTC', svg), isFalse);
      expect(
        await store.saveCoinIconMisses({'KAS': DateTime.utc(2026)}),
        isFalse,
      );
      expect(await store.saveCoinIconMisses({}), isFalse);
      expect(await store.loadCoinIcon('BTC'), isNull);
      expect(await store.loadCoinIconMisses(), isEmpty);
    });
  });

  group('holder supply (029)', () {
    final series = HolderSeries(
      coin: HolderCoin.btc,
      form: HolderForm.holdingTime,
      days: [
        HolderDay(DateTime.utc(2026, 12, 7), const [14180000.5, 5742000.25]),
        HolderDay(DateTime.utc(2026, 12, 8), const [14180396.8, 5742351.9]),
      ],
    );

    test('a series round-trips under holders.<coin>.<form>', () async {
      expect(await SettingsStore().saveHolderSeries(series), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString('holders.btc.holdingTime')!), {
        'v': 1,
        'coin': 'btc',
        'form': 'holdingTime',
        'days': [
          ['2026-12-07', 14180000.5, 5742000.25],
          ['2026-12-08', 14180396.8, 5742351.9],
        ],
      });
      expect(
        await SettingsStore()
            .loadHolderSeries(HolderCoin.btc, HolderForm.holdingTime),
        series,
      );
      expect(
        await SettingsStore()
            .loadHolderSeries(HolderCoin.btc, HolderForm.holdingAmount),
        isNull,
      );
    });

    test('unreadable or mismatched series read as null', () async {
      for (final Object value in [
        'not json',
        '[]',
        '{"v":2,"coin":"btc","form":"holdingTime","days":[]}',
        // Another coin or form than the key names.
        '{"v":1,"coin":"eth","form":"holdingTime","days":[]}',
        '{"v":1,"coin":"btc","form":"holdingAmount","days":[]}',
        7,
      ]) {
        SharedPreferences.setMockInitialValues(
            {'holders.btc.holdingTime': value});
        expect(
          await SettingsStore()
              .loadHolderSeries(HolderCoin.btc, HolderForm.holdingTime),
          isNull,
          reason: '$value',
        );
      }
    });

    test('request times round-trip as UTC ms under holdersRequests', () async {
      final times = [
        DateTime.utc(2026, 12, 11, 1, 30),
        DateTime.utc(2026, 12, 11, 2, 45, 10),
      ];
      expect(await SettingsStore().saveHolderRequests(times), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString('holdersRequests')!), {
        'v': 1,
        't': [for (final t in times) t.millisecondsSinceEpoch],
      });
      expect(await SettingsStore().loadHolderRequests(), times);
      expect((await SettingsStore().loadHolderRequests()).first.isUtc, isTrue);
    });

    test('unreadable request times read as empty; bad entries left out',
        () async {
      expect(await SettingsStore().loadHolderRequests(), isEmpty);
      for (final Object value in ['x', '{"v":2,"t":[1]}', '{"v":1}', 3]) {
        SharedPreferences.setMockInitialValues({'holdersRequests': value});
        expect(await SettingsStore().loadHolderRequests(), isEmpty,
            reason: '$value');
      }
      SharedPreferences.setMockInitialValues(
          {'holdersRequests': '{"v":1,"t":[1000,"soon",2.5,2000]}'});
      expect(await SettingsStore().loadHolderRequests(), [
        DateTime.fromMillisecondsSinceEpoch(1000, isUtc: true),
        DateTime.fromMillisecondsSinceEpoch(2000, isUtc: true),
      ]);
    });

    test('last tries round-trip per series under holdersAttempts', () async {
      final attempts = {
        (HolderCoin.btc, HolderForm.holdingTime): DateTime.utc(2026, 12, 11, 3),
        (HolderCoin.eth, HolderForm.holdingTime):
            DateTime.utc(2026, 12, 11, 4, 5),
      };
      expect(await SettingsStore().saveHolderAttempts(attempts), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString('holdersAttempts')!), {
        'v': 1,
        'btc.holdingTime': DateTime.utc(2026, 12, 11, 3).millisecondsSinceEpoch,
        'eth.holdingTime':
            DateTime.utc(2026, 12, 11, 4, 5).millisecondsSinceEpoch,
      });
      final loaded = await SettingsStore().loadHolderAttempts();
      expect(loaded, attempts);
      expect(loaded.values.every((t) => t.isUtc), isTrue);
    });

    test('unreadable last tries read as empty; bad entries left out', () async {
      expect(await SettingsStore().loadHolderAttempts(), isEmpty);
      for (final Object value in ['x', '{"v":2,"btc.holdingTime":1}', 3]) {
        SharedPreferences.setMockInitialValues({'holdersAttempts': value});
        expect(await SettingsStore().loadHolderAttempts(), isEmpty,
            reason: '$value');
      }
      SharedPreferences.setMockInitialValues({
        'holdersAttempts': '{"v":1,"btc.holdingAmount":1000,'
            '"sol.holdingTime":2000,"btc.holdingTime":"soon",'
            '"eth.holdingAmount":3000,"btc":4000}',
      });
      expect(await SettingsStore().loadHolderAttempts(), {
        (HolderCoin.btc, HolderForm.holdingAmount):
            DateTime.fromMillisecondsSinceEpoch(1000, isUtc: true),
        // ETH has no balance form, but the key names a known coin and form.
        (HolderCoin.eth, HolderForm.holdingAmount):
            DateTime.fromMillisecondsSinceEpoch(3000, isUtc: true),
      });
    });

    test('a failing storage returns false and reads nothing', () async {
      final store =
          SettingsStore(preferences: () async => _BrokenPreferences());
      expect(
        await store.saveHolderAttempts(
            {(HolderCoin.btc, HolderForm.holdingTime): DateTime.utc(2026)}),
        isFalse,
      );
      expect(await store.loadHolderAttempts(), isEmpty);
      expect(await store.saveHolderSeries(series), isFalse);
      expect(await store.saveHolderRequests([DateTime.utc(2026)]), isFalse);
      expect(
        await store.loadHolderSeries(HolderCoin.btc, HolderForm.holdingTime),
        isNull,
      );
      expect(await store.loadHolderRequests(), isEmpty);
    });
  });
}

/// Preferences whose every call throws, as a full web storage throws on
/// writes (017 research D12).
class _BrokenPreferences implements SharedPreferences {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('QuotaExceededError');
}
