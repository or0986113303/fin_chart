// The check item list (020 contracts/check-flows.md C1–C3): scripts/check_items.sh
// names every check, where it runs and what GitHub requires; the workflow, the
// protection and README are derived from it. Paths are relative to the
// repository root, where scripts/test.sh runs.
// Part of the consistency item (021): it compares documents with code, so it
// runs for every kind of commit (scripts/test.sh --consistency).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// One line of `scripts/check_items.sh --list` (data-model.md "Check item").
class CheckItem {
  CheckItem(this.name, this.where, this.required, this.changes, this.log,
      this.output, this.command);

  /// Parses a tab-separated `--list` line.
  factory CheckItem.parse(String line) {
    final fields = line.split('\t');
    expect(fields, hasLength(7), reason: 'seven fields in "$line"');
    return CheckItem(fields[0], fields[1], fields[2], fields[3], fields[4],
        fields[5], fields[6]);
  }

  final String name;
  final String where;
  final String required;

  /// The kinds of change the item checks: documents, code or both (021).
  final String changes;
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
        'consistency',
        'language',
        'language-check-tests',
        'emulator-script-tests',
        'device-script-tests',
        'integration-script-tests',
        'git-hook-tests',
        'check-report-tests',
        'release-script-tests',
        'added-checks-time',
        'flutter-version',
        'github-settings',
        'github-releases',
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
      // Owner decision 2026-12-01 (020 T056): the web integration tests run locally only.
      expect(names, isNot(contains('integration-web')));
      // Owner decision 2026-12-08 (027): the timing tests run locally only;
      // their budgets belong to the owner's machine.
      expect(names, isNot(contains('test-timing')));
    });

    test('the timing tests and web integration are not required on GitHub', () {
      final byName = {for (final item in listItems()) item.name: item};
      expect(byName['test-timing']!.required, 'local');
      expect(byName['test-timing']!.where, 'local');
      expect(byName['integration-web']!.where, 'local');
      expect(byName['integration-web']!.required, 'local');
      expect(byName['session-log']!.where, 'ci-pr-develop');
      expect(byName['session-log']!.required, 'ci');
    });

    test('consistency runs test/consistency/ everywhere, required (021)', () {
      final byName = {for (final item in listItems()) item.name: item};
      final item = byName['consistency']!;
      expect(item.where, 'both');
      expect(item.required, 'both');
      expect(item.changes, 'both');
      expect(item.command, 'bash scripts/test.sh --consistency');
      expect(item.log, 'consistency-latest.log');
      for (final branch in ['develop', 'main']) {
        expect(runItems(['--required', branch]),
            allOf(contains('local/consistency'), contains('ci/consistency')),
            reason: branch);
      }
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
        expect(['documents', 'code', 'both'], contains(item.changes),
            reason: item.name);
        expect(item.log, matches(RegExp(r'^[a-z0-9-]+-latest\.log$')),
            reason: item.name);
      }
    });

    test('only language and consistency check documents locally (021)', () {
      // A documents-only commit runs exactly these items and carries the rest
      // (021 data-model.md "Check item", SC-001).
      expect([
        for (final item in listItems())
          if ((item.where == 'local' || item.where == 'both') &&
              item.changes != 'code')
            '${item.name}:${item.changes}',
      ], [
        'consistency:both',
        'language:both',
      ]);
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

  group('required contexts (C4)', () {
    List<String> requiredFor(String branch) => const LineSplitter()
        .convert(runItems(['--required', branch]))
        .where((line) => line.isNotEmpty)
        .toList();

    test('develop requires local/<name> and ci/<name> as each item says', () {
      final expected = <String>[
        for (final item in listItems())
          if (item.required == 'local' || item.required == 'both')
            'local/${item.name}',
        for (final item in listItems())
          if (item.required == 'ci' || item.required == 'both')
            'ci/${item.name}',
      ];
      expect(requiredFor('develop'), expected);
      expect(requiredFor('develop'), contains('ci/session-log'));
      expect(requiredFor('develop'), contains('local/integration-device'));
      expect(requiredFor('develop'), isNot(contains('ci/test-timing')));
      expect(requiredFor('develop'), isNot(contains('ci/integration-web')));
    });

    test('main leaves out the items of pull requests into develop', () {
      expect(requiredFor('main'), [
        for (final c in requiredFor('develop'))
          if (c != 'ci/session-log') c,
      ]);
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

  group('branch protection (FR-009)', () {
    test('the planned protection requires exactly the required contexts', () {
      // Without a reachable gh the script still prints the planned protection.
      final result = Process.runSync(
          'bash', ['scripts/github_protection.sh', '--show'],
          environment: {'FIN_CHART_GH': '/nonexistent/gh'});
      final planned = <String, List<String>>{};
      for (final line
          in const LineSplitter().convert(result.stdout as String)) {
        final match = RegExp(r'^(develop|main): (\{.*\})$').firstMatch(line);
        if (match == null) continue;
        final body = jsonDecode(match.group(2)!) as Map<String, dynamic>;
        final checks = body['required_status_checks'] as Map<String, dynamic>;
        planned[match.group(1)!] =
            (checks['contexts'] as List<dynamic>).cast<String>();
      }
      for (final branch in ['develop', 'main']) {
        expect(
            planned[branch],
            const LineSplitter()
                .convert(runItems(['--required', branch]))
                .where((line) => line.isNotEmpty)
                .toList(),
            reason: branch);
      }
    });
  });

  group('GitHub workflows (W1–W5, W7)', () {
    final checks = File('.github/workflows/checks.yml');
    final sessionLog = File('.github/workflows/session-log.yml');
    String checksText() => checks.readAsStringSync();
    String sessionLogText() => sessionLog.readAsStringSync();

    test('W1: every push and pull requests into develop and main', () {
      final text = checksText();
      expect(text, contains("push:\n    branches: ['**']"));
      expect(text, contains('pull_request:\n    branches: [develop, main]'));
      expect(text, contains('concurrency:'));
      expect(text, contains('cancel-in-progress: true'));
    });

    test('W2: one job per item from --ci-json, running only check.sh --only',
        () {
      final text = checksText();
      expect(text, contains('bash scripts/check_items.sh --ci-json'));
      expect(
          text, contains(r'item: ${{ fromJSON(needs.items.outputs.items) }}'));
      expect(text, contains(r'name: ci/${{ matrix.item }}'));
      expect(text, contains('fail-fast: false'));
      final runs = RegExp(r'^\s+run: bash scripts/(\S+)', multiLine: true)
          .allMatches(text)
          .map((m) => m.group(1))
          .toList();
      expect(runs, ['check_items.sh', 'check.sh'],
          reason: 'the matrix job runs nothing but scripts/check.sh --only');
      expect(text,
          contains(r'run: bash scripts/check.sh --only "${{ matrix.item }}"'));
    });

    test('W3: the session-log rule has its check; no integration run on GitHub',
        () {
      // Owner decision 2026-12-01 (020 T056): the web integration tests left GitHub
      // (the runners' region is refused by a market service on every run).
      final ciItems =
          (jsonDecode(runItems(['--ci-json'])) as List<dynamic>).cast<String>();
      expect(ciItems, isNot(contains('integration-web')));
      expect(checksText(), isNot(contains('integration')));
      final text = sessionLogText();
      expect(text, contains('name: ci/session-log'));
      expect(text, contains('pull_request:\n    branches: [develop]'));
      expect(text, isNot(contains('push:')),
          reason: 'a skipped job on push would count as passed');
      expect(text, contains('check_session_log.sh --base'));
    });

    test('W4: read-only token, no secrets, GitHub actions pinned by SHA', () {
      for (final text in [checksText(), sessionLogText()]) {
        expect(text, contains('permissions:\n  contents: read'));
        expect(text, isNot(contains('secrets.')));
        final uses = RegExp(r'uses: (\S+)').allMatches(text).toList();
        expect(uses, isNotEmpty);
        for (final use in uses) {
          expect(
              use.group(1), matches(RegExp(r'^actions/[a-z-]+@[0-9a-f]{40}$')),
              reason: use.group(0));
        }
      }
    });

    test('W5: Flutter comes from dev_config/flutter-version', () {
      final text = checksText();
      expect(text, contains('dev_config/flutter-version'));
      expect(text, contains('https://github.com/flutter/flutter.git'));
      expect(text, contains(r'>> "$GITHUB_PATH"'));
      expect(text, isNot(contains('FIN_CHART_FLUTTER_HOME')),
          reason: 'a job-wide variable leaks into tests that hide dart');
    });

    test('W7: a git identity is set before the checks run', () {
      final text = checksText();
      final identity = text.indexOf('git config --global user.name');
      expect(identity, greaterThan(0));
      expect(identity, lessThan(text.indexOf('bash scripts/check.sh --only')));
      expect(text, isNot(contains('@gmail')));
    });
  });

  group('README check table (D1)', () {
    /// The rows of the table in README's "Checks: local and on GitHub" section:
    /// item, runs locally, runs on GitHub, required on GitHub, checks changes
    /// to (021), log.
    List<List<String>> tableRows() {
      final text = File('README.md').readAsStringSync();
      final start = text.indexOf('### Checks: local and on GitHub');
      expect(start, isNot(-1), reason: 'README has the section');
      final end = text.indexOf(RegExp(r'^##', multiLine: true), start + 4);
      final section = text.substring(start, end == -1 ? text.length : end);
      return [
        for (final line in section.split('\n'))
          if (RegExp(r'^\| `[a-z-]+` \|').hasMatch(line))
            [
              // The cells between the leading and the trailing "|".
              for (final cell
                  in line.trim().split('|').skip(1).toList()..removeLast())
                cell.trim(),
            ],
      ];
    }

    test('one row per item of check_items.sh --list, in its order', () {
      expect(tableRows().map((row) => row.first.replaceAll('`', '')),
          listItems().map((item) => item.name));
    });

    test('where each item runs, what GitHub requires and its log', () {
      final required = const LineSplitter()
          .convert(runItems(['--required', 'develop']))
          .where((line) => line.isNotEmpty)
          .toSet();
      final items = {for (final item in listItems()) item.name: item};
      for (final row in tableRows()) {
        final item = items[row[0].replaceAll('`', '')]!;
        expect(row, hasLength(6), reason: item.name);
        expect(row[1],
            item.where == 'local' || item.where == 'both' ? 'yes' : 'no',
            reason: '${item.name}: runs locally');
        expect(
            row[2],
            switch (item.where) {
              'ci' || 'both' => 'yes',
              'ci-pr-develop' => 'pull requests into develop',
              _ => 'no',
            },
            reason: '${item.name}: runs on GitHub');
        final contexts = RegExp(r'`([a-z]+/[a-z-]+)`')
            .allMatches(row[3])
            .map((m) => m.group(1))
            .toSet();
        expect(
            contexts,
            {
              for (final c in required)
                if (c.endsWith('/${item.name}')) c,
            },
            reason: '${item.name}: required on GitHub');
        expect(
            row[4],
            switch (item.changes) {
              'documents' => 'documents',
              'code' => 'code',
              _ => 'documents and code',
            },
            reason: '${item.name}: checks changes to (021)');
        expect(row[5], contains('.dev/logs/${item.log}'),
            reason: '${item.name}: log');
      }
    });
  });
}
