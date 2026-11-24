import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/reply_language.dart';

/// Two Han ideographs built at run time, so this file contains no CJK text.
final String zh = String.fromCharCodes([0x8a08, 0x756b]);

/// A full-width colon (CJK punctuation, not a Han ideograph).
final String fullWidthColon = String.fromCharCode(0xff1a);

const String english =
    'The plan is ready and all checks passed; the next step is the task list.';

const String reminderLine =
    'Reminder (CLAUDE.md "Response Language"): reply to the user in '
    'Traditional Chinese, including short messages between tool calls; keep '
    'code, commands, paths and identifiers as they are.';

const String extensionHooksBlock = '''
## Extension Hooks

**Optional Hook**: git
Command: `/speckit-git-commit`
Description: Auto-commit after task generation

Prompt: Commit task changes?
To execute: `/speckit-git-commit`
''';

String hookInput(Object? message, {bool? active, String? transcript}) =>
    jsonEncode({
      'session_id': 'test',
      'hook_event_name': 'Stop',
      if (transcript != null) 'transcript_path': transcript,
      if (active != null) 'stop_hook_active': active,
      'last_assistant_message': message,
    });

/// A PostToolUse hook input pointing at the transcript [path].
String postInput(String? path, {String sessionId = 's1'}) => jsonEncode({
      'session_id': sessionId,
      'hook_event_name': 'PostToolUse',
      if (path != null) 'transcript_path': path,
      'tool_name': 'Bash',
      'tool_input': {'command': 'ls'},
    });

/// Synthetic transcript lines in the format of 006 research Decision 2.
String promptLine(String text) => jsonEncode({
      'type': 'user',
      'uuid': 'u-$text',
      'message': {'role': 'user', 'content': text},
    });

String blockLine(Map<String, Object?> block, {bool sidechain = false}) =>
    jsonEncode({
      'type': 'assistant',
      'uuid': 'a-${block.hashCode}',
      'isSidechain': sidechain,
      'message': {
        'role': 'assistant',
        'content': [block],
      },
    });

String textLine(String value, {bool sidechain = false}) =>
    blockLine({'type': 'text', 'text': value}, sidechain: sidechain);

String thinkingLine(String value) =>
    blockLine({'type': 'thinking', 'thinking': value, 'signature': 'x'});

/// Appends [lines] to [file], each ended by a newline.
void appendLines(File file, List<String> lines) => file.writeAsStringSync(
      lines.map((line) => '$line\n').join(),
      mode: FileMode.append,
    );

/// The per-step reason for the quoted [passages] (006 contract).
String expectedStepReason(List<String> passages, {bool thinking = false}) =>
    'These messages to the user were not in Traditional Chinese: '
    '${passages.map((p) => '"$p"').join(' / ')}. CLAUDE.md requires every '
    'message to the user, including messages between tool calls, in '
    'Traditional Chinese. Write your next messages in Traditional Chinese, '
    'keeping code, commands, paths and identifiers as they are.'
    '${thinking ? ' CLAUDE.md asks for visible thinking in Traditional Chinese too.' : ''}';

/// The end-of-turn reason for the quoted [passages] (006 contract).
String expectedTurnReason(List<String> passages) =>
    'Some of your messages in this turn were not in Traditional Chinese: '
    '${passages.map((p) => '"$p"').join(' / ')}. CLAUDE.md requires every '
    'message to the user in Traditional Chinese. Reply once more in '
    'Traditional Chinese: restate briefly what those messages said, keeping '
    'code, commands, paths and identifiers as they are; do not repeat tool '
    'calls.';

/// A PreToolUse hook input for [toolName] with [input].
String toolInput(
  String toolName,
  Object? input, {
  String sessionId = 's1',
}) =>
    jsonEncode({
      'session_id': sessionId,
      'hook_event_name': 'PreToolUse',
      'tool_name': toolName,
      'tool_input': input,
    });

/// A PreToolUse hook input for an `AskUserQuestion` with one [question].
String askInput(Object? question, {String sessionId = 's1'}) => toolInput(
      'AskUserQuestion',
      {
        'questions': [question],
      },
      sessionId: sessionId,
    );

