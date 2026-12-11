import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/indicators/volume_delta.dart';
import 'package:fin_chart/models/alert.dart';
import 'package:fin_chart/l10n/app_strings_zh_hant.dart';
import 'package:fin_chart/models/app_language.dart';
import 'package:fin_chart/models/bollinger_config.dart';
import 'package:fin_chart/models/cvd_config.dart';
import 'package:fin_chart/models/delta_config.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:fin_chart/models/holder_supply.dart';
import 'package:fin_chart/models/holder_supply_config.dart';
import 'package:fin_chart/models/indicator_config.dart';
import 'package:fin_chart/models/list_sort.dart';
import 'package:fin_chart/models/listing.dart';
import 'package:fin_chart/models/macd_config.dart';
import 'package:fin_chart/models/mvrv_config.dart';
import 'package:fin_chart/models/pane_heights.dart';
import 'package:fin_chart/models/pane_order.dart';
import 'package:fin_chart/models/remembered_view.dart';
import 'package:fin_chart/models/rsi_config.dart';
import 'package:fin_chart/models/stablecoin_config.dart';
import 'package:fin_chart/models/volume_config.dart';
import 'package:fin_chart/models/watch_group.dart';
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

  group('groups', () {
    const four = ['BTCUSDT', 'ETHUSDT', 'SOLUSDT', 'XRPUSDT'];
    const g1 = ListId.group('g1');
    const g2 = ListId.group('g2');
    const byChange = ListSort(SortKey.change, descending: true);

    Future<AppState> loadFour() async {
      SharedPreferences.setMockInitialValues({'watchlist': four});
      return loadState();
    }

    /// [four] with the stored values [values].
    Future<AppState> loadWith(Map<String, Object> values) async {
      SharedPreferences.setMockInitialValues({'watchlist': four, ...values});
      return loadState();
    }

    test('createGroup adds an empty group with the next id and shows it',
        () async {
      final state = await loadFour();
      var notified = 0;
      state.addListener(() => notified++);
      final created = await state.createGroup('  Majors ');
      expect((created.error, created.id), (null, 'g1'));
      expect(state.groups, [const WatchGroup(id: 'g1', name: 'Majors')]);
      expect(state.shownList, g1);
      expect(state.symbolsOf(g1), isEmpty);
      expect(notified, 1);
      expect((await state.createGroup('Watching')).id, 'g2');
      expect(state.shownList, g2);

      final reloaded = await loadState();
      expect(reloaded.groups, state.groups);
      expect(reloaded.shownList, g2);
      expect(reloaded.watchlist, four);
    });

    test('refused names return their error and change nothing', () async {
      final state = await loadFour();
      await state.createGroup('Majors');
      var notified = 0;
      state.addListener(() => notified++);
      for (final (name, error) in [
        ('  ', GroupNameError.empty),
        ('a' * 41, GroupNameError.tooLong),
        ('MAJORS', GroupNameError.duplicate),
        ('all', GroupNameError.duplicate),
        (const AppStringsZhHant().listAll, GroupNameError.duplicate),
      ]) {
        final created = await state.createGroup(name);
        expect((created.error, created.id), (error, null), reason: name);
      }
      expect(state.groups, hasLength(1));
      expect(state.shownList, g1);
      expect(notified, 0);
    });

    test('renameGroup keeps the id, symbols and sort', () async {
      final state = await loadFour();
      await state.createGroup('Majors');
      await state.createGroup('Watching');
      await state.setGroupMembership('BTCUSDT', 'g1', true);
      await state.setSort(g1, byChange);
      expect(await state.renameGroup('g1', ' Large caps '), isNull);
      expect(
        state.groups.first,
        const WatchGroup(id: 'g1', name: 'Large caps', symbols: ['BTCUSDT']),
      );
      expect(state.sortOf(g1), byChange);
      expect(await state.renameGroup('g1', 'LARGE CAPS'), isNull);
      expect(state.groups.first.name, 'LARGE CAPS');
      expect(
          await state.renameGroup('g1', 'watching'), GroupNameError.duplicate);
      expect(await state.renameGroup('g1', ''), GroupNameError.empty);
      expect(state.groups.first.name, 'LARGE CAPS');
      expect((await loadState()).groups.first.name, 'LARGE CAPS');
    });

    test('deleteGroup removes the group and its sort and shows All', () async {
      final state = await loadFour();
      await state.createGroup('Majors');
      await state.setGroupMembership('BTCUSDT', 'g1', true);
      await state.setSort(g1, byChange);
      expect(await state.deleteGroup('g1'), isTrue);
      expect(state.groups, isEmpty);
      expect(state.shownList, ListId.all);
      expect(state.sortOf(g1), ListSort.manual);
      expect(state.watchlist, four);
      expect(await state.deleteGroup('g1'), isFalse);

      final reloaded = await loadState();
      expect(reloaded.groups, isEmpty);
      expect(reloaded.shownList, ListId.all);
      expect((await state.createGroup('New')).id, 'g1');
      expect(reloaded.sortOf(g1), ListSort.manual);
    });

    test('deleting a hidden group keeps the shown list', () async {
      final state = await loadFour();
      await state.createGroup('Majors');
      await state.createGroup('Watching');
      expect(await state.deleteGroup('g1'), isTrue);
      expect(state.shownList, g2);
      expect(state.groups.map((g) => g.id), ['g2']);
    });

    test('setGroupMembership adds to and removes from groups', () async {
      final state = await loadFour();
      await state.createGroup('Majors');
      await state.createGroup('Watching');
      expect(await state.setGroupMembership('BTCUSDT', 'g1', true), isTrue);
      expect(await state.setGroupMembership('ETHUSDT', 'g1', true), isTrue);
      expect(await state.setGroupMembership('BTCUSDT', 'g2', true), isTrue);
      expect(state.symbolsOf(g1), ['BTCUSDT', 'ETHUSDT']);
      expect(state.symbolsOf(g2), ['BTCUSDT']);
      expect(state.watchlist, four);

      var notified = 0;
      state.addListener(() => notified++);
      expect(await state.setGroupMembership('BTCUSDT', 'g1', true), isTrue);
      expect(await state.setGroupMembership('SOLUSDT', 'g1', false), isTrue);
      expect(notified, 0);
      expect(await state.setGroupMembership('BTCUSDT', 'g9', true), isFalse);
      expect(await state.setGroupMembership('DOGEUSDT', 'g1', true), isFalse);
      expect(notified, 0);

      expect(await state.setGroupMembership('BTCUSDT', 'g1', false), isTrue);
      expect(state.symbolsOf(g1), ['ETHUSDT']);
      expect(state.symbolsOf(g2), ['BTCUSDT']);
      expect((await loadState()).symbolsOf(g2), ['BTCUSDT']);
    });

    test('addSymbol with a group adds to the watchlist and the group',
        () async {
      final state = await loadFour();
      await state.createGroup('Majors');
      expect(await state.addSymbol('adausdt', groupId: 'g1'), isTrue);
      expect(state.watchlist, [...four, 'ADAUSDT']);
      expect(state.symbolsOf(g1), ['ADAUSDT']);
      expect(await state.addSymbol('BTCUSDT', groupId: 'g1'), isTrue);
      expect(state.watchlist, [...four, 'ADAUSDT']);
      expect(state.symbolsOf(g1), ['ADAUSDT', 'BTCUSDT']);
      expect(await state.addSymbol('BTCUSDT', groupId: 'g1'), isFalse);
      expect(await state.addSymbol('DOGEUSDT', groupId: 'g9'), isFalse);
      expect(state.watchlist, isNot(contains('DOGEUSDT')));
      expect(await state.addSymbol('BTCUSDT'), isFalse);

      final reloaded = await loadState();
      expect(reloaded.symbolsOf(g1), ['ADAUSDT', 'BTCUSDT']);
    });

    test('removeFromGroup keeps the symbol elsewhere; removeSymbol does not',
        () async {
      final state = await loadFour();
      await state.createGroup('Majors');
      await state.createGroup('Watching');
      await state.setGroupMembership('BTCUSDT', 'g1', true);
      await state.setGroupMembership('BTCUSDT', 'g2', true);
      expect(await state.removeFromGroup('g1', 'BTCUSDT'), isTrue);
      expect(state.symbolsOf(g1), isEmpty);
      expect(state.symbolsOf(g2), ['BTCUSDT']);
      expect(state.watchlist, four);
      expect(await state.removeFromGroup('g1', 'BTCUSDT'), isFalse);
      expect(await state.removeFromGroup('g9', 'BTCUSDT'), isFalse);

      await state.removeSymbol('BTCUSDT');
      expect(state.watchlist, isNot(contains('BTCUSDT')));
      expect(state.symbolsOf(g2), isEmpty);
      final reloaded = await loadState();
      expect(reloaded.symbolsOf(g2), isEmpty);
    });

    test('a group has its own manual order and sort', () async {
      final state = await loadFour();
      await state.createGroup('Majors');
      for (final symbol in ['BTCUSDT', 'ETHUSDT', 'SOLUSDT']) {
        await state.setGroupMembership(symbol, 'g1', true);
      }
      expect(await state.moveSymbol(g1, 'SOLUSDT', 0), isTrue);
      expect(state.symbolsOf(g1), ['SOLUSDT', 'BTCUSDT', 'ETHUSDT']);
      expect(state.watchlist, four);
      expect(await state.moveSymbol(g1, 'XRPUSDT', 0), isFalse);
      expect(await state.setSort(g1, byChange), isTrue);
      expect(state.sortOf(g1), byChange);
      expect(state.sortOf(ListId.all), ListSort.manual);
      expect(await state.moveSymbol(g1, 'BTCUSDT', 0), isFalse);

      final reloaded = await loadState();
      expect(reloaded.symbolsOf(g1), ['SOLUSDT', 'BTCUSDT', 'ETHUSDT']);
      expect(reloaded.sortOf(g1), byChange);
    });

    test('showList shows existing lists only', () async {
      final state = await loadFour();
      await state.createGroup('Majors');
      expect(await state.showList(ListId.all), isTrue);
      expect(state.shownList, ListId.all);
      expect(await state.showList(g2), isFalse);
      expect(state.shownList, ListId.all);
      expect(await state.showList(g1), isTrue);
      expect((await loadState()).shownList, g1);
    });

    test('load drops unknown and repeated group symbols and bad groups',
        () async {
      final state = await loadWith({
        'groups': '{"v":1,"groups":['
            '{"id":"g1","name":"Majors",'
            '"symbols":["BTCUSDT","DOGEUSDT","BTCUSDT","ETHUSDT"]},'
            '{"id":"g2","name":"","symbols":[]},'
            '{"id":"g3","name":"majors","symbols":[]},'
            '{"id":"g4","name":"Watching","symbols":["XRPUSDT"]}]}',
      });
      expect(state.groups, [
        const WatchGroup(
          id: 'g1',
          name: 'Majors',
          symbols: ['BTCUSDT', 'ETHUSDT'],
        ),
        const WatchGroup(id: 'g4', name: 'Watching', symbols: ['XRPUSDT']),
      ]);
      expect((await state.createGroup('New')).id, 'g5');
    });

    test('the shown list and sorts of missing groups are dropped', () async {
      final state = await loadWith({
        'groups': '{"v":1,"groups":[{"id":"g1","name":"Majors","symbols":[]}]}',
        'listSorts': '{"v":1,"sorts":{"g1":"name-asc","g9":"price-asc"}}',
        'shownList': 'g9',
      });
      expect(state.shownList, ListId.all);
      expect(state.sortOf(g1), const ListSort(SortKey.name));
      expect(
        state.sortOf(const ListId.group('g9')),
        ListSort.manual,
      );
      final shown = await loadWith({
        'groups': '{"v":1,"groups":[{"id":"g1","name":"Majors","symbols":[]}]}',
        'shownList': 'g1',
      });
      expect(shown.shownList, g1);
    });

    test('each unreadable key keeps the others and the watchlist', () async {
      final noGroups = await loadWith({
        'groups': '{',
        'listSorts': '{"v":1,"sorts":{"all":"name-desc"}}',
        'shownList': 'g1',
      });
      expect(noGroups.watchlist, four);
      expect(noGroups.groups, isEmpty);
      expect(noGroups.shownList, ListId.all);
      expect(
        noGroups.sortOf(ListId.all),
        const ListSort(SortKey.name, descending: true),
      );

      final noSorts = await loadWith({
        'groups': '{"v":1,"groups":[{"id":"g1","name":"Majors",'
            '"symbols":["BTCUSDT"]}]}',
        'listSorts': '[',
        'shownList': 'g1',
      });
      expect(noSorts.watchlist, four);
      expect(noSorts.symbolsOf(g1), ['BTCUSDT']);
      expect(noSorts.shownList, g1);
      expect(noSorts.sortOf(ListId.all), ListSort.manual);

      final noShown = await loadWith({
        'groups': '{"v":1,"groups":[{"id":"g1","name":"Majors",'
            '"symbols":[]}]}',
        'shownList': 42,
      });
      expect(noShown.groups, hasLength(1));
      expect(noShown.shownList, ListId.all);
    });
  });

  group('order and sort', () {
    const three = ['BTCUSDT', 'ETHUSDT', 'SOLUSDT'];
    const byChange = ListSort(SortKey.change, descending: true);

    Future<AppState> loadThree() async {
      SharedPreferences.setMockInitialValues({'watchlist': three});
      return loadState();
    }

    test('the manual order of All is the watchlist', () async {
      final state = await loadThree();
      expect(state.symbolsOf(ListId.all), three);
      expect(state.sortOf(ListId.all), ListSort.manual);
    });

    test('moveSymbol reorders, notifies once and persists', () async {
      final state = await loadThree();
      var notified = 0;
      state.addListener(() => notified++);
      expect(await state.moveSymbol(ListId.all, 'SOLUSDT', 0), isTrue);
      expect(state.watchlist, ['SOLUSDT', 'BTCUSDT', 'ETHUSDT']);
      expect(notified, 1);
      expect(await state.moveSymbol(ListId.all, 'SOLUSDT', 2), isTrue);
      expect(state.watchlist, ['BTCUSDT', 'ETHUSDT', 'SOLUSDT']);
      expect(await state.moveSymbol(ListId.all, 'BTCUSDT', 1), isTrue);
      final reloaded = await loadState();
      expect(reloaded.watchlist, ['ETHUSDT', 'BTCUSDT', 'SOLUSDT']);
    });

    test('a move to the same place changes nothing', () async {
      final state = await loadThree();
      var notified = 0;
      state.addListener(() => notified++);
      expect(await state.moveSymbol(ListId.all, 'ETHUSDT', 1), isTrue);
      expect(state.watchlist, three);
      expect(notified, 0);
    });

    test('invalid moves return false and change nothing', () async {
      final state = await loadThree();
      var notified = 0;
      state.addListener(() => notified++);
      expect(await state.moveSymbol(ListId.all, 'BTCUSDT', -1), isFalse);
      expect(await state.moveSymbol(ListId.all, 'BTCUSDT', 3), isFalse);
      expect(await state.moveSymbol(ListId.all, 'XRPUSDT', 0), isFalse);
      expect(
        await state.moveSymbol(const ListId.group('g1'), 'BTCUSDT', 0),
        isFalse,
      );
      await state.setSort(ListId.all, byChange);
      notified = 0;
      expect(await state.moveSymbol(ListId.all, 'SOLUSDT', 0), isFalse);
      expect(state.watchlist, three);
      expect(notified, 0);
    });

    test('setSort persists, survives a load and keeps the manual order',
        () async {
      final state = await loadThree();
      var notified = 0;
      state.addListener(() => notified++);
      expect(await state.setSort(ListId.all, byChange), isTrue);
      expect(state.sortOf(ListId.all), byChange);
      expect(notified, 1);
      expect(state.watchlist, three);
      final reloaded = await loadState();
      expect(reloaded.sortOf(ListId.all), byChange);
      expect(reloaded.watchlist, three);
      expect(await reloaded.setSort(ListId.all, ListSort.manual), isTrue);
      expect((await loadState()).sortOf(ListId.all), ListSort.manual);
    });

    test('an unchanged sort neither notifies nor writes', () async {
      final state = await loadThree();
      await state.setSort(ListId.all, byChange);
      var notified = 0;
      state.addListener(() => notified++);
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('listSorts');
      expect(await state.setSort(ListId.all, byChange), isTrue);
      expect(notified, 0);
      expect(prefs.containsKey('listSorts'), isFalse);
    });

    test('an unknown group has no symbols and takes no sort', () async {
      final state = await loadThree();
      const group = ListId.group('g1');
      expect(state.symbolsOf(group), isEmpty);
      expect(state.sortOf(group), ListSort.manual);
      expect(await state.setSort(group, byChange), isFalse);
      expect(state.sortOf(group), ListSort.manual);
    });

    test('stored sorts of lists that do not exist are dropped', () async {
      SharedPreferences.setMockInitialValues({
        'watchlist': three,
        'listSorts': '{"v":1,"sorts":{"all":"name-desc","g9":"name-asc"}}',
      });
      final state = await loadState();
      expect(state.sortOf(ListId.all),
          const ListSort(SortKey.name, descending: true));
      expect(state.sortOf(const ListId.group('g9')), ListSort.manual);
    });
  });

  group('remembered views', () {
    const view = RememberedView(visible: 40, rightGap: 2);

    test('a chart without a saved view has none', () async {
      final state = await loadState();
      expect(state.viewFor('BTCUSDT', '4h'), isNull);
    });

    test('a saved view is kept per symbol and interval, silently', () async {
      final state = await loadState();
      var notified = 0;
      state.addListener(() => notified++);
      await state.saveView('BTCUSDT', '4h', view);
      expect(state.viewFor('BTCUSDT', '4h'), view);
      expect(state.viewFor('BTCUSDT', '1d'), isNull);
      expect(state.viewFor('ETHUSDT', '4h'), isNull);
      expect(notified, 0);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('view.BTCUSDT.4h'), isNotNull);
      expect((await loadState()).viewFor('BTCUSDT', '4h'), view);
    });

    test('an unchanged view is not written again', () async {
      final state = await loadState();
      await state.saveView('BTCUSDT', '4h', view);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('view.BTCUSDT.4h', 'marker');
      await state.saveView('BTCUSDT', '4h', view);
      expect(prefs.getString('view.BTCUSDT.4h'), 'marker');
      await state.saveView('BTCUSDT', '4h', const RememberedView(visible: 41));
      expect(prefs.getString('view.BTCUSDT.4h'), isNot('marker'));
    });

    test('load() with 200 view entries reads all of them quickly', () async {
      SharedPreferences.setMockInitialValues({
        for (var i = 0; i < 100; i++) ...{
          'view.S$i.4h': '{"v":1,"visible":${20 + i},"rightGap":0}',
          'view.S$i.1d': '{"v":1,"visible":40,"rightGap":0,"lastTime":0}',
        },
        'view.BAD.4h': '{',
      });
      final state = AppState(SettingsStore());
      final watch = Stopwatch()..start();
      await state.load();
      watch.stop();
      expect(watch.elapsedMilliseconds, lessThan(100));
      expect(state.viewFor('S7', '4h'), const RememberedView(visible: 27));
      expect(
        state.viewFor('S99', '1d'),
        RememberedView(
          visible: 40,
          lastTime: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        ),
      );
      expect(state.viewFor('BAD', '4h'), isNull);
    });
  });

  group('per-symbol setups', () {
    const rsiOn = RsiConfig(enabled: true, period: 7);
    const macdOn = MacdConfig(enabled: true);
    const ma50 =
        IndicatorConfig(type: MaType.sma, period: 50, colorValue: 0xFFE91E63);

    test('changes on one symbol leave the others and the default', () async {
      final state = await loadState();
      final initial = state.defaultSetup;
      await state.setRsi('BTCUSDT', rsiOn);
      await state.setMacd('ETHUSDT', macdOn);
      await state.addIndicator('SOLUSDT', ma50);

      for (final s in [state, await loadState()]) {
        expect(s.setupFor('BTCUSDT').rsi, rsiOn);
        expect(s.setupFor('BTCUSDT').macd, initial.macd);
        expect(s.setupFor('ETHUSDT').macd, macdOn);
        expect(s.setupFor('ETHUSDT').rsi, initial.rsi);
        expect(
          s.setupFor('SOLUSDT').indicators.map((i) => i.label),
          ['MA50', 'MA100', 'MA200'],
        );
        expect(s.setupFor('BTCUSDT').indicators, initial.indicators);
        expect(s.defaultSetup, initial);
      }
    });

    test('opening a symbol copies the default once, silently', () async {
      final state = await loadState();
      var notified = 0;
      state.addListener(() => notified++);
      expect(state.hasOwnSetup('BTCUSDT'), isFalse);

      await state.openSymbol('BTCUSDT');
      expect(state.hasOwnSetup('BTCUSDT'), isTrue);
      expect(state.setupFor('BTCUSDT'), state.defaultSetup);
      expect(notified, 0);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('setup.BTCUSDT', 'marker');

      await state.openSymbol('BTCUSDT');
      expect(prefs.getString('setup.BTCUSDT'), 'marker');
      expect(notified, 0);
    });

    test('a change on a symbol without its own setup starts from the default',
        () async {
      SharedPreferences.setMockInitialValues({
        'rsi': '{"enabled":true,"period":7}',
      });
      final state = await loadState();
      await state.setMacd('NEWUSDT', macdOn);
      expect(state.setupFor('NEWUSDT').rsi, rsiOn);
      expect(state.setupFor('NEWUSDT').macd, macdOn);
      expect(state.defaultSetup.macd, MacdConfig.defaults);
    });

    test('legacy keys become the default and are not written again', () async {
      const legacy = '{"enabled":true,"period":7}';
      SharedPreferences.setMockInitialValues({'rsi': legacy});
      final state = await loadState();
      expect(state.defaultSetup.rsi, rsiOn);
      expect(state.setupFor('ETHUSDT').rsi, rsiOn);
      await state.setRsi('BTCUSDT', RsiConfig.defaults);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('rsi'), legacy);
      expect((await loadState()).defaultSetup.rsi, rsiOn);
    });

    test('an unreadable default setup gives the built-in defaults', () async {
      SharedPreferences.setMockInitialValues({
        'defaultSetup': '{',
        'rsi': '{"enabled":true,"period":7}',
      });
      expect((await loadState()).defaultSetup.rsi, RsiConfig.defaults);
    });

    test('an unreadable symbol setup falls back for that symbol only',
        () async {
      final state = await loadState();
      await state.setRsi('BTCUSDT', rsiOn);
      await state.setRsi('ETHUSDT', rsiOn);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('setup.ETHUSDT', '{');

      final reloaded = await loadState();
      expect(reloaded.setupFor('BTCUSDT').rsi, rsiOn);
      expect(reloaded.hasOwnSetup('ETHUSDT'), isFalse);
      expect(reloaded.setupFor('ETHUSDT'), reloaded.defaultSetup);
    });

    test('removing a symbol from the watchlist keeps its setup', () async {
      final state = await loadState();
      await state.setRsi('ETHUSDT', rsiOn);
      await state.removeSymbol('ETHUSDT');
      await state.addSymbol('ETHUSDT');
      expect(state.setupFor('ETHUSDT').rsi, rsiOn);
      expect((await loadState()).setupFor('ETHUSDT').rsi, rsiOn);
    });

    test('load() with 200 entries reads all of them quickly', () async {
      final first = await loadState();
      await first.setRsi('X', rsiOn);
      final prefs = await SharedPreferences.getInstance();
      final setupJson = prefs.getString('setup.X')!;
      SharedPreferences.setMockInitialValues({
        for (var i = 0; i < 200; i++) ...{
          'setup.S$i': setupJson,
          'view.S$i.4h': '{"v":1,"visible":40,"rightGap":0}',
        },
      });
      final state = AppState(SettingsStore());
      final watch = Stopwatch()..start();
      await state.load();
      watch.stop();
      expect(watch.elapsedMilliseconds, lessThan(100));
      expect(state.setupFor('S0').rsi, rsiOn);
      expect(state.setupFor('S199').rsi, rsiOn);
      expect(state.viewFor('S199', '4h'), const RememberedView(visible: 40));
    });
  });

  test('first launch uses the default watchlist and MA100, MA200', () async {
    final state = await loadState();
    expect(state.watchlist, AppState.defaultWatchlist);
    expect(state.setupFor('BTCUSDT').indicators.map((i) => i.label),
        ['MA100', 'MA200']);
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

  test('addSymbol takes listing keys of every market (018)', () async {
    final state = await loadState();
    for (final key in [
      'bybit-spot:KASUSDT',
      'bybit-perpetual:BTCUSDT',
      'hyperliquid-spot:HYPE/USDC',
      'hyperliquid-perpetual:kPEPE',
      'coinbase-spot:BTC-USD',
    ]) {
      expect(await state.addSymbol(key), isTrue, reason: key);
      expect(await state.addSymbol(key), isFalse, reason: '$key twice');
    }
    expect(state.watchlist, [
      'BTCUSDT',
      'ETHUSDT',
      'bybit-spot:KASUSDT',
      'bybit-perpetual:BTCUSDT',
      'hyperliquid-spot:HYPE/USDC',
      'hyperliquid-perpetual:kPEPE',
      'coinbase-spot:BTC-USD',
    ]);
    final reloaded = await loadState();
    expect(reloaded.watchlist, state.watchlist);
  });

  test('addSymbol rejects invalid listing keys and keeps the list', () async {
    final state = await loadState();
    for (final key in [
      'nope:BTCUSDT',
      'binance-spot:BTCUSDT',
      'bybit-spot:kasusdt',
      'coinbase-spot:BTCUSD',
      'hyperliquid-spot:HYPE',
      'BTC USDT',
    ]) {
      expect(await state.addSymbol(key), isFalse, reason: key);
    }
    expect(state.watchlist, ['BTCUSDT', 'ETHUSDT']);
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

    expect(await state.addIndicator('BTCUSDT', ma50), isTrue);
    expect(await state.addIndicator('BTCUSDT', ma50), isFalse);
    expect(await state.addIndicator('BTCUSDT', ema200), isTrue);
    expect(await state.addIndicator('BTCUSDT', invalid), isFalse);
    expect(
      state.setupFor('BTCUSDT').indicators.map((i) => i.label),
      ['MA50', 'MA100', 'MA200', 'EMA200'],
    );

    final reloaded = await loadState();
    expect(
      reloaded.setupFor('BTCUSDT').indicators,
      state.setupFor('BTCUSDT').indicators,
    );
  });

  test('removing a moving average is persisted', () async {
    final state = await loadState();
    await state.removeIndicator('BTCUSDT', 'sma-100');
    expect(state.setupFor('BTCUSDT').indicators.map((i) => i.label), ['MA200']);
    expect(
      (await loadState()).setupFor('BTCUSDT').indicators.map((i) => i.label),
      ['MA200'],
    );
  });

  group('reset and default', () {
    const rsiOn = RsiConfig(enabled: true, period: 7);
    const macdOn = MacdConfig(enabled: true);
    const view = RememberedView(visible: 40, rightGap: 2);

    test('resetting a symbol restores the default setup and forgets its views',
        () async {
      final state = await loadState();
      await state.setRsi('BTCUSDT', rsiOn);
      await state.saveView('BTCUSDT', '4h', view);
      await state.saveView('BTCUSDT', '1d', view);
      await state.setMacd('ETHUSDT', macdOn);
      await state.saveView('ETHUSDT', '4h', view);
      var notified = 0;
      state.addListener(() => notified++);

      await state.resetSymbol('BTCUSDT');
      expect(notified, 1);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('view.BTCUSDT.4h'), isNull);
      expect(prefs.getString('view.BTCUSDT.1d'), isNull);
      expect(prefs.getString('view.ETHUSDT.4h'), isNotNull);
      for (final s in [state, await loadState()]) {
        expect(s.setupFor('BTCUSDT'), s.defaultSetup);
        expect(s.viewFor('BTCUSDT', '4h'), isNull);
        expect(s.viewFor('BTCUSDT', '1d'), isNull);
        expect(s.setupFor('ETHUSDT').macd, macdOn);
        expect(s.viewFor('ETHUSDT', '4h'), view);
      }
    });

    test('making a default changes only the default', () async {
      final state = await loadState();
      await state.setRsi('BTCUSDT', rsiOn);
      await state.setMacd('ETHUSDT', macdOn);
      final btc = state.setupFor('BTCUSDT');
      var notified = 0;
      state.addListener(() => notified++);

      await state.makeDefault('ETHUSDT');
      expect(notified, 1);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('defaultSetup'), isNotNull);
      for (final s in [state, await loadState()]) {
        expect(s.defaultSetup.macd, macdOn);
        expect(s.setupFor('BTCUSDT'), btc);
        expect(s.setupFor('ETHUSDT').macd, macdOn);
      }
    });

    test('a symbol opened after a new default copies it', () async {
      final state = await loadState();
      await state.setMacd('ETHUSDT', macdOn);
      await state.makeDefault('ETHUSDT');

      await state.openSymbol('SOLUSDT');
      expect(state.setupFor('SOLUSDT').macd, macdOn);
      expect((await loadState()).setupFor('SOLUSDT').macd, macdOn);
    });

    test('a symbol opened before a new default keeps its copy', () async {
      final state = await loadState();
      final initial = state.defaultSetup;
      await state.openSymbol('BTCUSDT');
      await state.setMacd('ETHUSDT', macdOn);

      await state.makeDefault('ETHUSDT');
      for (final s in [state, await loadState()]) {
        expect(s.setupFor('BTCUSDT'), initial);
      }
    });

    test('making an unchanged default does not notify', () async {
      final state = await loadState();
      await state.openSymbol('BTCUSDT');
      var notified = 0;
      state.addListener(() => notified++);

      await state.makeDefault('BTCUSDT');
      expect(notified, 0);
    });
  });

  group('MACD settings', () {
    test('defaults to hidden 12 / 26 / 9', () async {
      final state = await loadState();
      expect(state.setupFor('BTCUSDT').macd, MacdConfig.defaults);
      expect(state.setupFor('BTCUSDT').macd.enabled, isFalse);
      expect(state.setupFor('BTCUSDT').macd.label, 'MACD(12, 26, 9)');
    });

    test('enabling and changing parameters is persisted', () async {
      final state = await loadState();
      const custom = MacdConfig(enabled: true, fast: 8, slow: 21, signal: 5);
      expect(await state.setMacd('BTCUSDT', custom), isTrue);
      expect(state.setupFor('BTCUSDT').macd, custom);
      expect((await loadState()).setupFor('BTCUSDT').macd, custom);
    });

    test('rejects invalid parameters and keeps previous settings', () async {
      final state = await loadState();
      const fastNotShorter = MacdConfig(enabled: true, fast: 26, slow: 26);
      const zeroSignal = MacdConfig(enabled: true, signal: 0);
      const tooLong = MacdConfig(enabled: true, slow: 1000);
      expect(await state.setMacd('BTCUSDT', fastNotShorter), isFalse);
      expect(await state.setMacd('BTCUSDT', zeroSignal), isFalse);
      expect(await state.setMacd('BTCUSDT', tooLong), isFalse);
      expect(state.setupFor('BTCUSDT').macd, MacdConfig.defaults);
    });

    test('corrupted saved data falls back to defaults', () async {
      SharedPreferences.setMockInitialValues({'macd': 'not json'});
      expect((await loadState()).setupFor('BTCUSDT').macd, MacdConfig.defaults);

      SharedPreferences.setMockInitialValues({
        'macd': '{"enabled":true,"fast":30,"slow":10,"signal":9}',
      });
      expect((await loadState()).setupFor('BTCUSDT').macd, MacdConfig.defaults);
    });

    test('notifies only when settings actually change', () async {
      final state = await loadState();
      var notified = 0;
      state.addListener(() => notified++);
      await state.setMacd('BTCUSDT', MacdConfig.defaults);
      await state.setMacd(
          'BTCUSDT', MacdConfig.defaults.copyWith(enabled: true));
      expect(notified, 1);
    });
  });

  group('RSI settings', () {
    test('defaults to hidden RSI(14)', () async {
      final state = await loadState();
      expect(state.setupFor('BTCUSDT').rsi, RsiConfig.defaults);
      expect(state.setupFor('BTCUSDT').rsi.enabled, isFalse);
      expect(state.setupFor('BTCUSDT').rsi.label, 'RSI(14)');
    });

    test('enabling and changing period is persisted', () async {
      final state = await loadState();
      const custom = RsiConfig(enabled: true, period: 7);
      expect(await state.setRsi('BTCUSDT', custom), isTrue);
      expect(state.setupFor('BTCUSDT').rsi, custom);
      expect((await loadState()).setupFor('BTCUSDT').rsi, custom);
    });

    test('rejects out-of-range period and keeps previous settings', () async {
      final state = await loadState();
      expect(
          await state.setRsi('BTCUSDT', const RsiConfig(period: 1)), isFalse);
      expect(await state.setRsi('BTCUSDT', const RsiConfig(period: 1000)),
          isFalse);
      expect(state.setupFor('BTCUSDT').rsi, RsiConfig.defaults);
    });

    test('corrupted saved data falls back to defaults', () async {
      SharedPreferences.setMockInitialValues({'rsi': '[1, 2]'});
      expect((await loadState()).setupFor('BTCUSDT').rsi, RsiConfig.defaults);

      SharedPreferences.setMockInitialValues({
        'rsi': '{"enabled":true,"period":0}',
      });
      expect((await loadState()).setupFor('BTCUSDT').rsi, RsiConfig.defaults);
    });
  });

  group('Volume settings', () {
    test('defaults to hidden with MA20', () async {
      final state = await loadState();
      expect(state.setupFor('BTCUSDT').volume, VolumeConfig.defaults);
      expect(state.setupFor('BTCUSDT').volume.enabled, isFalse);
      expect(state.setupFor('BTCUSDT').volume.maLabel, 'MA20');
    });

    test('enabling and changing MA period is persisted', () async {
      final state = await loadState();
      const custom = VolumeConfig(enabled: true, maPeriod: 50);
      expect(await state.setVolume('BTCUSDT', custom), isTrue);
      expect(state.setupFor('BTCUSDT').volume, custom);
      expect((await loadState()).setupFor('BTCUSDT').volume, custom);
    });

    test('rejects out-of-range MA period', () async {
      final state = await loadState();
      expect(await state.setVolume('BTCUSDT', const VolumeConfig(maPeriod: 1)),
          isFalse);
      expect(state.setupFor('BTCUSDT').volume, VolumeConfig.defaults);
    });

    test('corrupted saved data falls back to defaults', () async {
      SharedPreferences.setMockInitialValues({'volume': '{"maPeriod":"x"}'});
      expect((await loadState()).setupFor('BTCUSDT').volume,
          VolumeConfig.defaults);
    });

    test('notifies only when settings actually change', () async {
      final state = await loadState();
      var notified = 0;
      state.addListener(() => notified++);
      await state.setVolume('BTCUSDT', VolumeConfig.defaults);
      await state.setRsi('BTCUSDT', RsiConfig.defaults);
      await state.setVolume('BTCUSDT', const VolumeConfig(enabled: true));
      await state.setRsi('BTCUSDT', const RsiConfig(enabled: true));
      expect(notified, 2);
    });
  });

  group('Bollinger settings', () {
    test('defaults to hidden BB(20, 2)', () async {
      final state = await loadState();
      expect(state.setupFor('BTCUSDT').bollinger, BollingerConfig.defaults);
      expect(state.setupFor('BTCUSDT').bollinger.enabled, isFalse);
      expect(state.setupFor('BTCUSDT').bollinger.label, 'BB(20, 2)');
    });

    test('label keeps fractional multipliers', () {
      expect(const BollingerConfig(period: 10, multiplier: 2.5).label,
          'BB(10, 2.5)');
    });

    test('enabling and changing parameters is persisted', () async {
      final state = await loadState();
      const custom =
          BollingerConfig(enabled: true, period: 30, multiplier: 1.5);
      expect(await state.setBollinger('BTCUSDT', custom), isTrue);
      expect(state.setupFor('BTCUSDT').bollinger, custom);
      expect((await loadState()).setupFor('BTCUSDT').bollinger, custom);
    });

    test('rejects invalid parameters and keeps previous settings', () async {
      final state = await loadState();
      expect(
          await state.setBollinger('BTCUSDT', const BollingerConfig(period: 1)),
          isFalse);
      expect(
        await state.setBollinger(
            'BTCUSDT', const BollingerConfig(multiplier: 0)),
        isFalse,
      );
      expect(
        await state.setBollinger(
            'BTCUSDT', const BollingerConfig(multiplier: 10.5)),
        isFalse,
      );
      expect(state.setupFor('BTCUSDT').bollinger, BollingerConfig.defaults);
    });

    test('corrupted saved data falls back to defaults', () async {
      SharedPreferences.setMockInitialValues({'bollinger': 'oops'});
      expect((await loadState()).setupFor('BTCUSDT').bollinger,
          BollingerConfig.defaults);

      SharedPreferences.setMockInitialValues({
        'bollinger': '{"enabled":true,"period":20,"multiplier":-1}',
      });
      expect((await loadState()).setupFor('BTCUSDT').bollinger,
          BollingerConfig.defaults);
    });

    test('integer multiplier in saved JSON is accepted', () async {
      SharedPreferences.setMockInitialValues({
        'bollinger': '{"enabled":true,"period":20,"multiplier":3}',
      });
      final loaded = (await loadState()).setupFor('BTCUSDT').bollinger;
      expect(loaded.multiplier, 3.0);
      expect(loaded.enabled, isTrue);
    });
  });

  group('Delta and CVD settings', () {
    test('both are hidden by default; CVD does not reset', () async {
      final state = await loadState();
      expect(state.setupFor('BTCUSDT').delta, DeltaConfig.defaults);
      expect(state.setupFor('BTCUSDT').delta.enabled, isFalse);
      expect(state.setupFor('BTCUSDT').cvd, CvdConfig.defaults);
      expect(state.setupFor('BTCUSDT').cvd.enabled, isFalse);
      // The label of each reset mode is tested with AppStrings.cvdLabel()
      // in test/l10n/app_strings_test.dart.
      expect(state.setupFor('BTCUSDT').cvd.reset, CvdReset.none);
    });

    test('enabling and changing the CVD reset is persisted', () async {
      final state = await loadState();
      expect(await state.setDelta('BTCUSDT', const DeltaConfig(enabled: true)),
          isTrue);
      const custom = CvdConfig(enabled: true, reset: CvdReset.weekly);
      expect(await state.setCvd('BTCUSDT', custom), isTrue);
      expect(state.setupFor('BTCUSDT').cvd.reset, CvdReset.weekly);

      final reloaded = await loadState();
      expect(reloaded.setupFor('BTCUSDT').delta.enabled, isTrue);
      expect(reloaded.setupFor('BTCUSDT').cvd, custom);
    });

    test('corrupted saved data falls back to defaults', () async {
      SharedPreferences.setMockInitialValues({
        'delta': '{"enabled":"yes"}',
        'cvd': '{"enabled":true,"reset":"hourly"}',
      });
      final state = await loadState();
      expect(state.setupFor('BTCUSDT').delta, DeltaConfig.defaults);
      expect(state.setupFor('BTCUSDT').cvd, CvdConfig.defaults);
    });

    test('notifies only when settings actually change', () async {
      final state = await loadState();
      var notified = 0;
      state.addListener(() => notified++);
      await state.setDelta('BTCUSDT', DeltaConfig.defaults);
      await state.setCvd('BTCUSDT', CvdConfig.defaults);
      await state.setDelta('BTCUSDT', const DeltaConfig(enabled: true));
      await state.setCvd('BTCUSDT', const CvdConfig(reset: CvdReset.daily));
      expect(notified, 2);
    });
  });

  group('holder settings (029)', () {
    const on = HolderSupplyConfig(enabled: true);
    const amount =
        HolderSupplyConfig(enabled: true, form: HolderForm.holdingAmount);

    test('is hidden by default', () async {
      final state = await loadState();
      expect(state.setupFor('BTCUSDT').holders, HolderSupplyConfig.defaults);
    });

    test('changing it writes only the own setup of that symbol', () async {
      final state = await loadState();
      expect(await state.setHolders('BTCUSDT', on), isTrue);
      expect(await state.setHolders('BTCUSDT', amount), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('setup.ETHUSDT'), isNull);
      for (final s in [state, await loadState()]) {
        expect(s.setupFor('BTCUSDT').holders, amount);
        expect(s.setupFor('ETHUSDT').holders, HolderSupplyConfig.defaults);
      }
    });

    test('an unchanged value neither notifies nor writes', () async {
      final state = await loadState();
      var notified = 0;
      state.addListener(() => notified++);
      expect(await state.setHolders('BTCUSDT', HolderSupplyConfig.defaults),
          isTrue);
      expect(notified, 0);
      expect(await state.setHolders('BTCUSDT', on), isTrue);
      expect(await state.setHolders('BTCUSDT', on), isTrue);
      expect(notified, 1);
    });

    test('reset turns it back to the default; make default carries it',
        () async {
      final state = await loadState();
      await state.setHolders('BTCUSDT', amount);
      await state.makeDefault('BTCUSDT');
      state.openSymbol('SOLUSDT');
      expect(state.setupFor('SOLUSDT').holders, amount);
      await state.setHolders('ETHUSDT', on);
      await state.resetSymbol('ETHUSDT');
      expect(state.setupFor('ETHUSDT').holders, amount);
    });
  });

  group('stablecoin settings (024)', () {
    const on = StablecoinConfig(enabled: true);
    const net = StablecoinConfig(enabled: true, form: StablecoinForm.net);

    test('is hidden by default', () async {
      final state = await loadState();
      expect(state.setupFor('BTCUSDT').stablecoins, StablecoinConfig.defaults);
      expect(state.defaultSetup.stablecoins, StablecoinConfig.defaults);
    });

    test('changing it writes only the own setup of that symbol', () async {
      final state = await loadState();
      expect(await state.setStablecoins('BTCUSDT', on), isTrue);
      expect(await state.setStablecoins('BTCUSDT', net), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('setup.BTCUSDT'), isNotNull);
      expect(prefs.getString('setup.ETHUSDT'), isNull);
      expect(prefs.getString('defaultSetup'), isNull);
      for (final s in [state, await loadState()]) {
        expect(s.setupFor('BTCUSDT').stablecoins, net);
        expect(s.setupFor('ETHUSDT').stablecoins, StablecoinConfig.defaults);
      }
    });

    test('an unchanged value neither notifies nor writes', () async {
      final state = await loadState();
      var notified = 0;
      state.addListener(() => notified++);
      expect(await state.setStablecoins('BTCUSDT', StablecoinConfig.defaults),
          isTrue);
      expect(notified, 0);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('setup.BTCUSDT'), isNull);
      expect(await state.setStablecoins('BTCUSDT', on), isTrue);
      expect(await state.setStablecoins('BTCUSDT', on), isTrue);
      expect(notified, 1);
    });

    test('reset turns it back to the default; make default carries it (P7)',
        () async {
      final state = await loadState();
      await state.setStablecoins('BTCUSDT', net);
      await state.makeDefault('BTCUSDT');
      await state.openSymbol('SOLUSDT');
      expect(state.setupFor('SOLUSDT').stablecoins, net);

      await state.setStablecoins('ETHUSDT', on);
      await state.resetSymbol('ETHUSDT');
      for (final s in [state, await loadState()]) {
        expect(s.defaultSetup.stablecoins, net);
        expect(s.setupFor('ETHUSDT').stablecoins, net,
            reason: 'reset takes the default setup');
      }
    });
  });

  group('MVRV Z-Score settings', () {
    const mvrvOn = MvrvConfig(enabled: true);

    test('is hidden by default', () async {
      final state = await loadState();
      expect(state.setupFor('BTCUSDT').mvrv, MvrvConfig.defaults);
      expect(state.setupFor('BTCUSDT').mvrv.enabled, isFalse);
      expect(state.defaultSetup.mvrv, MvrvConfig.defaults);
    });

    test('enabling writes only the own setup of that symbol', () async {
      final state = await loadState();
      expect(await state.setMvrv('BTCUSDT', mvrvOn), isTrue);
      expect(state.setupFor('BTCUSDT').mvrv, mvrvOn);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('setup.BTCUSDT'), isNotNull);
      expect(prefs.getString('setup.ETHUSDT'), isNull);
      expect(prefs.getString('defaultSetup'), isNull);
      for (final s in [state, await loadState()]) {
        expect(s.setupFor('BTCUSDT').mvrv, mvrvOn);
        expect(s.setupFor('ETHUSDT').mvrv, MvrvConfig.defaults);
        expect(s.defaultSetup.mvrv, MvrvConfig.defaults);
      }
    });

    test('an unchanged value neither notifies nor writes', () async {
      final state = await loadState();
      var notified = 0;
      state.addListener(() => notified++);

      expect(await state.setMvrv('BTCUSDT', MvrvConfig.defaults), isTrue);
      expect(notified, 0);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('setup.BTCUSDT'), isNull);

      expect(await state.setMvrv('BTCUSDT', mvrvOn), isTrue);
      expect(await state.setMvrv('BTCUSDT', mvrvOn), isTrue);
      expect(notified, 1);
    });

    test('resetting the chart turns it back to the default', () async {
      final state = await loadState();
      await state.setMvrv('BTCUSDT', mvrvOn);

      await state.resetSymbol('BTCUSDT');
      for (final s in [state, await loadState()]) {
        expect(s.setupFor('BTCUSDT').mvrv, MvrvConfig.defaults);
      }
    });

    test('making a default carries it to newly opened symbols', () async {
      final state = await loadState();
      await state.openSymbol('ETHUSDT');
      await state.setMvrv('BTCUSDT', mvrvOn);

      await state.makeDefault('BTCUSDT');
      await state.openSymbol('SOLUSDT');
      for (final s in [state, await loadState()]) {
        expect(s.defaultSetup.mvrv, mvrvOn);
        expect(s.setupFor('SOLUSDT').mvrv, mvrvOn);
        expect(s.setupFor('ETHUSDT').mvrv, MvrvConfig.defaults);
      }

      await state.resetSymbol('ETHUSDT');
      expect(state.setupFor('ETHUSDT').mvrv, mvrvOn);
    });
  });

  group('Pane order', () {
    test('defaults to price on top, then volume, delta, RSI, MACD', () async {
      final state = await loadState();
      expect(state.setupFor('BTCUSDT').paneOrder, ChartPane.defaultOrder);
    });

    test('moving a pane is persisted', () async {
      final state = await loadState();
      expect(await state.movePaneBy('BTCUSDT', ChartPane.price, 1), isTrue);
      expect(await state.movePaneBy('BTCUSDT', ChartPane.macd, -4), isTrue);
      const expected = [
        ChartPane.macd,
        ChartPane.volume,
        ChartPane.price,
        ChartPane.delta,
        ChartPane.rsi,
        ChartPane.mvrv,
        ChartPane.stablecoins,
        ChartPane.holders,
      ];
      expect(state.setupFor('BTCUSDT').paneOrder, expected);
      expect((await loadState()).setupFor('BTCUSDT').paneOrder, expected);
    });

    test('moves past either end are rejected without notifying', () async {
      final state = await loadState();
      var notified = 0;
      state.addListener(() => notified++);
      const order = ChartPane.defaultOrder;
      expect(await state.movePaneBy('BTCUSDT', order.first, -1), isFalse);
      expect(await state.movePaneBy('BTCUSDT', order.last, 1), isFalse);
      expect(
        await state
            .setPaneOrder('BTCUSDT', const [ChartPane.price, ChartPane.rsi]),
        isFalse,
      );
      expect(
          await state.setPaneOrder('BTCUSDT', ChartPane.defaultOrder), isTrue);
      expect(notified, 0);
      expect(state.setupFor('BTCUSDT').paneOrder, ChartPane.defaultOrder);
    });

    test('corrupted saved order falls back to the default', () async {
      SharedPreferences.setMockInitialValues({
        'paneOrder': ['price', 'oops'],
      });
      expect((await loadState()).setupFor('BTCUSDT').paneOrder,
          ChartPane.defaultOrder);

      SharedPreferences.setMockInitialValues({'paneOrder': 'price'});
      expect((await loadState()).setupFor('BTCUSDT').paneOrder,
          ChartPane.defaultOrder);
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

  group('moon phase marks (023)', () {
    test('off by default', () async {
      expect((await loadState()).moonPhases, isFalse);
    });

    test('a change notifies once, is stored and kept by a restart', () async {
      final state = await loadState();
      var notified = 0;
      state.addListener(() => notified++);

      expect(await state.setMoonPhases(true), isTrue);
      expect(state.moonPhases, isTrue);
      expect(notified, 1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('moonPhases'), isTrue);
      expect((await loadState()).moonPhases, isTrue);

      expect(await state.setMoonPhases(false), isTrue);
      expect(notified, 2);
      expect((await loadState()).moonPhases, isFalse);
    });

    test('the same value neither notifies nor writes', () async {
      final state = await loadState();
      await state.setMoonPhases(true);
      final prefs = await SharedPreferences.getInstance();
      // A marker shows whether setMoonPhases writes again.
      await prefs.setString('moonPhases', 'marker');
      var notified = 0;
      state.addListener(() => notified++);

      expect(await state.setMoonPhases(true), isTrue);
      expect(notified, 0);
      expect(prefs.getString('moonPhases'), 'marker');
    });

    test('a stored value that is not a bool reads as off', () async {
      SharedPreferences.setMockInitialValues({'moonPhases': 'yes'});
      expect((await loadState()).moonPhases, isFalse);
    });

    test('reset this chart and make default leave it alone', () async {
      final state = await loadState();
      state.openSymbol('BTCUSDT');
      await state.setMoonPhases(true);
      await state.resetSymbol('BTCUSDT');
      expect(state.moonPhases, isTrue);
      await state.makeDefault('BTCUSDT');
      expect(state.moonPhases, isTrue);
      expect((await loadState()).moonPhases, isTrue);
    });
  });

  group('vertical lines (026)', () {
    test('addDrawing applies the remembered vline style', () async {
      final state = await loadState();
      const red = DrawingStyle(color: 0xFFE91E63, size: 2);
      final first = await state.addDrawing(
        'BTCUSDT',
        VerticalLine(time: DateTime.utc(2024, 11, 5)),
      );
      expect(first!.style, DrawingStyle.lineDefault);
      await state.setDrawingStyle('BTCUSDT', first.id, red);
      expect(state.drawingStyleFor(DrawingKind.vline), red);
      final second = await state.addDrawing(
        'BTCUSDT',
        VerticalLine(time: DateTime.utc(2024, 11, 6)),
      );
      expect(second!.style, red);
      // The other kinds keep their own remembered style.
      expect(
        state.drawingStyleFor(DrawingKind.hline),
        DrawingStyle.lineDefault,
      );
    });

    test('alertDrawings never lists a vertical line', () async {
      final state = await loadState();
      final line = await state.addDrawing(
        'BTCUSDT',
        const HorizontalLine(price: 51000),
      );
      await state.addDrawing(
        'BTCUSDT',
        VerticalLine(time: DateTime.utc(2024, 11, 5)),
      );
      await state.setAlert('BTCUSDT', line!.id, AlertRepeat.once);
      expect(
        [for (final a in state.alertDrawings) a.drawing.id],
        [line.id],
      );
    });
  });

  group('date lines (025)', () {
    test('off by default', () async {
      expect((await loadState()).dateLines, isFalse);
    });

    test('a change notifies once, is stored and kept by a restart', () async {
      final state = await loadState();
      var notified = 0;
      state.addListener(() => notified++);

      expect(await state.setDateLines(true), isTrue);
      expect(state.dateLines, isTrue);
      expect(notified, 1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('dateLines'), isTrue);
      expect((await loadState()).dateLines, isTrue);

      expect(await state.setDateLines(false), isTrue);
      expect(notified, 2);
      expect((await loadState()).dateLines, isFalse);
    });

    test('the same value neither notifies nor writes', () async {
      final state = await loadState();
      await state.setDateLines(true);
      final prefs = await SharedPreferences.getInstance();
      // A marker shows whether setDateLines writes again.
      await prefs.setString('dateLines', 'marker');
      var notified = 0;
      state.addListener(() => notified++);

      expect(await state.setDateLines(true), isTrue);
      expect(notified, 0);
      expect(prefs.getString('dateLines'), 'marker');
    });

    test('a stored value that is not a bool reads as off', () async {
      SharedPreferences.setMockInitialValues({'dateLines': 'yes'});
      expect((await loadState()).dateLines, isFalse);
    });

    test('reset, make default and the moon phase switch leave it alone',
        () async {
      final state = await loadState();
      state.openSymbol('BTCUSDT');
      await state.setDateLines(true);
      await state.resetSymbol('BTCUSDT');
      expect(state.dateLines, isTrue);
      await state.makeDefault('BTCUSDT');
      expect(state.dateLines, isTrue);
      await state.setMoonPhases(true);
      await state.setMoonPhases(false);
      expect(state.dateLines, isTrue);
      expect((await loadState()).dateLines, isTrue);
    });

    test('the moon phase switch is independent of it', () async {
      final state = await loadState();
      await state.setDateLines(true);
      expect(state.moonPhases, isFalse);
      await state.setDateLines(false);
      await state.setMoonPhases(true);
      expect(state.dateLines, isFalse);
    });
  });

  group('pane heights (028)', () {
    test('empty by default', () async {
      expect((await loadState()).paneHeights, PaneHeights.empty);
    });

    test('a valid change notifies once', () async {
      final state = await loadState();
      var notified = 0;
      state.addListener(() => notified++);
      final heights = PaneHeights({ChartPane.rsi: 0.2});

      expect(await state.setPaneHeights(heights), isTrue);
      expect(state.paneHeights, heights);
      expect(notified, 1);

      expect(await state.setPaneHeights(PaneHeights.empty), isTrue);
      expect(state.paneHeights, PaneHeights.empty);
      expect(notified, 2);
    });

    test('an invalid value is refused without a change', () async {
      final state = await loadState();
      await state.setPaneHeights(PaneHeights({ChartPane.rsi: 0.2}));
      var notified = 0;
      state.addListener(() => notified++);

      for (final bad in [
        PaneHeights({ChartPane.rsi: 0.6}),
        PaneHeights({ChartPane.rsi: 0.01}),
        PaneHeights({ChartPane.price: 0.5}),
        PaneHeights({ChartPane.rsi: double.nan}),
      ]) {
        expect(await state.setPaneHeights(bad), isFalse);
      }
      expect(state.paneHeights, PaneHeights({ChartPane.rsi: 0.2}));
      expect(notified, 0);
    });

    test('the same value does not notify', () async {
      final state = await loadState();
      await state.setPaneHeights(PaneHeights({ChartPane.rsi: 0.2}));
      var notified = 0;
      state.addListener(() => notified++);
      expect(
        await state.setPaneHeights(PaneHeights({ChartPane.rsi: 0.2})),
        isTrue,
      );
      expect(notified, 0);
    });

    test('a change is stored and kept by a restart (P2)', () async {
      final state = await loadState();
      final heights = PaneHeights({ChartPane.rsi: 0.2, ChartPane.volume: 0.1});
      await state.setPaneHeights(heights);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('paneHeights'), isNotNull);
      expect((await loadState()).paneHeights, heights);

      await state.setPaneHeights(PaneHeights.empty);
      expect((await loadState()).paneHeights, PaneHeights.empty);
    });

    test('the same value does not write', () async {
      final state = await loadState();
      await state.setPaneHeights(PaneHeights({ChartPane.rsi: 0.2}));
      final prefs = await SharedPreferences.getInstance();
      // A marker shows whether setPaneHeights writes again.
      await prefs.setString('paneHeights', 'marker');
      await state.setPaneHeights(PaneHeights({ChartPane.rsi: 0.2}));
      expect(prefs.getString('paneHeights'), 'marker');
    });

    test('an invalid value is not written', () async {
      final state = await loadState();
      await state.setPaneHeights(PaneHeights({ChartPane.rsi: 0.9}));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('paneHeights'), isNull);
    });

    test('an unreadable stored value reads as empty (P3)', () async {
      SharedPreferences.setMockInitialValues({'paneHeights': 'nope'});
      expect((await loadState()).paneHeights, PaneHeights.empty);
    });

    test('reset and make default leave it alone (S5)', () async {
      final state = await loadState();
      state.openSymbol('BTCUSDT');
      final heights = PaneHeights({ChartPane.rsi: 0.2});
      await state.setPaneHeights(heights);
      await state.resetSymbol('BTCUSDT');
      expect(state.paneHeights, heights);
      await state.makeDefault('BTCUSDT');
      expect(state.paneHeights, heights);
      expect((await loadState()).paneHeights, heights);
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

  group('drawings', () {
    final trend = TrendLine(
      a: ChartPoint(DateTime.utc(2024, 11, 24), 50000),
      b: ChartPoint(DateTime.utc(2024, 11, 25), 52000),
    );

    test('addDrawing assigns the next id, appends, persists, notifies once',
        () async {
      final state = await loadState();
      var notified = 0;
      state.addListener(() => notified++);
      final first =
          await state.addDrawing('BTCUSDT', const HorizontalLine(price: 51000));
      expect(first, const HorizontalLine(id: 'd1', price: 51000));
      expect(notified, 1);
      final second = await state.addDrawing('BTCUSDT', trend);
      expect(second, trend.withId('d2'));
      expect(state.drawingsFor('BTCUSDT'), [first, second]);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('drawings.BTCUSDT'), isTrue);
    });

    test('an invalid drawing gives null and changes nothing', () async {
      final state = await loadState();
      var notified = 0;
      state.addListener(() => notified++);
      expect(
        await state.addDrawing('BTCUSDT', const HorizontalLine(price: 0)),
        isNull,
      );
      final flat = TrendLine(
        a: ChartPoint(DateTime.utc(2024, 11, 24), 1),
        b: ChartPoint(DateTime.utc(2024, 11, 24), 2),
      );
      expect(await state.addDrawing('BTCUSDT', flat), isNull);
      expect(state.drawingsFor('BTCUSDT'), isEmpty);
      expect(notified, 0);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('drawings.BTCUSDT'), isFalse);
    });

    test('updateDrawing replaces by id; unknown id or invalid is false',
        () async {
      final state = await loadState();
      final line =
          await state.addDrawing('BTCUSDT', const HorizontalLine(price: 51000));
      var notified = 0;
      state.addListener(() => notified++);
      expect(
        await state.updateDrawing(
          'BTCUSDT',
          const HorizontalLine(id: 'd1', price: 52000),
        ),
        isTrue,
      );
      expect(state.drawingsFor('BTCUSDT'), [
        const HorizontalLine(id: 'd1', price: 52000),
      ]);
      expect(notified, 1);
      expect(
        await state.updateDrawing(
          'BTCUSDT',
          const HorizontalLine(id: 'd9', price: 1),
        ),
        isFalse,
      );
      expect(
        await state.updateDrawing(
          'ETHUSDT',
          const HorizontalLine(id: 'd1', price: 1),
        ),
        isFalse,
      );
      expect(
        await state.updateDrawing(
          'BTCUSDT',
          const HorizontalLine(id: 'd1', price: -1),
        ),
        isFalse,
      );
      // Unchanged: true without notifying.
      expect(
        await state.updateDrawing(
          'BTCUSDT',
          const HorizontalLine(id: 'd1', price: 52000),
        ),
        isTrue,
      );
      expect(notified, 1);
      expect(line, isNotNull);
    });

    test('removeDrawing removes by id; unknown id is false', () async {
      final state = await loadState();
      await state.addDrawing('BTCUSDT', const HorizontalLine(price: 51000));
      await state.addDrawing('BTCUSDT', trend);
      expect(await state.removeDrawing('BTCUSDT', 'd1'), isTrue);
      expect(state.drawingsFor('BTCUSDT'), [trend.withId('d2')]);
      expect(await state.removeDrawing('BTCUSDT', 'd1'), isFalse);
      expect(await state.removeDrawing('BTCUSDT', 'd2'), isTrue);
      expect(state.drawingsFor('BTCUSDT'), isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('drawings.BTCUSDT'), isFalse);
      // A removed id is not reused while later ones exist; with none, d1.
      expect(
        (await state.addDrawing('BTCUSDT', const HorizontalLine(price: 1)))!.id,
        'd1',
      );
    });

    test('drawings are per symbol and survive load()', () async {
      final state = await loadState();
      await state.addDrawing('BTCUSDT', const HorizontalLine(price: 51000));
      await state.addDrawing('SOLUSDT', trend);
      expect(state.drawingsFor('ETHUSDT'), isEmpty);
      final again = await loadState();
      expect(again.drawingsFor('BTCUSDT'), [
        const HorizontalLine(id: 'd1', price: 51000),
      ]);
      expect(again.drawingsFor('SOLUSDT'), [trend.withId('d1')]);
    });

    test('resetSymbol and removeSymbol leave drawings untouched', () async {
      final state = await loadState();
      await state.addDrawing('BTCUSDT', const HorizontalLine(price: 51000));
      await state.resetSymbol('BTCUSDT');
      await state.removeSymbol('BTCUSDT');
      expect(state.drawingsFor('BTCUSDT'), hasLength(1));
      expect((await loadState()).drawingsFor('BTCUSDT'), hasLength(1));
    });
  });

  group('alerts', () {
    /// A state with a horizontal line d1 on BTCUSDT.
    Future<AppState> withLine() async {
      final state = await loadState();
      await state.addDrawing('BTCUSDT', const HorizontalLine(price: 51000));
      return state;
    }

    Alert? alertOf(AppState state, [String symbol = 'BTCUSDT']) =>
        state.drawingsFor(symbol).first.alert;

    test('setAlert turns an alert on, switches repeat and turns it off',
        () async {
      final state = await withLine();
      expect(await state.setAlert('BTCUSDT', 'd1', AlertRepeat.once), isTrue);
      expect(alertOf(state), const Alert.on(AlertRepeat.once));

      await state.updateAlert(
        'BTCUSDT',
        'd1',
        const Alert(repeat: AlertRepeat.once, watching: AlertSide.rising),
      );
      expect(
        await state.setAlert('BTCUSDT', 'd1', AlertRepeat.everyTime),
        isTrue,
      );
      expect(
        alertOf(state),
        const Alert.on(AlertRepeat.everyTime),
        reason: 'turning on resets the watched side',
      );

      expect(await state.setAlert('BTCUSDT', 'd1', null), isTrue);
      expect(alertOf(state)!.state, AlertState.off);
      expect(alertOf(state)!.repeat, AlertRepeat.everyTime);

      expect(await state.setAlert('BTCUSDT', 'd9', AlertRepeat.once), isFalse);
      expect(await state.setAlert('ETHUSDT', 'd1', AlertRepeat.once), isFalse);
    });

    test('turning a triggered alert on again makes it wait anew', () async {
      final state = await withLine();
      await state.setAlert('BTCUSDT', 'd1', AlertRepeat.once);
      await state.updateAlert(
        'BTCUSDT',
        'd1',
        Alert(
          repeat: AlertRepeat.once,
          state: AlertState.triggered,
          watching: AlertSide.rising,
          lastFired: DateTime.utc(2024),
        ),
      );
      await state.setAlert('BTCUSDT', 'd1', AlertRepeat.once);
      expect(alertOf(state), const Alert.on(AlertRepeat.once));
    });

    test('deleteAlert keeps the line; removeDrawing removes its alert',
        () async {
      final state = await withLine();
      await state.setAlert('BTCUSDT', 'd1', AlertRepeat.once);
      expect(await state.deleteAlert('BTCUSDT', 'd1'), isTrue);
      expect(state.drawingsFor('BTCUSDT'), [
        const HorizontalLine(id: 'd1', price: 51000),
      ]);
      expect(await state.deleteAlert('BTCUSDT', 'd9'), isFalse);

      await state.setAlert('BTCUSDT', 'd1', AlertRepeat.once);
      await state.removeDrawing('BTCUSDT', 'd1');
      expect(state.alertDrawings, isEmpty);
    });

    test('alertDrawings lists every symbol, sorted by symbol', () async {
      final state = await loadState();
      for (final symbol in ['SOLUSDT', 'BTCUSDT', 'ETHUSDT']) {
        await state.addDrawing(symbol, const HorizontalLine(price: 10));
        await state.addDrawing(symbol, const HorizontalLine(price: 20));
      }
      await state.setAlert('SOLUSDT', 'd2', AlertRepeat.once);
      await state.setAlert('BTCUSDT', 'd2', AlertRepeat.everyTime);
      await state.setAlert('BTCUSDT', 'd1', AlertRepeat.once);
      await state.setAlert('ETHUSDT', 'd1', null);
      expect(
        [for (final e in state.alertDrawings) '${e.symbol} ${e.drawing.id}'],
        ['BTCUSDT d1', 'BTCUSDT d2', 'SOLUSDT d2'],
        reason: 'turning off a line without an alert adds none',
      );
    });

    test('updateAlert persists every change, notifies only state changes',
        () async {
      final state = await withLine();
      await state.setAlert('BTCUSDT', 'd1', AlertRepeat.once);
      var notified = 0;
      state.addListener(() => notified++);

      const watching = Alert(
        repeat: AlertRepeat.once,
        watching: AlertSide.rising,
      );
      await state.updateAlert('BTCUSDT', 'd1', watching);
      expect(alertOf(state), watching);
      expect(notified, 0);
      expect(alertOf(await loadState()), watching, reason: 'persisted');

      final triggered = watching.copyWith(
        state: AlertState.triggered,
        lastFired: () => DateTime.utc(2024, 11, 24),
      );
      await state.updateAlert('BTCUSDT', 'd1', triggered);
      expect(notified, 1);
      expect(alertOf(await loadState()), triggered);

      await state.updateAlert('BTCUSDT', 'd9', triggered);
      expect(notified, 1, reason: 'unknown drawing');
    });

    test('alerts and states survive load()', () async {
      final state = await withLine();
      await state.addDrawing(
        'ETHUSDT',
        TrendLine(
          a: ChartPoint(DateTime.utc(2024, 11, 24), 2000),
          b: ChartPoint(DateTime.utc(2024, 11, 25), 2100),
        ),
      );
      await state.setAlert('BTCUSDT', 'd1', AlertRepeat.everyTime);
      await state.setAlert('ETHUSDT', 'd1', AlertRepeat.once);
      await state.setAlert('ETHUSDT', 'd1', null);
      final again = await loadState();
      expect(alertOf(again), const Alert.on(AlertRepeat.everyTime));
      expect(alertOf(again, 'ETHUSDT')!.state, AlertState.off);
      expect(again.alertDrawings, hasLength(2));
    });
  });

  group('Fibonacci retracements', () {
    final fib = FibRetracement(
      first: ChartPoint(DateTime.utc(2024, 11, 24), 50000),
      second: ChartPoint(DateTime.utc(2024, 11, 25), 52000),
    );

    test('added, moved and removed like the other drawings', () async {
      final state = await loadState();
      final placed = await state.addDrawing('BTCUSDT', fib);
      expect(placed, fib.withId('d1'));
      final moved = placed! as FibRetracement;
      final next =
          moved.withEnd(1, ChartPoint(DateTime.utc(2024, 11, 26), 53000));
      expect(await state.updateDrawing('BTCUSDT', next), isTrue);
      expect((await loadState()).drawingsFor('BTCUSDT'), [next]);
      expect(await state.removeDrawing('BTCUSDT', 'd1'), isTrue);
      expect((await loadState()).drawingsFor('BTCUSDT'), isEmpty);
    });

    test('a flat retracement is accepted; equal moments are not', () async {
      final state = await loadState();
      final flat = FibRetracement(
        first: ChartPoint(DateTime.utc(2024, 11, 24), 50000),
        second: ChartPoint(DateTime.utc(2024, 11, 25), 50000),
      );
      expect(await state.addDrawing('BTCUSDT', flat), isNotNull);
      final sameTime = FibRetracement(
        first: ChartPoint(DateTime.utc(2024, 11, 24), 50000),
        second: ChartPoint(DateTime.utc(2024, 11, 24), 52000),
      );
      expect(await state.addDrawing('BTCUSDT', sameTime), isNull);
      expect(state.drawingsFor('BTCUSDT'), hasLength(1));
    });

    test('alerts are refused without notifying and never listed', () async {
      final state = await loadState();
      await state.addDrawing('BTCUSDT', fib);
      var notified = 0;
      state.addListener(() => notified++);
      expect(await state.setAlert('BTCUSDT', 'd1', AlertRepeat.once), isFalse);
      expect(await state.deleteAlert('BTCUSDT', 'd1'), isFalse);
      await state.updateAlert(
          'BTCUSDT', 'd1', const Alert.on(AlertRepeat.everyTime));
      expect(notified, 0);
      expect(state.drawingsFor('BTCUSDT').single.alert, isNull);
      expect(state.alertDrawings, isEmpty);
    });
  });

  group('text notes', () {
    final note = TextNote(
      at: ChartPoint(DateTime.utc(2024, 11, 24), 51000),
      text: 'breakout',
    );

    test('added, edited, moved and removed; kept after a restart', () async {
      final state = await loadState();
      final placed = await state.addDrawing('BTCUSDT', note);
      expect(placed, note.withId('d1'));
      final edited = (placed! as TextNote).withText('false breakout');
      expect(await state.updateDrawing('BTCUSDT', edited), isTrue);
      expect((await loadState()).drawingsFor('BTCUSDT'), [edited]);
      final moved = edited.moveBy(const Duration(hours: 4), 500);
      expect(await state.updateDrawing('BTCUSDT', moved), isTrue);
      final again = await loadState();
      expect(again.drawingsFor('BTCUSDT'), [moved]);
      expect((again.drawingsFor('BTCUSDT').single as TextNote).text,
          'false breakout');
      expect(again.drawingsFor('ETHUSDT'), isEmpty);
      expect(await state.removeDrawing('BTCUSDT', 'd1'), isTrue);
      expect((await loadState()).drawingsFor('BTCUSDT'), isEmpty);
    });

    test('an invalid text is refused', () async {
      final state = await loadState();
      expect(await state.addDrawing('BTCUSDT', note.withText('   ')), isNull);
      expect(
        await state.addDrawing(
            'BTCUSDT', note.withText('x' * (TextNote.maxLength + 1))),
        isNull,
      );
      expect(state.drawingsFor('BTCUSDT'), isEmpty);
      final placed = await state.addDrawing('BTCUSDT', note);
      expect(
        await state.updateDrawing(
            'BTCUSDT', (placed! as TextNote).withText('')),
        isFalse,
      );
      expect(state.drawingsFor('BTCUSDT'), [placed]);
    });

    test('alerts are refused without notifying and never listed', () async {
      final state = await loadState();
      await state.addDrawing('BTCUSDT', note);
      var notified = 0;
      state.addListener(() => notified++);
      expect(await state.setAlert('BTCUSDT', 'd1', AlertRepeat.once), isFalse);
      expect(await state.deleteAlert('BTCUSDT', 'd1'), isFalse);
      expect(notified, 0);
      expect(state.alertDrawings, isEmpty);
    });
  });

  group('setDrawingStyle', () {
    const red = DrawingStyle(color: 0xFFE91E63, size: 3);
    const alert = Alert(repeat: AlertRepeat.once, watching: AlertSide.rising);

    Future<(AppState, Drawing)> withLine() async {
      final state = await loadState();
      final line = await state.addDrawing(
        'BTCUSDT',
        const HorizontalLine(price: 51000, alert: alert),
      );
      return (state, line!);
    }

    Future<String?> stored(String symbol) async =>
        (await SharedPreferences.getInstance()).getString('drawings.$symbol');

    test('an unknown symbol or id is false and changes nothing', () async {
      final (state, line) = await withLine();
      var notified = 0;
      state.addListener(() => notified++);
      final before = await stored('BTCUSDT');
      expect(await state.setDrawingStyle('ETHUSDT', 'd1', red), isFalse);
      expect(await state.setDrawingStyle('BTCUSDT', 'd9', red), isFalse);
      expect(state.drawingsFor('BTCUSDT'), [line]);
      expect(notified, 0);
      expect(await stored('BTCUSDT'), before);
    });

    test('an invalid style is false and changes nothing', () async {
      final (state, line) = await withLine();
      var notified = 0;
      state.addListener(() => notified++);
      final before = await stored('BTCUSDT');
      for (final invalid in const [
        DrawingStyle(color: 0xFF123456, size: 0),
        DrawingStyle(color: 0xFFE91E63, size: -1),
        DrawingStyle(color: 0xFFE91E63, size: 4),
      ]) {
        expect(await state.setDrawingStyle('BTCUSDT', 'd1', invalid), isFalse);
      }
      expect(state.drawingsFor('BTCUSDT'), [line]);
      expect(notified, 0);
      expect(await stored('BTCUSDT'), before);
    });

    test('the same style is true without notifying or writing', () async {
      final (state, line) = await withLine();
      var notified = 0;
      state.addListener(() => notified++);
      final before = await stored('BTCUSDT');
      expect(await state.setDrawingStyle('BTCUSDT', 'd1', line.style), isTrue);
      expect(notified, 0);
      expect(await stored('BTCUSDT'), before);
    });

    test('a new style restyles only that drawing, notifies once and writes',
        () async {
      final (state, line) = await withLine();
      final other = await state.addDrawing(
        'BTCUSDT',
        const HorizontalLine(price: 52000),
      );
      var notified = 0;
      state.addListener(() => notified++);
      expect(await state.setDrawingStyle('BTCUSDT', 'd1', red), isTrue);
      expect(notified, 1);
      expect(state.drawingsFor('BTCUSDT'), [line.withStyle(red), other]);
      final restyled = state.drawingsFor('BTCUSDT').first as HorizontalLine;
      expect(restyled.price, 51000, reason: 'position kept');
      expect(restyled.alert, alert, reason: 'alert kept');
      expect(await stored('BTCUSDT'), contains('"style"'));
    });

    test('styles come back after a restart (SC-002)', () async {
      final state = await loadState();
      final expected = <String, List<Drawing>>{};
      for (final symbol in ['BTCUSDT', 'ETHUSDT', 'SOLUSDT', 'XRPUSDT']) {
        for (var i = 0; i < 25; i++) {
          final placed = await state.addDrawing(
            symbol,
            i.isEven
                ? HorizontalLine(price: 1000.0 + i)
                : TextNote(
                    at: ChartPoint(DateTime.utc(2024, 11, 1 + i), 900),
                    text: 'n$i',
                  ),
          );
          final style = DrawingStyle(
            color: drawingColors[i % drawingColors.length],
            size: i % lineWidths.length,
          );
          await state.setDrawingStyle(symbol, placed!.id, style);
        }
        expect(state.drawingsFor(symbol), hasLength(25));
        expect(
          state.drawingsFor(symbol).every((d) => d.style.isValid),
          isTrue,
        );
        expect(
          state.drawingsFor(symbol)[3].style,
          DrawingStyle(color: drawingColors[3], size: 3),
        );
        expected[symbol] = state.drawingsFor(symbol);
      }
      final reloaded = await loadState();
      for (final symbol in expected.keys) {
        expect(reloaded.drawingsFor(symbol), expected[symbol]);
      }
    });
  });

  group('remembered drawing styles', () {
    const red = DrawingStyle(color: 0xFFE91E63, size: 3);
    const green = DrawingStyle(color: 0xFF4CAF50, size: 2);
    final trend = TrendLine(
      a: ChartPoint(DateTime.utc(2024, 11, 1), 50000),
      b: ChartPoint(DateTime.utc(2024, 11, 5), 52000),
    );

    test('a kind never restyled has its default (US2 scenario 2)', () async {
      final state = await loadState();
      for (final kind in DrawingKind.values) {
        expect(state.drawingStyleFor(kind), DrawingStyle.defaultFor(kind));
      }
    });

    test('restyling remembers the style for that kind only and writes it',
        () async {
      final state = await loadState();
      final placed = await state.addDrawing('BTCUSDT', trend);
      expect(await state.setDrawingStyle('BTCUSDT', placed!.id, red), isTrue);
      expect(state.drawingStyleFor(DrawingKind.trend), red);
      for (final kind in [
        DrawingKind.hline,
        DrawingKind.fib,
        DrawingKind.text
      ]) {
        expect(state.drawingStyleFor(kind), DrawingStyle.defaultFor(kind));
      }
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('drawingStyles'), contains('"trend"'));
      expect(await SettingsStore().loadDrawingStyles(), {
        DrawingKind.trend: red,
      });
    });

    test(
        'a new drawing on any symbol starts with its kind\'s style '
        '(US2 scenario 1)', () async {
      final state = await loadState();
      final first = await state.addDrawing('BTCUSDT', trend);
      await state.setDrawingStyle('BTCUSDT', first!.id, red);
      final second = await state.addDrawing('ETHUSDT', trend.withStyle(green));
      expect(second!.style, red, reason: 'the passed style is replaced');
      expect(state.drawingsFor('ETHUSDT').single.style, red);
      final line = await state.addDrawing(
        'ETHUSDT',
        const HorizontalLine(price: 3000),
      );
      expect(line!.style, DrawingStyle.lineDefault);
      final note = await state.addDrawing(
        'ETHUSDT',
        TextNote(at: ChartPoint(DateTime.utc(2024, 11, 2), 3000), text: 'n'),
      );
      expect(note!.style, DrawingStyle.noteDefault);
    });

    test('every kind is remembered after a restart (US2 scenario 3, SC-002)',
        () async {
      final state = await loadState();
      final styles = {
        DrawingKind.hline: red,
        DrawingKind.trend: green,
        DrawingKind.fib: const DrawingStyle(color: 0xFFE91E63, size: 1),
        DrawingKind.text: const DrawingStyle(color: 0xFF4CAF50, size: 3),
        DrawingKind.vline: const DrawingStyle(color: 0xFFE91E63, size: 2),
      };
      final drawings = <DrawingKind, Drawing>{
        DrawingKind.vline: VerticalLine(time: DateTime.utc(2024, 11, 3)),
        DrawingKind.hline: const HorizontalLine(price: 51000),
        DrawingKind.trend: trend,
        DrawingKind.fib: FibRetracement(
          first: ChartPoint(DateTime.utc(2024, 11, 1), 50000),
          second: ChartPoint(DateTime.utc(2024, 11, 5), 52000),
        ),
        DrawingKind.text: TextNote(
          at: ChartPoint(DateTime.utc(2024, 11, 2), 51000),
          text: 'n',
        ),
      };
      for (final kind in DrawingKind.values) {
        final placed = await state.addDrawing('BTCUSDT', drawings[kind]!);
        await state.setDrawingStyle('BTCUSDT', placed!.id, styles[kind]!);
      }
      final reloaded = await loadState();
      for (final kind in DrawingKind.values) {
        expect(reloaded.drawingStyleFor(kind), styles[kind], reason: '$kind');
      }
    });
  });

  group('the same pair on several markets (018 US2)', () {
    const binance = 'BTCUSDT';
    const bybitSpot = 'bybit-spot:BTCUSDT';
    const bybitPerp = 'bybit-perpetual:BTCUSDT';
    const three = [binance, bybitSpot, bybitPerp];
    const rsiOn = RsiConfig(enabled: true, period: 7);
    const view = RememberedView(visible: 40, rightGap: 2);

    Future<AppState> loadThree() async {
      SharedPreferences.setMockInitialValues({'watchlist': <String>[]});
      final state = await loadState();
      for (final key in three) {
        expect(await state.addSymbol(key), isTrue, reason: key);
      }
      return state;
    }

    test('three BTCUSDT listings are three entries; the same one is added once',
        () async {
      final state = await loadThree();
      expect(state.watchlist, three);
      for (final key in three) {
        expect(await state.addSymbol(key), isFalse, reason: key);
      }
      expect(await state.addSymbol('btcusdt'), isFalse,
          reason: 'a bare symbol is Binance spot');
      expect(await state.addSymbol('hyperliquid-perpetual:BTC'), isTrue);
      expect(state.watchlist, [...three, 'hyperliquid-perpetual:BTC']);
      expect((await loadState()).watchlist, state.watchlist);
    });

    test('setups, views, drawings and alerts are kept per listing', () async {
      final state = await loadThree();
      final initial = state.defaultSetup;
      await state.setRsi(bybitPerp, rsiOn);
      await state.saveView(bybitSpot, '4h', view);
      final line =
          await state.addDrawing(bybitPerp, const HorizontalLine(price: 51000));
      await state.setAlert(bybitPerp, line!.id, AlertRepeat.once);

      for (final s in [state, await loadState()]) {
        expect(s.setupFor(bybitPerp).rsi, rsiOn);
        expect(s.setupFor(binance), initial);
        expect(s.setupFor(bybitSpot), initial);
        expect(s.viewFor(bybitSpot, '4h'), view);
        expect(s.viewFor(binance, '4h'), isNull);
        expect(s.viewFor(bybitPerp, '4h'), isNull);
        expect(s.drawingsFor(bybitPerp), hasLength(1));
        expect(s.drawingsFor(binance), isEmpty);
        expect(s.drawingsFor(bybitSpot), isEmpty);
        expect(
          s.alertDrawings.map((e) => (e.symbol, e.drawing.id)),
          [(bybitPerp, 'd1')],
        );
      }
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('setup.$bybitPerp'), isNotNull);
      expect(prefs.getString('setup.$binance'), isNull);
      expect(prefs.getString('view.$bybitSpot.4h'), isNotNull);
      expect(prefs.getString('drawings.$bybitPerp'), isNotNull);
      expect(prefs.getString('drawings.$binance'), isNull);
    });

    test('group memberships are kept per listing; removing one keeps the rest',
        () async {
      final state = await loadThree();
      final id = (await state.createGroup('Majors')).id!;
      await state.setGroupMembership(binance, id, true);
      await state.setGroupMembership(bybitPerp, id, true);
      expect(state.symbolsOf(ListId.group(id)), [binance, bybitPerp]);

      await state.removeSymbol(bybitPerp);
      for (final s in [state, await loadState()]) {
        expect(s.watchlist, [binance, bybitSpot]);
        expect(s.symbolsOf(ListId.group(id)), [binance]);
      }
      await state.removeSymbol(binance);
      expect(state.watchlist, [bybitSpot]);
      expect(state.symbolsOf(ListId.group(id)), isEmpty);
    });

    test('a store written by the 017 version loads unchanged as Binance spot',
        () async {
      // The values exactly as 017 wrote them (SC-002).
      final stored = <String, Object>{
        'watchlist': ['BTCUSDT', 'ETHUSDT', 'SOLUSDT'],
        'groups': '{"v":1,"groups":[{"id":"g1","name":"Majors",'
            '"symbols":["ETHUSDT","BTCUSDT"]}]}',
        'listSorts': '{"v":1,"sorts":{"g1":"change-desc"}}',
        'shownList': 'g1',
        'setup.BTCUSDT':
            '{"v":1,"rsi":{"enabled":true,"period":7},"paneOrder":["price"]}',
        'view.ETHUSDT.4h': '{"v":1,"visible":40,"rightGap":2.0}',
        'drawings.BTCUSDT': '{"v":1,"drawings":[{"id":"d1","type":"hline",'
            '"price":51000.0,"alert":{"repeat":"once","state":"waiting",'
            '"watching":"rising","lastFired":null}}]}',
      };
      SharedPreferences.setMockInitialValues(stored);
      final state = await loadState();

      expect(state.watchlist, ['BTCUSDT', 'ETHUSDT', 'SOLUSDT']);
      expect(state.shownList, const ListId.group('g1'));
      expect(state.symbolsOf(const ListId.group('g1')), ['ETHUSDT', 'BTCUSDT']);
      expect(state.sortOf(const ListId.group('g1')),
          const ListSort(SortKey.change, descending: true));
      expect(state.setupFor('BTCUSDT').rsi, rsiOn);
      expect(state.viewFor('ETHUSDT', '4h'), view);
      expect(state.drawingsFor('BTCUSDT'), [
        const HorizontalLine(
          id: 'd1',
          price: 51000,
          alert: Alert(repeat: AlertRepeat.once, watching: AlertSide.rising),
        ),
      ]);
      for (final key in state.watchlist) {
        expect(Listing.parse(key)?.market, Market.binanceSpot, reason: key);
      }
      // Another market's BTCUSDT shares none of it.
      expect(await state.addSymbol(bybitSpot), isTrue);
      expect(state.drawingsFor(bybitSpot), isEmpty);
      expect(state.setupFor(bybitSpot), state.defaultSetup);

      // Loading rewrote nothing.
      final prefs = await SharedPreferences.getInstance();
      for (final key in stored.keys.where((k) => k != 'watchlist')) {
        expect(prefs.get(key), stored[key], reason: key);
      }
    });
  });
}
