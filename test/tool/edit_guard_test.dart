import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/edit_guard.dart';

/// A `tool_use` line in the shape of research.md D1: one line per call, the
/// calls of one message sharing `message.id`.
String toolLine(
  String messageId,
  String id,
  String name,
  Map<String, Object?> input, {
  bool sidechain = false,
}) =>
    jsonEncode({
      'type': 'assistant',
      'isSidechain': sidechain,
      'uuid': 'u-$id',
      'requestId': 'req-$messageId',
      'message': {
        'id': messageId,
        'role': 'assistant',
        'content': [
          {'type': 'tool_use', 'id': id, 'name': name, 'input': input},
        ],
      },
    });

String textLine(String messageId, String text) => jsonEncode({
      'type': 'assistant',
      'isSidechain': false,
      'message': {
        'id': messageId,
        'role': 'assistant',
        'content': [
          {'type': 'text', 'text': text},
        ],
      },
    });

String resultLine(String id) => jsonEncode({
      'type': 'user',
      'isSidechain': false,
      'message': {
        'role': 'user',
        'content': [
          {'type': 'tool_result', 'tool_use_id': id, 'content': 'ok'},
        ],
      },
    });

String promptLine(String text) => jsonEncode({
      'type': 'user',
      'isSidechain': false,
      'message': {'role': 'user', 'content': text},
    });