/// A question with choices written in English.
const Map<String, Object?> englishQuestion = {
  'question': 'Which branch should the emulator script go to?',
  'header': 'Branch',
  'options': [
    {
      'label': 'Commit 005, open 006',
      'description': 'Commit the work first, then create a new branch.',
    },
    {
      'label': 'Add it to 005',
      'description': 'Add a story to the current feature instead.',
    },
  ],
  'multiSelect': false,
};

/// The same question in Chinese with English identifiers inside.
final Map<String, Object?> chineseQuestion = {
  'question': '$zh `scripts/emulator.sh` $zh 005-live-updates?',
  'header': zh,
  'options': [
    {'label': '$zh 006', 'description': '$zh `/speckit-specify` develop'},
    {'label': '$zh 005', 'description': '$zh US5 spec.md'},
  ],
  'multiSelect': false,
};

/// Runs a hook wrapper script with [input] on stdin.
Future<ProcessResult> runScript(
  String path,
  String input, {
  Map<String, String>? environment,
}) async {
  final process = await Process.start('bash', [path], environment: environment);
  process.stdin.write(input);
  await process.stdin.close();
  final out = await process.stdout.transform(utf8.decoder).join();
  final err = await process.stderr.transform(utf8.decoder).join();
  return ProcessResult(process.pid, await process.exitCode, out, err);
}

