// The check item list (020 contracts/check-flows.md C1–C3): scripts/check_items.sh
// names every check, where it runs and what GitHub requires; the workflow, the
// protection and README are derived from it. Paths are relative to the
// repository root, where scripts/test.sh runs.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// One line of `scripts/check_items.sh --list` (data-model.md "Check item").
class CheckItem {
  CheckItem(this.name, this.where, this.required, this.log, this.output,
      this.command);

  /// Parses a tab-separated `--list` line.
  factory CheckItem.parse(String line) {
    final fields = line.split('\t');
    expect(fields, hasLength(6), reason: 'six fields in "$line"');
    return CheckItem(
        fields[0], fields[1], fields[2], fields[3], fields[4], fields[5]);
  }

  final String name;
  final String where;
  final String required;
  final String log;
  final String output;
  final String command;
}

/// Runs `bash scripts/check_items.sh ARGS` and returns its standard output.
String runItems(List<String> args) {
  final result = Process.runSync('bash', ['scripts/check_items.sh', ...args]);
  expect(result.exitCode, 0, reason: '${result.stderr}');
  return result.stdout as String;
}

/// The items of `--list`, in run order.
List<CheckItem> listItems() => [
      for (final line in const LineSplitter().convert(runItems(['--list'])))
        if (line.trim().isNotEmpty) CheckItem.parse(line),
    ];

void main() {
  group('check items (C1)', () {
    test('--list names the items of data-model.md in run order', () {
      expect(listItems().map((i) => i.name), [
        'analyze',
        'test',
        'test-timing',
        'language',
        'language-check-tests',
        'emulator-script-tests',
        'device-script-tests',
        'integration-script-tests',
        'git-hook-tests',
        'check-report-tests',
        'added-checks-time',
        'flutter-version',
        'integration-device',
        'integration-web',
        'session-log',
      ]);
    });

    test('--ci-json lists the ci and both items, never ci-pr-develop', () {
      final names =
          (jsonDecode(runItems(['--ci-json'])) as List<dynamic>).cast<String>();
      final expected = [
        for (final item in listItems())
          if (item.where == 'ci' || item.where == 'both') item.name,
      ];
      expect(names, expected);
      expect(names, isNot(contains('session-log')));
      expect(names, isNot(contains('integration-device')));
      expect(names, contains('integration-web'));
    });

    test('the timing tests and web integration are not required on GitHub', () {
      final byName = {for (final item in listItems()) item.name: item};
      expect(byName['test-timing']!.required, 'local');
      expect(byName['integration-web']!.required, 'local');
      expect(byName['session-log']!.where, 'ci-pr-develop');
      expect(byName['session-log']!.required, 'ci');
    });
  });

  group('check item validity (C2)', () {
    test('names are unique', () {
      final names = listItems().map((i) => i.name).toList();
      expect(names.toSet(), hasLength(names.length));
    });

    test('fields take only the values of data-model.md', () {
      for (final item in listItems()) {
        expect(['local', 'ci', 'both', 'ci-pr-develop'], contains(item.where),
            reason: item.name);
        expect(['local', 'ci', 'both', 'none'], contains(item.required),
            reason: item.name);
        expect(['stream', 'tee', 'capture'], contains(item.output),
            reason: item.name);
        expect(item.log, matches(RegExp(r'^[a-z0-9-]+-latest\.log$')),
            reason: item.name);
      }
    });

    test('required never names a side the item does not run on', () {
      const runsLocally = {'local', 'both'};
      const runsOnGitHub = {'ci', 'both', 'ci-pr-develop'};
      for (final item in listItems()) {
        if (item.required == 'local' || item.required == 'both') {
          expect(runsLocally, contains(item.where), reason: item.name);
        }
        if (item.required == 'ci' || item.required == 'both') {
          expect(runsOnGitHub, contains(item.where), reason: item.name);
        }
      }
    });
  });

  group('check item commands (C3)', () {
    test('every script a command names exists', () {
      for (final item in listItems()) {
        if (item.command.startsWith('builtin ')) continue;
        final words = item.command.split(' ');
        expect(words.first, 'bash', reason: item.name);
        expect(File(words[1]).existsSync(), isTrue,
            reason: '${item.name}: ${words[1]}');
      }
    });

    test('only added-checks-time is built into scripts/check.sh', () {
      expect([
        for (final item in listItems())
          if (item.command.startsWith('builtin ')) item.name,
      ], [
        'added-checks-time'
      ]);
    });
  });
}
