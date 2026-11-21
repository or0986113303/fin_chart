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

String hookInput(Object? message, {bool? active}) => jsonEncode({
      'session_id': 'test',
      'hook_event_name': 'Stop',
      if (active != null) 'stop_hook_active': active,
      'last_assistant_message': message,
    });

/// Runs a hook wrapper script with [input] on stdin.
Future<ProcessResult> runScript(String path, String input) async {
  final process = await Process.start('bash', [path]);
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

  group('hook wrappers', () {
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
