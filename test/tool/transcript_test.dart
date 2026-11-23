import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/transcript.dart';

/// Synthetic transcript lines in the format of research Decision 2.
String userPrompt(String uuid, String text) => jsonEncode({
      'type': 'user',
      'uuid': uuid,
      'message': {'role': 'user', 'content': text},
    });

String metaUser(String uuid) => jsonEncode({
      'type': 'user',
      'uuid': uuid,
      'isMeta': true,
      'message': {
        'role': 'user',
        'content': [
          {'type': 'text', 'text': 'skill instructions'},
        ],
      },
    });

String toolResult(String uuid) => jsonEncode({
      'type': 'user',
      'uuid': uuid,
      'message': {
        'role': 'user',
        'content': [
          {'type': 'tool_result', 'tool_use_id': 't1', 'content': 'ok'},
        ],
      },
    });

String assistant(String uuid, Map<String, Object?> block,
        {bool sidechain = false}) =>
    jsonEncode({
      'type': 'assistant',
      'uuid': uuid,
      'isSidechain': sidechain,
      'message': {
        'role': 'assistant',
        'content': [block],
      },
    });

String text(String uuid, String value, {bool sidechain = false}) =>
    assistant(uuid, {'type': 'text', 'text': value}, sidechain: sidechain);

String thinking(String uuid, String value) =>
    assistant(uuid, {'type': 'thinking', 'thinking': value});

String toolUse(String uuid) => assistant(uuid, {
      'type': 'tool_use',
      'id': 't1',
      'name': 'Bash',
      'input': {'command': 'ls', 'description': 'List files'},
    });

String other(String type) => jsonEncode({'type': type, 'data': 1});

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('transcript_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  /// Writes [lines] (each followed by a newline) and returns the path.
  String write(List<String> lines, {String tail = ''}) {
    final file = File('${dir.path}/t.jsonl')
      ..writeAsStringSync('${lines.map((l) => '$l\n').join()}$tail');
    return file.path;
  }

  group('readTranscript', () {
    test('returns text and thinking blocks in file order', () {
      final path = write([
        userPrompt('u1', 'hello'),
        thinking('a1', 'plan'),
        text('a2', 'first'),
        toolUse('a3'),
        toolResult('u2'),
        text('a4', 'second'),
      ]);
      final chunk = readTranscript(path)!;
      expect(chunk.blocks.map((b) => (b.uuid, b.kind, b.text)), [
        ('a1', BlockKind.thinking, 'plan'),
        ('a2', BlockKind.text, 'first'),
        ('a4', BlockKind.text, 'second'),
      ]);
      expect(chunk.endOffset, File(path).lengthSync());
    });

    test('ignores other line types, sidechains and empty thinking', () {
      final path = write([
        other('attachment'),
        other('api-request'),
        other('queue-operation'),
        other('system'),
        text('s1', 'sub-agent text', sidechain: true),
        thinking('a1', ''),
        text('a2', 'kept'),
      ]);
      expect(readTranscript(path)!.blocks.map((b) => b.uuid), ['a2']);
    });

    test('reads only the lines after an offset', () {
      final first = text('a1', 'old');
      final path = write([first, text('a2', 'new')]);
      final offset = utf8.encode('$first\n').length;
      final chunk = readTranscript(path, from: offset)!;
      expect(chunk.blocks.map((b) => b.uuid), ['a2']);
      expect(chunk.endOffset, File(path).lengthSync());
    });

    test('does not consume a trailing partial line', () {
      final complete = text('a1', 'done');
      final path = write([complete], tail: '{"type":"assistant","uu');
      final chunk = readTranscript(path)!;
      expect(chunk.blocks.map((b) => b.uuid), ['a1']);
      expect(chunk.endOffset, utf8.encode('$complete\n').length);
    });

    test('skips lines that are not JSON', () {
      final path = write(['not json', text('a1', 'ok'), '[1, 2]']);
      expect(readTranscript(path)!.blocks.map((b) => b.uuid), ['a1']);
    });

    test('counts offsets in bytes, also with non-ASCII text', () {
      final han = String.fromCharCodes([0x4e2d, 0x6587]);
      final first = text('a1', han);
      final path = write([first, text('a2', 'next')]);
      final offset = utf8.encode('$first\n').length;
      expect(readTranscript(path, from: offset)!.blocks.single.uuid, 'a2');
    });

    test('a missing file gives null', () {
      expect(readTranscript('${dir.path}/missing.jsonl'), isNull);
    });
  });

  group('current turn', () {
    test('starts after the last real user prompt', () {
      final lines = [
        userPrompt('u1', 'first question'),
        text('a1', 'old reply'),
        userPrompt('u2', 'second question'),
        text('a2', 'before the tool'),
        toolUse('a3'),
        toolResult('u3'),
        metaUser('u4'),
        thinking('a4', 'thought'),
        text('a5', 'final reply'),
      ];
      final path = write(lines);
      expect(currentTurnTexts(path)!.map((b) => b.uuid), ['a2', 'a5']);
      final start = utf8.encode(lines.take(3).map((l) => '$l\n').join());
      expect(currentTurnStart(path), start.length);
    });

    test('a transcript without a user prompt is one turn', () {
      final path = write([text('a1', 'only text')]);
      expect(currentTurnTexts(path)!.map((b) => b.uuid), ['a1']);
      expect(currentTurnStart(path), 0);
    });

    test('a missing file gives null', () {
      expect(currentTurnTexts('${dir.path}/missing.jsonl'), isNull);
      expect(currentTurnStart('${dir.path}/missing.jsonl'), isNull);
    });
  });
}