void main() {
  group('replyProse', () {
    test('removes fenced code blocks, also unclosed ones', () {
      expect(
          replyProse('before\n```dart\nvar words = 1;\n```\nafter'),
          allOf(
            contains('before'),
            contains('after'),
            isNot(contains('words')),
          ));
      expect(
          replyProse('a\n~~~\nhidden text\n~~~\nb'), isNot(contains('hidden')));
      expect(replyProse('a\n```\nhidden text till the end'),
          isNot(contains('hidden')));
    });

    test('removes inline code spans', () {
      final prose = replyProse('run `scripts/check.sh now` and ``a ` b`` then');
      expect(prose, allOf(contains('run'), contains('then')));
      expect(prose, isNot(contains('now')));
      expect(prose, isNot(contains('b`')));
    });

    test('keeps link text and removes link targets and URLs', () {
      final prose = replyProse(
        'see [the spec](specs/004/spec.md) or https://example.com/page here',
      );
      expect(prose, allOf(contains('the spec'), contains('here')));
      expect(prose, isNot(contains('specs')));
      expect(prose, isNot(contains('example')));
    });

    test('removes path-like and identifier-like tokens', () {
      final prose = replyProse(
        'keep lib/a.dart word a_b x=1 me@host a::b C:\\dir spec.md e.g end',
      );
      expect(prose, allOf(contains('keep'), contains('word'), contains('end')));
      for (final token in [
        'lib',
        'a_b',
        'x=1',
        'me@host',
        'a::b',
        'dir',
        'spec.md',
        'e.g'
      ]) {
        expect(prose, isNot(contains(token)), reason: token);
      }
    });
  });

  group('replyVerdict', () {
    test('English prose is sent back', () {
      final verdict = replyVerdict(english);
      expect(verdict.reason, ReplyReason.english);
      expect(verdict.sendBack, isTrue);
      expect(verdict.hanCount, 0);
      expect(verdict.latinCount, greaterThanOrEqualTo(minLatinLetters));
    });

    test('Chinese prose with English paths and commands passes', () {
      final verdict = replyVerdict(
        '$zh `scripts/check.sh` $zh lib/main.dart, run flutter test and commit',
      );
      expect(verdict.reason, ReplyReason.chinese);
      expect(verdict.sendBack, isFalse);
      expect(verdict.hanCount, 4);
    });

    test('a Chinese sentence with a long English error quote passes', () {
      expect(
        replyVerdict(
          '$zh\n\nError: the analyzer reported an undefined name in the file '
          'and stopped the build before any test could run.',
        ).reason,
        ReplyReason.chinese,
      );
    });

    test('a table of file names with a Chinese heading passes', () {
      expect(
        replyVerdict(
          '| $zh | Status |\n| --- | --- |\n| `lib/a.dart` | changed and checked |',
        ).reason,
        ReplyReason.chinese,
      );
    });

    test('code only, short acknowledgements and empty replies pass', () {
      expect(
        replyVerdict(
                '```bash\nscripts/check.sh && git commit -m "message"\n```')
            .reason,
        ReplyReason.tooShort,
      );
      expect(
        replyVerdict('```\n$english\n```').reason,
        ReplyReason.tooShort,
      );
      expect(replyVerdict('Done.').reason, ReplyReason.tooShort);
      expect(
          replyVerdict('Committed (`30b7f5b`).').reason, ReplyReason.tooShort);
      expect(replyVerdict('').reason, ReplyReason.tooShort);
    });

    test('full-width punctuation does not count as Chinese', () {
      expect(
        replyVerdict('The plan is ready$fullWidthColon $english').reason,
        ReplyReason.english,
      );
    });

    test('an English Extension Hooks block alone is sent back', () {
      expect(replyVerdict(extensionHooksBlock).reason, ReplyReason.english);
    });

    test('the minimum is $minLatinLetters Latin letters', () {
      expect(
        replyVerdict('a' * (minLatinLetters - 1)).reason,
        ReplyReason.tooShort,
      );
      expect(replyVerdict('a' * minLatinLetters).reason, ReplyReason.english);
    });
  });

  group('hookVerdict and stopHookOutput', () {
    test('an English reply is blocked with the send-back reason', () {
      for (final input in [
        hookInput(english, active: false),
        hookInput(english)
      ]) {
        expect(hookVerdict(input).reason, ReplyReason.english);
        final output = stopHookOutput(input);
        expect(output, isNotNull);
        expect(jsonDecode(output!), {
          'decision': 'block',
          'reason': sendBackReason,
        });
      }
    });

    test('a turn that was already sent back always ends', () {
      final input = hookInput(english, active: true);
      expect(hookVerdict(input).reason, ReplyReason.alreadySentBack);
      expect(stopHookOutput(input), isNull);
    });

    test('Chinese and short replies end the turn', () {
      expect(stopHookOutput(hookInput('$zh $english')), isNull);
      expect(stopHookOutput(hookInput('Done.')), isNull);
    });

    test('unreadable input ends the turn', () {
      for (final input in [
        '{}',
        '[]',
        'not json',
        '',
        hookInput(3),
        hookInput(null),
        hookInput(''),
      ]) {
        expect(hookVerdict(input).reason, ReplyReason.unreadable,
            reason: input);
        expect(stopHookOutput(input), isNull, reason: input);
      }
    });

    File turnTranscript(List<String> lines) {
      final dir = Directory.systemTemp.createTempSync('stop_turn_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/t.jsonl')..createSync();
      appendLines(file, lines);
      return file;
    }

    final chineseReply = '$zh $zh `scripts/check.sh` $zh';

    test('an English message between tool calls sends the turn back (006)', () {
      final file = turnTranscript([
        promptLine('go'),
        textLine(english),
        textLine(chineseReply),
      ]);
      final output =
          stopHookOutput(hookInput(chineseReply, transcript: file.path));
      expect(output, isNotNull);
      expect(jsonDecode(output!), {
        'decision': 'block',
        'reason': expectedTurnReason([english]),
      });
    });

    test('the turn reason quotes at most 5 passages (006)', () {
      final messages = [for (var i = 0; i < 6; i++) '$english Step $i.'];
      final file = turnTranscript([
        promptLine('go'),
        for (final m in messages) textLine(m),
        textLine(chineseReply),
      ]);
      final output =
          stopHookOutput(hookInput(chineseReply, transcript: file.path));
      expect(
        (jsonDecode(output!) as Map<String, Object?>)['reason'],
        expectedTurnReason(messages.take(5).toList()),
      );
    });

    test('only an English final reply gets the 004 reason (006)', () {
      final file = turnTranscript([
        promptLine('go'),
        textLine(chineseReply),
        textLine(english),
      ]);
      expect(
        jsonDecode(stopHookOutput(hookInput(english, transcript: file.path))!),
        {'decision': 'block', 'reason': sendBackReason},
      );
    });

    test('a turn of Chinese texts and English thinking ends (006)', () {
      final file = turnTranscript([
        textLine(english),
        promptLine('go'),
        thinkingLine(english),
        textLine(chineseReply),
        textLine(chineseReply),
      ]);
      expect(
        stopHookOutput(hookInput(chineseReply, transcript: file.path)),
        isNull,
        reason: 'thinking and earlier turns are never judged at the end',
      );
    });

    test('a turn that was already sent back ends with a transcript (006)', () {
      final file = turnTranscript([promptLine('go'), textLine(english)]);
      expect(
        stopHookOutput(
          hookInput(english, active: true, transcript: file.path),
        ),
        isNull,
      );
    });

    test('an unreadable transcript falls back to the final reply (006)', () {
      final missing = '${Directory.systemTemp.path}/no_such_transcript.jsonl';
      expect(
        jsonDecode(stopHookOutput(hookInput(english, transcript: missing))!),
        {'decision': 'block', 'reason': sendBackReason},
      );
      expect(
        stopHookOutput(hookInput(chineseReply, transcript: missing)),
        isNull,
      );
    });
  });

  group('runReplyLanguage', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('reply_language_'));
    tearDown(() => tmp.deleteSync(recursive: true));

    int run(List<String> args, String stdin, StringBuffer out,
            StringBuffer err) =>
        runReplyLanguage(args, stdin, out, err);

    test('without arguments it runs as the Stop hook', () {
      final out = StringBuffer();
      expect(run([], hookInput(english), out, StringBuffer()), 0);
      expect(jsonDecode(out.toString()), containsPair('decision', 'block'));

      final quiet = StringBuffer();
      expect(run([], hookInput('Done.'), quiet, StringBuffer()), 0);
      expect(quiet.toString(), isEmpty);
    });

    test('--file judges the file content', () {
      final en = File('${tmp.path}/en.md')..writeAsStringSync(english);
      final out = StringBuffer();
      expect(run(['--file', en.path], '', out, StringBuffer()), 1);
      expect(out.toString(), startsWith('send back (english): han=0 latin='));

      final cn = File('${tmp.path}/zh.md')..writeAsStringSync('$zh ok');
      final passOut = StringBuffer();
      expect(run(['--file', cn.path], '', passOut, StringBuffer()), 0);
      expect(passOut.toString().trim(), 'pass (chinese): han=2 latin=2');
    });

    test('usage and I/O errors exit with 2', () {
      for (final args in [
        ['--file'],
        ['--file', '${tmp.path}/missing.md'],
        ['--unknown'],
        ['extra'],
      ]) {
        final err = StringBuffer();
        expect(run(args, '', StringBuffer(), err), 2, reason: '$args');
        expect(err.toString(), isNotEmpty, reason: '$args');
      }
    });
  });

  group('thresholds (006)', () {
    const shortEnglish = 'Run the full check again';

    test('a lower minimum catches a short English description', () {
      expect(replyVerdict(shortEnglish).reason, ReplyReason.tooShort);
      expect(
        replyVerdict(shortEnglish, minLatin: minDescriptionLetters).reason,
        ReplyReason.english,
      );
      expect(minDescriptionLetters, 10);
      expect(
        replyVerdict('List files', minLatin: minDescriptionLetters).reason,
        ReplyReason.tooShort,
        reason: '9 letters stay below the description minimum',
      );
    });

    test('--file with --min uses the given minimum', () {
      final tmp = Directory.systemTemp.createTempSync('reply_language_min_');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final file = File('${tmp.path}/d.txt')..writeAsStringSync(shortEnglish);
      final out = StringBuffer();
      expect(
        runReplyLanguage(
          ['--file', file.path, '--min', '10'],
          '',
          out,
          StringBuffer(),
        ),
        1,
      );
      expect(out.toString(), startsWith('send back (english)'));
      final err = StringBuffer();
      expect(
        runReplyLanguage(
          ['--file', file.path, '--min', 'x'],
          '',
          StringBuffer(),
          err,
        ),
        2,
      );
    });
  });

  group('hook state (006)', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('hook_state_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('a missing or corrupt state file gives an empty state', () {
      final missing = loadHookState(dir.path, 'abc');
      expect(missing.offset, isNull);
      expect(missing.denied, isEmpty);

      File('${dir.path}/bad.json').writeAsStringSync('not json');
      final corrupt = loadHookState(dir.path, 'bad');
      expect(corrupt.offset, isNull);
      expect(corrupt.denied, isEmpty);

      File('${dir.path}/neg.json').writeAsStringSync('{"offset": -3}');
      expect(loadHookState(dir.path, 'neg').offset, isNull);
    });

    test('save and load round-trip', () {
      final state = const HookState().withOffset(120).withDenied('h1');
      saveHookState(dir.path, 'abc', state);
      final loaded = loadHookState(dir.path, 'abc');
      expect(loaded.offset, 120);
      expect(loaded.denied, ['h1']);
    });

    test('a session id that is not a plain name is never used as a path', () {
      saveHookState(dir.path, '../escape', const HookState().withOffset(1));
      expect(File('${dir.parent.path}/escape.json').existsSync(), isFalse);
      expect(loadHookState(dir.path, '../escape').offset, isNull);
    });

    test('denied keeps the last $maxDenied hashes', () {
      var state = const HookState();
      for (var i = 0; i < maxDenied + 5; i++) {
        state = state.withDenied('h$i');
      }
      expect(state.denied, hasLength(maxDenied));
      expect(state.denied.first, 'h5');
      expect(state.denied.last, 'h${maxDenied + 4}');
    });

    test('the input hash ignores the key order and differs per tool', () {
      final a = inputHash('Bash', {'command': 'ls', 'description': 'x'});
      final b = inputHash('Bash', {'description': 'x', 'command': 'ls'});
      expect(a, b);
      expect(a, matches(RegExp(r'^[0-9a-f]{16}$')));
      expect(
          inputHash('Read', {'command': 'ls', 'description': 'x'}), isNot(a));
      expect(
          inputHash('Bash', {'command': 'ls', 'description': 'y'}), isNot(a));
    });
  });

  group('pre-tool (006 US1)', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('pre_tool_'));
    tearDown(() => dir.deleteSync(recursive: true));

    String? pre(String stdin) => preToolOutput(stdin, stateDir: dir.path);

    test('an English question is denied with the rewrite reason', () {
      final output = pre(askInput(englishQuestion));
      expect(output, isNotNull);
      expect(jsonDecode(output!), {
        'hookSpecificOutput': {
          'hookEventName': 'PreToolUse',
          'permissionDecision': 'deny',
          'permissionDecisionReason': askUserQuestionReason,
        },
      });
    });

    test('a Chinese question with English identifiers is shown', () {
      expect(pre(askInput(chineseQuestion)), isNull);
    });

    test('the same English question is denied only once', () {
      expect(pre(askInput(englishQuestion)), isNotNull);
      expect(pre(askInput(englishQuestion)), isNull);
      expect(
        pre(askInput(englishQuestion, sessionId: 'other')),
        isNotNull,
        reason: 'another session has its own state',
      );
    });

    test('a changed English question is denied again', () {
      expect(pre(askInput(englishQuestion)), isNotNull);
      final changed = jsonDecode(jsonEncode(englishQuestion));
      (changed as Map<String, Object?>)['header'] = 'Branch name';
      expect(pre(askInput(changed)), isNotNull);
    });

    test('short English texts are judged together', () {
      final question = {
        'question': 'Which one?',
        'header': 'Pick',
        'options': [
          {'label': 'First option', 'description': 'Use the first one'},
          {'label': 'Second option', 'description': 'Use the second one'},
        ],
        'multiSelect': false,
      };
      expect(pre(askInput(question)), isNotNull);
    });

    test('other tools and a Chinese command description pass', () {
      expect(
        pre(toolInput('Read', {'file_path': 'lib/main.dart'})),
        isNull,
      );
      expect(
        pre(toolInput('Bash', {'command': 'ls', 'description': '$zh ls'})),
        isNull,
      );
    });

    test('malformed input passes', () {
      for (final stdin in [
        '',
        'not json',
        '[]',
        '{}',
        jsonEncode({'tool_name': 'AskUserQuestion', 'tool_input': {}}),
        jsonEncode({
          'session_id': 's1',
          'tool_name': 'AskUserQuestion',
          'tool_input': 'x',
        }),
        jsonEncode({
          'session_id': 's1',
          'tool_name': 'AskUserQuestion',
          'tool_input': {'questions': 'x'},
        }),
      ]) {
        expect(pre(stdin), isNull, reason: stdin);
      }
    });

    String bashInput(String? description) => toolInput('Bash', {
          'command': 'scripts/check.sh',
          if (description != null) 'description': description,
        });

    test('an English command description is denied (006 US4)', () {
      final output = pre(bashInput('Run the full check again'));
      expect(output, isNotNull);
      expect(jsonDecode(output!), {
        'hookSpecificOutput': {
          'hookEventName': 'PreToolUse',
          'permissionDecision': 'deny',
          'permissionDecisionReason': 'The command description "Run the full '
              'check again" is not in Traditional Chinese. Run the same '
              'command again with the description in Traditional Chinese, '
              'keeping code, commands, paths and identifiers as they are.',
        },
      });
    });

    test('Chinese, short and missing descriptions pass (006 US4)', () {
      expect(pre(bashInput('$zh scripts/check.sh')), isNull);
      expect(pre(bashInput('List files')), isNull,
          reason: 'below $minDescriptionLetters letters');
      expect(pre(bashInput(null)), isNull);
      expect(pre(bashInput('')), isNull);
    });

    test('the same English command is denied only once (006 US4)', () {
      expect(pre(bashInput('Run the full check again')), isNotNull);
      expect(pre(bashInput('Run the full check again')), isNull);
    });
  });

  group('post-tool (006 US2)', () {
    late Directory dir;
    late File transcript;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('post_tool_');
      transcript = File('${dir.path}/t.jsonl')..createSync();
    });
    tearDown(() => dir.deleteSync(recursive: true));

    String stateDir() => '${dir.path}/hooks';
    String? post([String? path]) =>
        postToolOutput(postInput(path ?? transcript.path),
            stateDir: stateDir());
    String reasonOf(String? output) =>
        (jsonDecode(output!) as Map<String, Object?>)['reason']! as String;

    test('an English text block since the last step is reported', () {
      appendLines(transcript, [promptLine('go'), textLine('$zh $zh')]);
      expect(post(), isNull);
      appendLines(transcript, [textLine(english)]);
      final output = post();
      expect(output, isNotNull);
      expect(jsonDecode(output!), {
        'decision': 'block',
        'reason': expectedStepReason([english]),
      });
    });

    test('passages are cut at 120 characters, newlines become spaces', () {
      final long = List.filled(10, 'Every check passed again today.').join(' ');
      final lines = 'First line of the summary here.\nSecond line follows it.';
      appendLines(transcript, [
        promptLine('go'),
        textLine(long),
        textLine(lines),
        textLine(english),
        textLine('$english Fourth.'),
      ]);
      expect(
        reasonOf(post()),
        expectedStepReason([
          '${long.substring(0, 120)}…',
          lines.replaceAll('\n', ' '),
          english,
        ]),
        reason: 'at most 3 passages',
      );
    });

    test('Chinese, short and code-only blocks pass', () {
      appendLines(transcript, [
        promptLine('go'),
        textLine('$zh $english'),
        textLine('Done.'),
        textLine('```\n$english\n```'),
      ]);
      expect(post(), isNull);
    });

    test('a block is judged once; the offset reaches the file end', () {
      appendLines(transcript, [promptLine('go'), textLine(english)]);
      expect(post(), isNotNull);
      expect(post(), isNull);
      expect(
        loadHookState(stateDir(), 's1').offset,
        transcript.lengthSync(),
      );
    });

    test('English thinking is reported with its prefix', () {
      appendLines(transcript, [promptLine('go'), thinkingLine(english)]);
      expect(
        reasonOf(post()),
        expectedStepReason(['thinking: $english'], thinking: true),
      );
    });

    test('empty thinking and sidechain text are never judged', () {
      appendLines(transcript, [
        promptLine('go'),
        thinkingLine(''),
        textLine(english, sidechain: true),
      ]);
      expect(post(), isNull);
    });

    test('without a state file only the current turn is judged', () {
      appendLines(transcript, [
        promptLine('first'),
        textLine(english),
        promptLine('second'),
        textLine('$zh $zh'),
      ]);
      expect(post(), isNull);
      appendLines(transcript, [textLine('$english Again.')]);
      expect(reasonOf(post()), expectedStepReason(['$english Again.']));
    });

    test('an unreadable state file resets to the current turn', () {
      appendLines(transcript, [
        promptLine('first'),
        textLine(english),
        promptLine('second'),
      ]);
      Directory(stateDir()).createSync();
      File('${stateDir()}/s1.json').writeAsStringSync('not json');
      expect(post(), isNull);
    });

    test('a transcript shorter than the offset resets to the current turn', () {
      saveHookState(stateDir(), 's1', const HookState().withOffset(1 << 20));
      appendLines(transcript, [
        promptLine('first'),
        textLine(english),
        promptLine('second'),
        textLine('$english Now.'),
      ]);
      expect(reasonOf(post()), expectedStepReason(['$english Now.']));
    });

    test('a missing transcript or malformed input prints nothing', () {
      expect(post('${dir.path}/missing.jsonl'), isNull);
      for (final stdin in [
        '',
        'not json',
        '{}',
        jsonEncode({'session_id': 's1'}),
        jsonEncode({'transcript_path': transcript.path}),
      ]) {
        expect(postToolOutput(stdin, stateDir: stateDir()), isNull,
            reason: stdin);
      }
    });
  });

  group('hook wrappers', () {
    test('the pre-tool hook denies an English question once (006)', () async {
      const script = 'dev_config/claude/hooks/pre_tool_language.sh';
      final state = Directory.systemTemp.createTempSync('pre_tool_wrapper_');
      addTearDown(() => state.deleteSync(recursive: true));
      final env = {'FIN_CHART_HOOK_STATE_DIR': state.path};

      final denied =
          await runScript(script, askInput(englishQuestion), environment: env);
      expect(denied.exitCode, 0, reason: '${denied.stderr}');
      expect(
        jsonDecode((denied.stdout as String).trim()),
        containsPair('hookSpecificOutput', isA<Map<String, Object?>>()),
      );

      final again =
          await runScript(script, askInput(englishQuestion), environment: env);
      expect(again.exitCode, 0);
      expect(again.stdout, isEmpty);

      final chinese =
          await runScript(script, askInput(chineseQuestion), environment: env);
      expect(chinese.exitCode, 0);
      expect(chinese.stdout, isEmpty);
    });

    test('the pre-tool hook exits 0 without dart (006)', () async {
      final home = Directory.systemTemp.createTempSync('no_dart_home_');
      addTearDown(() => home.deleteSync(recursive: true));
      final result = await runScript(
        'dev_config/claude/hooks/pre_tool_language.sh',
        askInput(englishQuestion),
        environment: {'HOME': home.path, 'PATH': '/usr/bin:/bin'},
      );
      expect(result.exitCode, 0);
      expect(result.stdout, isEmpty);
    });

    test('the post-tool hook reports an English block once (006)', () async {
      const script = 'dev_config/claude/hooks/post_tool_language.sh';
      final dir = Directory.systemTemp.createTempSync('post_tool_wrapper_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/t.jsonl')..createSync();
      appendLines(file, [promptLine('go'), textLine(english)]);
      final env = {'FIN_CHART_HOOK_STATE_DIR': '${dir.path}/hooks'};

      final reported =
          await runScript(script, postInput(file.path), environment: env);
      expect(reported.exitCode, 0, reason: '${reported.stderr}');
      expect(
        jsonDecode((reported.stdout as String).trim()),
        {
          'decision': 'block',
          'reason': expectedStepReason([english])
        },
      );

      final again =
          await runScript(script, postInput(file.path), environment: env);
      expect(again.exitCode, 0);
      expect(again.stdout, isEmpty);
    });

    test('the post-tool hook exits 0 without dart (006)', () async {
      final home = Directory.systemTemp.createTempSync('no_dart_home_');
      addTearDown(() => home.deleteSync(recursive: true));
      final result = await runScript(
        'dev_config/claude/hooks/post_tool_language.sh',
        postInput('${home.path}/t.jsonl'),
        environment: {'HOME': home.path, 'PATH': '/usr/bin:/bin'},
      );
      expect(result.exitCode, 0);
      expect(result.stdout, isEmpty);
    });

    test('the prompt hook prints the reminder line', () async {
      final result = await runScript(
        'dev_config/claude/hooks/prompt_language_reminder.sh',
        '{}',
      );
      expect(result.exitCode, 0);
      expect(result.stdout, '$reminderLine\n');
    });

    test('the Stop hook blocks English once and always exits 0', () async {
      const script = 'dev_config/claude/hooks/stop_reply_language.sh';
      final blocked = await runScript(script, hookInput(english));
      expect(blocked.exitCode, 0, reason: '${blocked.stderr}');
      expect(
        jsonDecode((blocked.stdout as String).trim()),
        {'decision': 'block', 'reason': sendBackReason},
      );

      final again = await runScript(script, hookInput(english, active: true));
      expect(again.exitCode, 0);
      expect(again.stdout, isEmpty);

      final broken = await runScript(script, 'not json');
      expect(broken.exitCode, 0);
      expect(broken.stdout, isEmpty);
    });
  });
}
