// Edit order guard (feature 010): development check, not part of the app.
//
// --hook pre-edit: PreToolUse hook for Edit / Write. Refuses a change of a
//   .dart file when an earlier tool call of the same assistant message (same
//   `message.id` in the transcript) changes the same file. Prints the deny JSON
//   or nothing; always exits 0. Stateless: unreadable input passes.
// --analyzer-verdict <file>: classifies the saved output of `dart analyze` for
//   the PostToolUse analyzer hook: exit 0 clean, 10 only "not used yet"
//   warnings (prints the additional-context JSON), 2 blocking.
//
// Contract: specs/010-dart-edit-order-guard/contracts/edit-guard.md.

import 'dart:convert';
import 'dart:io';

/// One `tool_use` block of the transcript (data-model.md "ToolCall").
class ToolCall {
  const ToolCall({
    required this.messageId,
    required this.toolUseId,
    required this.name,
    required this.input,
    required this.lineIndex,
  });

  /// The assistant message the call belongs to; calls sent together share it.
  final String messageId;

  /// The call's id (`toolu_...`).
  final String toolUseId;

  /// `Edit`, `Write`, `Bash`, ...
  final String name;

  /// The call's input; `file_path` for Edit / Write.
  final Map<String, Object?> input;

  /// Position in the transcript (line number); orders the calls of a message.
  final int lineIndex;

  @override
  String toString() =>
      'ToolCall($messageId, $toolUseId, $name, line $lineIndex)';
}

/// One issue of `dart analyze` output (data-model.md "AnalyzerIssue").
class AnalyzerIssue {
  const AnalyzerIssue({
    required this.severity,
    required this.location,
    required this.message,
    required this.code,
  });

  /// `error`, `warning` or `info`.
  final String severity;

  /// `file:line:column`.
  final String location;
  final String message;

  /// The diagnostic code, e.g. `unused_import`.
  final String code;

  @override
  String toString() => '$severity - $location - $message - $code';
}

/// The result of [analyzerVerdict].
enum Verdict {
  /// No issue.
  clean,

  /// Only "not used yet" warnings: shown to the assistant, not blocking.
  informationOnly,

  /// Anything else: blocking, as before.
  blocking,
}

/// The warnings that are expected for one step when a definition is added
/// before the edit that uses it (research.md D4).
const Set<String> notUsedYetCodes = {
  'unused_import',
  'unused_element',
  'unused_field',
  'unused_local_variable',
  'unused_element_parameter',
};

/// The non-sidechain `tool_use` calls at the end of the transcript at [path],
/// enough to hold the whole last assistant message (research.md D2); empty
/// when the file cannot be read.
///
/// Reads the last 64 KB, doubling until the read part starts before the last
/// message (its first complete line belongs to another message) or the whole
/// file is read. [ToolCall.lineIndex] counts lines within the read part.
List<ToolCall> readToolCalls(String path) {
  final RandomAccessFile file;
  try {
    file = File(path).openSync();
  } on Object {
    return const [];
  }
  try {
    final length = file.lengthSync();
    for (var size = 64 * 1024;; size *= 2) {
      final start = length > size ? length - size : 0;
      file.setPositionSync(start);
      final lines = utf8
          .decode(file.readSync(length - start), allowMalformed: true)
          .split('\n');
      // The last element is empty or an incomplete line; the first one is
      // cut when the read starts inside the file.
      final complete = lines.sublist(start > 0 ? 1 : 0, lines.length - 1);
      final calls = <ToolCall>[];
      String? firstMessage;
      for (var i = 0; i < complete.length; i++) {
        final json = _decodeLine(complete[i]);
        if (json == null) continue;
        if (i == 0) firstMessage = _messageId(json);
        calls.addAll(_toolCalls(json, i));
      }
      if (start == 0) return calls;
      final last = calls.isEmpty ? null : calls.last.messageId;
      if (last != null && complete.isNotEmpty && firstMessage != last) {
        return calls;
      }
    }
  } on Object {
    return const [];
  } finally {
    file.closeSync();
  }
}

