// The rules README.md keeps (019 contracts/readme.md): the launch
// configurations, tasks, scripts and options it names exist, the outdated
// statements are gone, and the summary and layout match the repository.
// Paths are relative to the repository root, where scripts/test.sh runs.
// Part of the consistency item (021): it compares documents with code, so it
// runs for every kind of commit (scripts/test.sh --consistency).
import 'dart:convert';
import 'dart:io';

import 'package:fin_chart/models/market_source.dart';
import 'package:flutter_test/flutter_test.dart';

/// README.md as text.
String readmeText() => File('README.md').readAsStringSync();

/// The sentences of [text] (data-model.md `README sentence`): paragraphs and
/// list items with their wrapped lines joined, split after `.`, `;` and `:`
/// followed by white space.
List<String> sentences(String text) => [
      for (final block
          in text.split(RegExp(r'\n\s*\n|\n(?=\s*(?:[-*|]|\d+\.)\s)')))
        for (final s
            in block.replaceAll('\n', ' ').split(RegExp(r'(?<=[.;:])\s+')))
          if (s.trim().isNotEmpty) s.trim(),
    ];

/// The text before the heading of section 1 (data-model.md `Feature list`).
String featureList(String text) =>
    text.split(RegExp(r'^## ', multiLine: true)).first;

List<String> _fieldOf(String path, String listKey, String field) {
  final json =
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  return [
    for (final entry in json[listKey] as List<dynamic>)
      (entry as Map<String, dynamic>)[field] as String,
  ];
}

/// The launch configuration names (data-model.md `Launch configuration name`).
List<String> launchNames() =>
    _fieldOf('dev_config/vscode/launch.json', 'configurations', 'name');

/// The task labels (data-model.md `Task label`).
List<String> taskLabels() =>
    _fieldOf('dev_config/vscode/tasks.json', 'tasks', 'label');

/// The base names of `scripts/*.sh` (data-model.md `Script`), sorted.
List<String> scriptNames() => [
      for (final entry in Directory('scripts').listSync())
        if (entry is File && entry.path.endsWith('.sh'))
          entry.uri.pathSegments.last.replaceFirst(RegExp(r'\.sh$'), ''),
    ]..sort();

/// The usage lines of `scripts/<name>.sh`: the lines that, after a leading
/// `#` and spaces are removed, start with `Usage:` or with the script path.
List<String> usageLines(String name) => [
      for (final line in File('scripts/$name.sh').readAsLinesSync())
        if (line.replaceFirst(RegExp(r'^\s*#?\s*'), '') case final s
            when s.startsWith('Usage:') || s.startsWith('scripts/$name.sh'))
          line,
    ];

/// The code of [text]: the contents of fenced blocks and inline code spans.
List<String> codeSegments(String text) {
  final fence = RegExp(r'^```[^\n]*\n(.*?)^```', multiLine: true, dotAll: true);
  return [
    for (final m in fence.allMatches(text)) m.group(1)!,
    for (final m
        in RegExp(r'`([^`\n]+)`').allMatches(text.replaceAll(fence, '')))
      m.group(1)!,
  ];
}

/// A script named in README with the word that follows it in the same code
/// segment, if any (data-model.md `Script reference`).
typedef ScriptRef = ({String name, String? word});

/// Every script reference of [text].
List<ScriptRef> scriptRefs(String text) => [
      for (final code in codeSegments(text))
        for (final m in RegExp(r'scripts/(\w+)\.sh(?:[ \t]+([-\w]+)(?=\s|$))?')
            .allMatches(code))
          (name: m.group(1)!, word: m.group(2)),
    ];

/// The market source names (data-model.md `Market source name`).
List<String> marketNames() => [
      for (final source in MarketSource.values) source.displayName,
    ];