Map<String, Object?> edit(String path) =>
    {'file_path': path, 'old_string': 'a', 'new_string': 'b'};

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('edit_guard_test');
  });

  tearDown(() {
    dir.deleteSync(recursive: true);
  });

  /// Writes [lines] as a transcript; returns its path.
  String transcript(List<String> lines, {bool trailingNewline = true}) {
    final file = File('${dir.path}/t.jsonl');
    file.writeAsStringSync(lines.join('\n') + (trailingNewline ? '\n' : ''));
    return file.path;
  }

  group('transcript', () {
    test('reads every tool call with its message, id, name, input and order',
        () {
      final path = transcript([
        promptLine('go'),
        textLine('m1', 'Editing.'),
        toolLine('m1', 't1', 'Edit', edit('/p/lib/a.dart')),
        toolLine('m1', 't2', 'Bash', {'command': 'ls'}),
        resultLine('t1'),
        resultLine('t2'),
        toolLine('m2', 't3', 'Write', {'file_path': '/p/b.md', 'content': 'x'}),
      ]);
      final calls = readToolCalls(path);
      expect([for (final c in calls) c.toolUseId], ['t1', 't2', 't3']);
      expect([for (final c in calls) c.messageId], ['m1', 'm1', 'm2']);
      expect([for (final c in calls) c.name], ['Edit', 'Bash', 'Write']);
      expect(calls.first.input['file_path'], '/p/lib/a.dart');
      expect(calls[0].lineIndex < calls[1].lineIndex, isTrue);
      expect(calls[1].lineIndex < calls[2].lineIndex, isTrue);
    });

    test(
        'sidechain lines, unreadable lines and an incomplete last line are '
        'skipped', () {
      final path = transcript(
        [
          toolLine('m1', 't1', 'Edit', edit('/p/a.dart'), sidechain: true),
          '{not json',
          toolLine('m2', 't2', 'Edit', edit('/p/a.dart')),
          toolLine('m2', 't3', 'Edit', edit('/p/a.dart')).substring(0, 40),
        ],
        trailingNewline: false,
      );
      expect([for (final c in readToolCalls(path)) c.toolUseId], ['t2']);
    });

    test('the calls of the last message are found beyond the first tail', () {
      final filler = [
        for (var i = 0; i < 400; i++) textLine('old$i', 'x' * 500),
      ];
      final path = transcript([
        ...filler,
        toolLine('m9', 't1', 'Write', {
          'file_path': '/p/a.dart',
          'content': 'y' * 100000,
        }),
        toolLine('m9', 't2', 'Edit', edit('/p/a.dart')),
      ]);
      expect(File(path).lengthSync(), greaterThan(64 * 1024 * 3));
      final calls = readToolCalls(path);
      expect(
        [
          for (final c in calls)
            if (c.messageId == 'm9') c.toolUseId
        ],
        ['t1', 't2'],
      );
    });

    test('a missing file gives no calls', () {
      expect(readToolCalls('${dir.path}/missing.jsonl'), isEmpty);
    });
  });

  group('paths', () {
    test('a relative path is resolved against the base', () {
      expect(normalisePath('lib/a.dart', '/p'), '/p/lib/a.dart');
      expect(normalisePath('../x/a.dart', '/p/q'), '/p/x/a.dart');
    });

    test('dot segments and repeated separators are removed', () {
      expect(normalisePath('/p/./lib/../lib//a.dart', '/z'), '/p/lib/a.dart');
      expect(normalisePath('./a.dart', '/p/'), '/p/a.dart');
    });

    test('an absolute path ignores the base', () {
      expect(normalisePath('/p/a.dart', '/other'), '/p/a.dart');
    });
  });

  group('pre-edit', () {
    /// The PreToolUse input for the call [id] of [name] with [input].
    Map<String, Object?> hookInput(
      String path,
      String name,
      Map<String, Object?> input, {
      String? id,
    }) =>
        {
          'session_id': 's1',
          'hook_event_name': 'PreToolUse',
          'transcript_path': path,
          'cwd': '/p',
          'tool_name': name,
          'tool_input': input,
          if (id != null) 'tool_use_id': id,
        };

    test('a second edit of the same Dart file in one message is refused', () {
      final path = transcript([
        toolLine('m1', 't1', 'Edit', edit('/p/lib/a.dart')),
        toolLine('m1', 't2', 'Edit', edit('/p/lib/a.dart')),
      ]);
      final reason = preEditDecision(
        hookInput(path, 'Edit', edit('/p/lib/a.dart'), id: 't2'),
      );
      expect(reason, isNotNull);
      expect(reason, contains('/p/lib/a.dart'));
      expect(reason, contains('one Edit or Write per Dart file per message'));
    });

    test('Write after Edit, Edit after Write and the third of three', () {
      final write = {'file_path': '/p/a.dart', 'content': 'x'};
      final path = transcript([
        toolLine('m1', 't1', 'Edit', edit('/p/a.dart')),
        toolLine('m1', 't2', 'Write', write),
        toolLine('m2', 't3', 'Write', write),
        toolLine('m2', 't4', 'Edit', edit('/p/a.dart')),
        toolLine('m2', 't5', 'Edit', edit('/p/a.dart')),
      ]);
      for (final (id, name, input) in [
        ('t2', 'Write', write),
        ('t4', 'Edit', edit('/p/a.dart')),
        ('t5', 'Edit', edit('/p/a.dart')),
      ]) {
        expect(
          preEditDecision(hookInput(path, name, input, id: id)),
          isNotNull,
          reason: id,
        );
      }
    });

    test('two spellings of one path are the same file', () {
      final path = transcript([
        toolLine('m1', 't1', 'Edit', edit('/p/lib/../lib/a.dart')),
        toolLine('m1', 't2', 'Edit', edit('lib/a.dart')),
      ]);
      expect(
        preEditDecision(hookInput(path, 'Edit', edit('lib/a.dart'), id: 't2')),
        isNotNull,
      );
    });

    test(
        'the first call of a batch, another Dart file, a non-Dart file and '
        'an earlier message pass', () {
      final path = transcript([
        toolLine('m0', 't0', 'Edit', edit('/p/a.dart')),
        resultLine('t0'),
        toolLine('m1', 't1', 'Edit', edit('/p/a.dart')),
        toolLine('m1', 't2', 'Edit', edit('/p/b.dart')),
        toolLine('m1', 't3', 'Edit', edit('/p/notes.md')),
        toolLine('m1', 't4', 'Edit', edit('/p/notes.md')),
      ]);
      for (final (id, file) in [
        ('t1', '/p/a.dart'),
        ('t2', '/p/b.dart'),
        ('t4', '/p/notes.md'),
      ]) {
        expect(
          preEditDecision(hookInput(path, 'Edit', edit(file), id: id)),
          isNull,
          reason: id,
        );
      }
    });

    test('without tool_use_id the call is found by its name and input', () {
      final path = transcript([
        toolLine('m1', 't1', 'Edit', edit('/p/a.dart')),
        toolLine('m1', 't2', 'Edit', {
          'file_path': '/p/a.dart',
          'old_string': 'c',
          'new_string': 'd',
        }),
      ]);
      expect(
        preEditDecision(
          hookInput(path, 'Edit', {
            'file_path': '/p/a.dart',
            'old_string': 'c',
            'new_string': 'd',
          }),
        ),
        isNotNull,
      );
      expect(
        preEditDecision(hookInput(path, 'Edit', edit('/p/a.dart'))),
        isNull,
        reason: 'the first call',
      );
    });

    test('refused also when the first edit failed', () {
      final path = transcript([
        toolLine('m1', 't1', 'Edit', edit('/p/a.dart')),
        jsonEncode({
          'type': 'user',
          'isSidechain': false,
          'message': {
            'role': 'user',
            'content': [
              {
                'type': 'tool_result',
                'tool_use_id': 't1',
                'is_error': true,
                'content': 'String to replace not found',
              },
            ],
          },
        }),
        toolLine('m1', 't2', 'Edit', edit('/p/a.dart')),
      ]);
      expect(
        preEditDecision(hookInput(path, 'Edit', edit('/p/a.dart'), id: 't2')),
        isNotNull,
      );
    });

    test('sidechain calls pass and do not count', () {
      final path = transcript([
        toolLine('m1', 't1', 'Edit', edit('/p/a.dart'), sidechain: true),
        toolLine('m1', 't2', 'Edit', edit('/p/a.dart'), sidechain: true),
        toolLine('m2', 't3', 'Edit', edit('/p/a.dart')),
      ]);
      expect(
        preEditDecision(hookInput(path, 'Edit', edit('/p/a.dart'), id: 't2')),
        isNull,
      );
      expect(
        preEditDecision(hookInput(path, 'Edit', edit('/p/a.dart'), id: 't3')),
        isNull,
      );
    });

    test('not found, a missing transcript or missing fields pass', () {
      final path = transcript([
        toolLine('m1', 't1', 'Edit', edit('/p/a.dart')),
        toolLine('m1', 't2', 'Edit', edit('/p/a.dart')),
      ]);
      expect(
        preEditDecision(hookInput(path, 'Edit', edit('/p/a.dart'), id: 'tX')),
        isNull,
      );
      expect(
        preEditDecision(
          hookInput('${dir.path}/none.jsonl', 'Edit', edit('/p/a.dart')),
        ),
        isNull,
      );
      expect(preEditDecision({'tool_name': 'Edit'}), isNull);
      expect(
        preEditDecision({
          'transcript_path': path,
          'tool_name': 'Edit',
          'tool_use_id': 't2',
        }),
        isNull,
      );
    });

    test('the command line prints the deny JSON or nothing, exit 0', () {
      final path = transcript([
        toolLine('m1', 't1', 'Edit', edit('/p/a.dart')),
        toolLine('m1', 't2', 'Edit', edit('/p/a.dart')),
      ]);
      String run(String stdin) {
        final out = StringBuffer();
        final code =
            runEditGuard(['--hook', 'pre-edit'], stdin, out, StringBuffer());
        expect(code, 0);
        return out.toString().trim();
      }

      final deny = jsonDecode(
        run(jsonEncode(hookInput(path, 'Edit', edit('/p/a.dart'), id: 't2'))),
      ) as Map<String, Object?>;
      final output = deny['hookSpecificOutput']! as Map<String, Object?>;
      expect(output['hookEventName'], 'PreToolUse');
      expect(output['permissionDecision'], 'deny');
      expect(output['permissionDecisionReason'], contains('/p/a.dart'));
      expect(
        run(jsonEncode(hookInput(path, 'Edit', edit('/p/a.dart'), id: 't1'))),
        isEmpty,
      );
      expect(run('{not json'), isEmpty);
    });
  });

  group('pre-edit wrapper', () {
    /// Runs the installed-form wrapper with [stdin]; returns (exit, stdout).
    Future<(int, String)> runWrapper(String stdin) async {
      final process = await Process.start(
        'bash',
        ['dev_config/claude/hooks/pre_edit_guard.sh'],
        environment: {'CLAUDE_PROJECT_DIR': Directory.current.path},
      );
      process.stdin.write(stdin);
      await process.stdin.close();
      final out = await process.stdout.transform(utf8.decoder).join();
      await process.stderr.drain<void>();
      return (await process.exitCode, out.trim());
    }

    Map<String, Object?> input(String path, String id) => {
          'session_id': 's1',
          'hook_event_name': 'PreToolUse',
          'transcript_path': path,
          'cwd': '/p',
          'tool_name': 'Edit',
          'tool_input': edit('/p/a.dart'),
          'tool_use_id': id,
        };

    test('denies a second edit, passes a first, exit 0 always', () async {
      final path = transcript([
        toolLine('m1', 't1', 'Edit', edit('/p/a.dart')),
        toolLine('m1', 't2', 'Edit', edit('/p/a.dart')),
      ]);
      final (secondCode, secondOut) =
          await runWrapper(jsonEncode(input(path, 't2')));
      expect(secondCode, 0);
      expect(secondOut, contains('"permissionDecision":"deny"'));

      final (firstCode, firstOut) =
          await runWrapper(jsonEncode(input(path, 't1')));
      expect(firstCode, 0);
      expect(firstOut, isEmpty);

      final (badCode, badOut) = await runWrapper('{not json');
      expect(badCode, 0);
      expect(badOut, isEmpty);
    });
  });

  group('analyzer verdict', () {
    /// `dart analyze <file>` output with [issues] in its real shape.
    String analyzeOutput(List<String> issues) => [
          'Analyzing a.dart...',
          '',
          ...issues,
          '',
          issues.isEmpty
              ? 'No issues found!'
              : '${issues.length} issue${issues.length == 1 ? '' : 's'} found.',
        ].join('\n');

    String warning(String code, {String message = 'Something.'}) =>
        'warning - lib/a.dart:3:8 - $message - $code';

    test('no issues is clean', () {
      final result = analyzerVerdict(analyzeOutput(const []));
      expect(result.verdict, Verdict.clean);
      expect(result.output, isNull);
    });

    test('each "not used yet" warning alone and mixed is information only', () {
      for (final code in notUsedYetCodes) {
        expect(
          analyzerVerdict(analyzeOutput([warning(code)])).verdict,
          Verdict.informationOnly,
          reason: code,
        );
      }
      final result = analyzerVerdict(
        analyzeOutput([
          warning(
            'unused_import',
            message:
                "Unused import: 'b.dart'. Try removing the import directive",
          ),
          warning('unused_element'),
        ]),
      );
      expect(result.verdict, Verdict.informationOnly);
      final json = jsonDecode(result.output!) as Map<String, Object?>;
      final output = json['hookSpecificOutput']! as Map<String, Object?>;
      expect(output['hookEventName'], 'PostToolUse');
      final context = output['additionalContext']! as String;
      expect(context, contains('unused_import'));
      expect(context, contains('unused_element'));
      expect(context, contains("Unused import: 'b.dart'"));
      expect(context, contains('scripts/check.sh'));
    });

    test('an error, another warning or an info lint blocks', () {
      for (final issues in [
        [
          "  error - lib/a.dart:5:3 - Undefined name 'x'. - undefined_identifier"
        ],
        [warning('unused_import'), warning('dead_code')],
        [
          warning('unused_import'),
          '   info - lib/a.dart:9:1 - Use const. - prefer_const_constructors',
        ],
        [
          warning('unused_import'),
          "  error - lib/a.dart:5:3 - Undefined name 'x'. - undefined_identifier",
        ],
      ]) {
        final result = analyzerVerdict(analyzeOutput(issues));
        expect(result.verdict, Verdict.blocking, reason: '$issues');
        expect(result.output, isNull);
      }
    });

    test('an issue line that cannot be parsed blocks', () {
      expect(
        analyzerVerdict(
          analyzeOutput([warning('unused_import'), 'warning - garbled']),
        ).verdict,
        Verdict.blocking,
      );
    });

    test('the command line exits 0, 10 or 2', () {
      int run(List<String> issues, StringBuffer out) {
        final file = File('${dir.path}/analyze.txt')
          ..writeAsStringSync(analyzeOutput(issues));
        return runEditGuard(
          ['--analyzer-verdict', file.path],
          '',
          out,
          StringBuffer(),
        );
      }

      expect(run(const [], StringBuffer()), 0);
      final info = StringBuffer();
      expect(run([warning('unused_field')], info), 10);
      expect(info.toString(), contains('additionalContext'));
      expect(run([warning('dead_code')], StringBuffer()), 2);
      expect(
        runEditGuard(
          ['--analyzer-verdict', '${dir.path}/missing.txt'],
          '',
          StringBuffer(),
          StringBuffer(),
        ),
        2,
      );
    });
  });

  group('post-edit wrapper', () {
    /// Writes [source] to a temporary file named [name], runs the analyzer
    /// hook on it; returns (exit, stdout, stderr).
    Future<(int, String, String)> runHook(String name, String source) async {
      final file = File('${dir.path}/$name')..writeAsStringSync(source);
      final process = await Process.start(
        'bash',
        ['dev_config/claude/hooks/post_edit_analyze.sh'],
        environment: {'CLAUDE_PROJECT_DIR': Directory.current.path},
      );
      process.stdin.write(
        jsonEncode({
          'hook_event_name': 'PostToolUse',
          'tool_name': 'Write',
          'tool_input': {'file_path': file.path, 'content': source},
        }),
      );
      await process.stdin.close();
      final out = process.stdout.transform(utf8.decoder).join();
      final err = process.stderr.transform(utf8.decoder).join();
      return (await process.exitCode, (await out).trim(), (await err).trim());
    }

    test(
      'only an unused import passes with information; an undefined name '
      'blocks; a clean file and a non-Dart file pass silently',
      () async {
        final (infoCode, infoOut, _) = await runHook(
          'unused.dart',
          "import 'dart:io';\n\nvoid main() {}\n",
        );
        expect(infoCode, 0);
        expect(infoOut, contains('additionalContext'));
        expect(infoOut, contains('unused_import'));

        final (blockCode, blockOut, blockErr) = await runHook(
          'broken.dart',
          "import 'dart:io';\n\nvoid main() {\n  print(missing);\n}\n",
        );
        expect(blockCode, 2);
        expect(blockOut, isEmpty);
        // With an error the analyzer does not report the unused import as
        // well; mixed issues are covered by the verdict unit tests.
        expect(blockErr, contains('undefined_identifier'));

        final (cleanCode, cleanOut, _) =
            await runHook('clean.dart', 'void main() {}\n');
        expect(cleanCode, 0);
        expect(cleanOut, isEmpty);

        final (mdCode, mdOut, _) = await runHook('notes.md', '# Notes\n');
        expect(mdCode, 0);
        expect(mdOut, isEmpty);
      },
      timeout: const Timeout(Duration(minutes: 3)),
    );
  });
}