Map<String, Object?>? _decodeLine(String line) {
  if (line.trim().isEmpty) return null;
  try {
    final json = jsonDecode(line);
    return json is Map<String, Object?> ? json : null;
  } on FormatException {
    return null;
  }
}

String? _messageId(Map<String, Object?> line) {
  final message = line['message'];
  if (message is! Map<String, Object?>) return null;
  final id = message['id'];
  return id is String ? id : null;
}

/// The `tool_use` blocks of a non-sidechain assistant line.
List<ToolCall> _toolCalls(Map<String, Object?> line, int index) {
  final messageId = _messageId(line);
  final message = line['message'];
  if (line['type'] != 'assistant' ||
      line['isSidechain'] == true ||
      messageId == null ||
      message is! Map<String, Object?>) {
    return const [];
  }
  final content = message['content'];
  if (content is! List<Object?>) return const [];
  return [
    for (final block in content)
      if (block is Map<String, Object?> &&
          block['type'] == 'tool_use' &&
          block['id'] is String &&
          block['name'] is String &&
          block['input'] is Map<String, Object?>)
        ToolCall(
          messageId: messageId,
          toolUseId: block['id']! as String,
          name: block['name']! as String,
          input: block['input']! as Map<String, Object?>,
          lineIndex: index,
        ),
  ];
}

/// [path] made absolute against [base] when relative, without `.` and `..`
/// segments or repeated separators (research.md D3).
String normalisePath(String path, String base) {
  final full = path.startsWith('/') ? path : '$base/$path';
  final parts = <String>[];
  for (final segment in full.split('/')) {
    if (segment.isEmpty || segment == '.') continue;
    if (segment == '..') {
      if (parts.isNotEmpty) parts.removeLast();
      continue;
    }
    parts.add(segment);
  }
  return '/${parts.join('/')}';
}

/// The reason to refuse the PreToolUse call [hookInput], or null to let it
/// run (contract "Pre-edit check").
///
/// The current call is the transcript call with the input's `tool_use_id`;
/// without one, the last call whose name and input equal the hook's (research
/// D1). It is refused when an earlier call of the same message is an Edit or
/// Write of the same normalised `.dart` path.
String? preEditDecision(Map<String, Object?> hookInput) {
  final name = hookInput['tool_name'];
  final input = hookInput['tool_input'];
  final transcript = hookInput['transcript_path'];
  if (!_isEdit(name) ||
      input is! Map<String, Object?> ||
      transcript is! String) {
    return null;
  }
  final file = input['file_path'];
  if (file is! String || !file.endsWith('.dart')) return null;
  final cwd = hookInput['cwd'];
  final base = cwd is String ? cwd : Directory.current.path;
  final target = normalisePath(file, base);

  final calls = readToolCalls(transcript);
  final id = hookInput['tool_use_id'];
  final current = id is String
      ? calls.lastIndexWhere((c) => c.toolUseId == id)
      : calls.lastIndexWhere(
          (c) => c.name == name && _deepEquals(c.input, input),
        );
  if (current < 0) return null;
  final messageId = calls[current].messageId;
  for (final earlier in calls.take(current)) {
    final path = earlier.input['file_path'];
    if (earlier.messageId == messageId &&
        _isEdit(earlier.name) &&
        path is String &&
        normalisePath(path, base) == target) {
      return 'Refused: $target was already changed by an earlier Edit or '
          'Write in this message. Send one Edit or Write per Dart file per '
          'message: an import or definition first, then the edit that uses '
          'it in a later message, after the analyzer result. Send this change '
          'again in a later message.';
    }
  }
  return null;
}

bool _isEdit(Object? name) => name == 'Edit' || name == 'Write';