void main() {
  group('README', () {
    test('every reader finds its sources', () {
      final text = readmeText();
      expect(sentences(text), isNotEmpty);
      expect(featureList(text), isNotEmpty);
      expect(launchNames(), isNotEmpty);
      expect(taskLabels(), isNotEmpty);
      expect(scriptNames(), contains('emulator'));
      expect(usageLines('emulator'), isNotEmpty);
      expect(scriptRefs(text), isNotEmpty);
      expect(marketNames(), hasLength(MarketSource.values.length));
    });

    /// The text of section [n], from its `## n.` heading to the next one.
    String section(int n) {
      // Split before every level-2 heading (Dart has no \z for the end).
      final sections = readmeText()
          .split(RegExp(r'^(?=## )', multiLine: true))
          .where((s) => s.startsWith('## $n.'))
          .toList();
      expect(sections, hasLength(1), reason: 'README section $n');
      return sections.single;
    }

    /// Whether [text] refers to `scripts/<name>.sh <word>`.
    bool refers(String text, String name, String word) =>
        scriptRefs(text).contains((name: name, word: word));

    test('R1: no sentence says the emulator cannot be used', () {
      final wrong = RegExp(r'cannot use\b.*\bemulator', caseSensitive: false);
      expect(
        [
          for (final s in sentences(readmeText()))
            if (wrong.hasMatch(s)) s
        ],
        isEmpty,
        reason: 'R1: README says the emulator cannot be used',
      );
    });

    test('R2: section 3 shows how to check, start and debug on the emulator',
        () {
      final text = section(3);
      expect(text, contains('WSLg'), reason: 'R2: WSLg');
      for (final word in ['--dry-run', '--wait', '--list']) {
        expect(refers(text, 'emulator', word), isTrue,
            reason: 'R2: scripts/emulator.sh $word');
      }
      expect(text, contains('"fin_chart: Android emulator (debug)"'),
          reason: 'R2: the emulator launch configuration');
    });

    test('R3: the Windows emulator is for viewing only, with the reason', () {
      final notes = [
        for (final s in sentences(section(3)))
          if (s.contains('scripts/emulator.sh --windows')) s,
      ];
      expect(notes, isNotEmpty, reason: 'R3: scripts/emulator.sh --windows');
      expect(notes.any((s) => s.contains('adb')), isTrue,
          reason: 'R3: the sentence naming --windows explains it with adb');
    });

    test('R3: section 3 shows how to debug on a real phone', () {
      final text = section(3);
      expect(text, contains('scripts/android_device.sh'),
          reason: 'R3: scripts/android_device.sh');
      expect(
          text,
          contains('"fin_chart: Android device (debug; the phone selected in '
              'the status bar)"'),
          reason: 'R3: the device launch configuration');
    });

    test('R4: every quoted fin_chart: name is a launch configuration', () {
      final names = launchNames();
      final unknown = [
        for (final m
            in RegExp(r'"(fin_chart: [^"]+)"').allMatches(readmeText()))
          if (!names.contains(m.group(1))) m.group(1),
      ];
      expect(unknown, isEmpty, reason: 'R4: unknown launch configurations');
    });

    test('R5: every quoted task is a task label', () {
      final labels = taskLabels();
      final unknown = [
        for (final m in RegExp(r'\b[Tt]ask "([^"]+)"').allMatches(readmeText()))
          if (!labels.contains(m.group(1))) m.group(1),
      ];
      expect(unknown, isEmpty, reason: 'R5: unknown tasks');
    });

    test('R6: every script exists and every option is in its usage', () {
      final names = scriptNames();
      final problems = <String>[];
      for (final ref in scriptRefs(readmeText())) {
        if (!names.contains(ref.name)) {
          problems.add('scripts/${ref.name}.sh does not exist');
          continue;
        }
        final word = ref.word;
        if (word == null) {
          continue;
        }
        final token = RegExp('(?<![-\\w])${RegExp.escape(word)}(?![-\\w])');
        if (!usageLines(ref.name).any(token.hasMatch)) {
          problems.add('scripts/${ref.name}.sh: "$word" is not in its usage');
        }
      }
      expect(problems, isEmpty, reason: 'R6');
    });

    test('R7: the feature list names every market source and feature', () {
      final list = featureList(readmeText()).toLowerCase();
      const keywords = [
        'live', 'MVRV', 'Bollinger', 'RSI', 'MACD', 'CVD', 'Fibonacci', //
        'alert', 'group', 'sort', 'icon', 'Traditional Chinese', 'English',
      ];
      expect(
        [
          for (final word in [...marketNames(), ...keywords])
            if (!list.contains(word.toLowerCase())) word,
        ],
        isEmpty,
        reason: 'R7: missing from the feature list',
      );
    });

    test('R8: no sentence says live data is not implemented', () {
      final notImplemented = RegExp('not implemented', caseSensitive: false);
      final live = RegExp('live|stream', caseSensitive: false);
      expect(
        [
          for (final s in sentences(readmeText()))
            if (notImplemented.hasMatch(s) && live.hasMatch(s)) s,
        ],
        isEmpty,
        reason: 'R8',
      );
    });

    test('R9: the layout names every script family and top-level folder', () {
      final layout = section(4);
      final missing = [
        for (final name in scriptNames())
          if (name != '_env' &&
              !name.startsWith('test_') &&
              !RegExp('(?<!\\w)$name(?!\\w)').hasMatch(layout))
            name,
        for (final folder in [
          'lib/', 'test/', 'integration_test/', 'tool/', 'specs/', //
          'scripts/', 'dev_config/', 'test_*',
          // 020: the GitHub flow and the Flutter version pin.
          '.github/workflows/', 'dev_config/flutter-version',
        ])
          if (!layout.contains(folder)) folder,
      ];
      expect(missing, isEmpty, reason: 'R9: missing from the layout');
    });

    test('R10: README names the consistency tests and how to run them (021)',
        () {
      final text = readmeText();
      // R6 checks that --consistency is in the usage of scripts/test.sh.
      expect(refers(text, 'test', '--consistency'), isTrue,
          reason: 'R10: scripts/test.sh --consistency');
      expect(text, contains('test/consistency/'),
          reason: 'R10: the folder of the consistency tests');
    });
  });
}
