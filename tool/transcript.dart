// Reads the assistant's own text and thinking blocks from a Claude Code
// transcript (JSONL), for the reply-language hooks in tool/reply_language.dart.
//
// The transcript stores each content block of an assistant message as its own
// line (`type: "assistant"`), in the order it was written; a text block is
// written before the tool call that follows it. Sub-agent lines are marked
// `isSidechain: true`. Other line types are ignored.
//
// Design: specs/006-reply-language-guards/research.md (Decision 2) and
// data-model.md ("Transcript").
import 'dart:convert';
import 'dart:io';

/// The kind of an assistant content block.
enum BlockKind { text, thinking }

/// One non-sidechain assistant content block with text.
final class AssistantBlock {
  const AssistantBlock({
    required this.uuid,
    required this.kind,
    required this.text,
  });

  /// The `uuid` of the transcript line.
  final String uuid;
  final BlockKind kind;
  final String text;

  @override
  String toString() => 'AssistantBlock(${kind.name}, $uuid)';
}

/// Blocks read from a byte offset up to the last complete line.
final class TranscriptChunk {
  const TranscriptChunk({required this.blocks, required this.endOffset});

  final List<AssistantBlock> blocks;

  /// Byte offset just after the last complete line that was read.
  final int endOffset;
}

/// Reads the blocks of the transcript at [path] from byte offset [from];
/// `null` when the file cannot be read. A trailing line without a newline is
/// still being written and is not consumed.
TranscriptChunk? readTranscript(String path, {int from = 0}) {
  final List<_Line>? lines = _completeLines(path, from);
  if (lines == null) return null;
  final blocks = <AssistantBlock>[];
  var end = from;
  for (final line in lines) {
    blocks.addAll(_assistantBlocks(line.json));
    end = line.end;
  }
  return TranscriptChunk(blocks: blocks, endOffset: end);
}

/// The byte offset where the current turn starts: just after the last real
/// user prompt (0 when there is none); `null` when the file cannot be read.
int? currentTurnStart(String path) {
  final List<_Line>? lines = _completeLines(path, 0);
  if (lines == null) return null;
  var start = 0;
  for (final line in lines) {
    if (_isUserPrompt(line.json)) start = line.end;
  }
  return start;
}

/// The text blocks of the current turn; `null` when the file cannot be read.
List<AssistantBlock>? currentTurnTexts(String path) {
  final start = currentTurnStart(path);
  if (start == null) return null;
  return readTranscript(path, from: start)
      ?.blocks
      .where((block) => block.kind == BlockKind.text)
      .toList();
}

/// One complete transcript line: its decoded JSON (or `null`) and the byte
/// offset just after its newline.
final class _Line {
  const _Line(this.json, this.end);

  final Object? json;
  final int end;
}

/// The complete lines of [path] from byte offset [from]; `null` when the file
/// cannot be read.
List<_Line>? _completeLines(String path, int from) {
  final List<int> bytes;
  try {
    final file = File(path).openSync();
    try {
      final length = file.lengthSync();
      if (from >= length) return const [];
      file.setPositionSync(from);
      bytes = file.readSync(length - from);
    } finally {
      file.closeSync();
    }
  } on FileSystemException {
    return null;
  }
  final lines = <_Line>[];
  var lineStart = 0;
  for (var i = 0; i < bytes.length; i++) {
    if (bytes[i] != 0x0a) continue;
    final text = utf8.decode(bytes.sublist(lineStart, i), allowMalformed: true);
    lines.add(_Line(_decode(text), from + i + 1));
    lineStart = i + 1;
  }
  return lines;
}

Object? _decode(String line) {
  try {
    return jsonDecode(line);
  } on FormatException {
    return null;
  }
}

/// The text and non-empty thinking blocks of a non-sidechain assistant line.
List<AssistantBlock> _assistantBlocks(Object? json) {
  if (json is! Map<String, Object?> ||
      json['type'] != 'assistant' ||
      json['isSidechain'] == true) {
    return const [];
  }
  final message = json['message'];
  final uuid = json['uuid'];
  if (message is! Map<String, Object?> || uuid is! String) return const [];
  final content = message['content'];
  if (content is! List<Object?>) return const [];
  final blocks = <AssistantBlock>[];
  for (final block in content) {
    if (block is! Map<String, Object?>) continue;
    final (BlockKind kind, Object? value) = switch (block['type']) {
      'text' => (BlockKind.text, block['text']),
      'thinking' => (BlockKind.thinking, block['thinking']),
      _ => (BlockKind.text, null),
    };
    if (value is String && value.trim().isNotEmpty) {
      blocks.add(AssistantBlock(uuid: uuid, kind: kind, text: value));
    }
  }
  return blocks;
}

/// Whether [json] is a prompt typed by the user: a non-meta, non-sidechain
/// user line whose content is text, not only tool results.
bool _isUserPrompt(Object? json) {
  if (json is! Map<String, Object?> ||
      json['type'] != 'user' ||
      json['isMeta'] == true ||
      json['isSidechain'] == true) {
    return false;
  }
  final message = json['message'];
  if (message is! Map<String, Object?>) return false;
  final content = message['content'];
  if (content is String) return content.trim().isNotEmpty;
  if (content is! List<Object?>) return false;
  return content.any(
    (block) => block is Map<String, Object?> && block['type'] != 'tool_result',
  );
}