/// Whether two decoded JSON values are equal (maps ignoring key order).
bool _deepEquals(Object? a, Object? b) {
  if (a is Map<String, Object?> && b is Map<String, Object?>) {
    if (a.length != b.length) return false;
    for (final MapEntry(:key, :value) in a.entries) {
      if (!b.containsKey(key) || !_deepEquals(value, b[key])) return false;
    }
    return true;
  }
  if (a is List<Object?> && b is List<Object?>) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_deepEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

/// The PreToolUse deny JSON for the hook input [stdin], or null to let the
/// call run; unreadable input lets it run.
String? preEditOutput(String stdin) {
  try {
    final input = jsonDecode(stdin);
    if (input is! Map<String, Object?>) return null;
    final reason = preEditDecision(input);
    if (reason == null) return null;
    return jsonEncode({
      'hookSpecificOutput': {
        'hookEventName': 'PreToolUse',
        'permissionDecision': 'deny',
        'permissionDecisionReason': reason,
      },
    });
  } on Object {
    return null;
  }
}

/// The verdict for the `dart analyze` output [output] and, for
/// [Verdict.informationOnly], the additional-context JSON to print.
///
/// Each issue line (`<severity> - <file:line:col> - <message> - <code>`) is
/// parsed into an [AnalyzerIssue]; information only when every issue is a
/// `warning` with a code in [notUsedYetCodes], blocking otherwise, also for a
/// line that starts like an issue but cannot be parsed (data-model.md
/// "AnalyzerIssue").
({Verdict verdict, String? output}) analyzerVerdict(String output) {
  final issues = <AnalyzerIssue>[];
  for (final line in output.split('\n')) {
    if (!_issueStart.hasMatch(line)) continue;
    final match = _issueLine.firstMatch(line.trimRight());
    if (match == null) return (verdict: Verdict.blocking, output: null);
    issues.add(
      AnalyzerIssue(
        severity: match.group(1)!,
        location: match.group(2)!,
        message: match.group(3)!,
        code: match.group(4)!,
      ),
    );
  }
  if (issues.isEmpty) return (verdict: Verdict.clean, output: null);
  final notUsedYet = issues.every(
    (i) => i.severity == 'warning' && notUsedYetCodes.contains(i.code),
  );
  if (!notUsedYet) return (verdict: Verdict.blocking, output: null);
  final context = 'Expected until the next edit uses them (not blocking): '
      '${issues.join('; ')}. They must be used or removed before the edit is '
      'done: scripts/check.sh still fails while any of them remains.';
  return (
    verdict: Verdict.informationOnly,
    output: jsonEncode({
      'hookSpecificOutput': {
        'hookEventName': 'PostToolUse',
        'additionalContext': context,
      },
    }),
  );
}

/// A line that starts like an analyzer issue.
final RegExp _issueStart = RegExp(r'^\s*(error|warning|info) - ');

/// An analyzer issue: severity, location, message, code.
final RegExp _issueLine = RegExp(
  r'^\s*(error|warning|info) - (.+?:\d+:\d+) - (.*) - ([a-z0-9_]+)$',
);

const String _usage = 'Usage: dart tool/edit_guard.dart '
    '[--hook pre-edit | --analyzer-verdict <file>]';

/// Runs the command line interface; returns the exit code.
int runEditGuard(
  List<String> args,
  String stdin,
  StringSink out,
  StringSink err,
) {
  if (args case ['--hook', 'pre-edit']) {
    final output = preEditOutput(stdin);
    if (output != null) out.writeln(output);
    return 0;
  }
  if (args case ['--analyzer-verdict', final path]) {
    final String text;
    try {
      text = File(path).readAsStringSync();
    } on Object catch (e) {
      err.writeln('Cannot read $path: $e');
      return 2;
    }
    final result = analyzerVerdict(text);
    if (result.output case final output?) out.writeln(output);
    return switch (result.verdict) {
      Verdict.clean => 0,
      Verdict.informationOnly => 10,
      Verdict.blocking => 2,
    };
  }
  err.writeln(_usage);
  return 64;
}

void main(List<String> args) {
  var input = '';
  if (args case ['--hook', _]) {
    try {
      input = _readStdin();
    } on Object {
      input = '';
    }
  }
  exitCode = runEditGuard(args, input, stdout, stderr);
}

String _readStdin() {
  final bytes = <int>[];
  while (true) {
    final byte = stdin.readByteSync();
    if (byte < 0) break;
    bytes.add(byte);
  }
  return utf8.decode(bytes, allowMalformed: true);
}
