// The integration test manifest against its rules and against the wrapper
// table of the design (014 data-model.md "IntegrationGroup", "Wrapper";
// SC-002). Part of the consistency item (021): it compares documents with
// code, so it runs for every kind of commit (scripts/test.sh --consistency).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/src/manifest.dart';

/// The first and third column of data-model.md "Wrapper", without backticks:
/// wrapper name → covering group.
Map<String, String> wrapperTable() {
  final text =
      File('specs/014-integration-tests/data-model.md').readAsStringSync();
  final section = text.split('## Wrapper').last.split('\n## ').first;
  final rows = <String, String>{};
  for (final line in section.split('\n')) {
    final cells = line.split('|').map((c) => c.trim()).toList();
    // | name | file | covered by |  → ['', name, file, covered, '']
    if (cells.length < 5 || cells[1] == 'Wrapper' || cells[1].startsWith('-')) {
      continue;
    }
    final group = RegExp(r'group `([a-z-]+)`').firstMatch(cells[3])?.group(1);
    if (group == null) {
      continue;
    }
    rows[cells[1].replaceAll('`', '')] = group;
  }
  return rows;
}

void main() {
  group('integration manifest', () {
    test('group names are unique and kebab-case', () {
      final names = [for (final g in integrationGroups) g.name];
      expect(names.toSet(), hasLength(names.length));
      for (final name in names) {
        expect(name, matches(RegExp(r'^[a-z]+(-[a-z]+)*$')), reason: name);
      }
    });

    test('every group runs on at least one platform', () {
      for (final g in integrationGroups) {
        expect(g.platforms, isNotEmpty, reason: g.name);
      }
    });

    test(
        'the groups are the ten of the design (icons added by 017; bybit, '
        'hyperliquid and coinbase by 018; holders by 029)', () {
      expect(
        {for (final g in integrationGroups) g.name},
        {
          'notifier-device',
          'notifier-web',
          'market',
          'onchain',
          'icons',
          'app',
          'bybit',
          'hyperliquid',
          'coinbase',
          'holders',
        },
      );
    });

    test('the groups cover exactly the wrappers of the design', () {
      final table = wrapperTable();
      expect(table, hasLength(15), reason: 'the wrapper table was read');
      final covered = {for (final g in integrationGroups) ...g.covers};
      expect(covered, table.keys.toSet());
      for (final MapEntry(key: wrapper, value: groupName) in table.entries) {
        final group = integrationGroups.firstWhere((g) => g.name == groupName);
        expect(group.covers, contains(wrapper), reason: wrapper);
      }
    });

    test('no app source or quickstart says a check is done by hand only', () {
      // SC-002, FR-012: what was verified by hand is covered by a test now.
      final phrase =
          RegExp(r'(verified|checked) by hand', caseSensitive: false);
      final files = [
        for (final entity in Directory('lib').listSync(recursive: true))
          if (entity is File && entity.path.endsWith('.dart')) entity,
        for (final dir in Directory('specs').listSync())
          if (dir is Directory &&
              File('${dir.path}/quickstart.md').existsSync())
            File('${dir.path}/quickstart.md'),
      ];
      expect(files.length, greaterThan(10), reason: 'the files were found');
      final hits = [
        for (final file in files)
          for (final (index, line) in file.readAsLinesSync().indexed)
            if (phrase.hasMatch(line)) '${file.path}:${index + 1}',
      ];
      expect(hits, isEmpty);
    });
  });
}
