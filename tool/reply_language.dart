// Decides whether a final reply of the assistant is written in English prose
// without any Chinese, for the Claude Code Stop hook
// (dev_config/claude/hooks/stop_reply_language.sh).
//
// Usage:
//   dart tool/reply_language.dart              Stop hook mode: reads the hook
//                                              JSON on stdin, prints a block
//                                              decision or nothing; exit 0.
//   dart tool/reply_language.dart --file <p>   judges the file content as a
//                                              reply; exit 0 pass, 1 send
//                                              back, 2 usage or I/O error.
//
// Design: specs/004-dev-guardrails/research.md (Decisions 1-6),
// data-model.md ("Reply check") and contracts/guardrails.md ("Stop hook").
import 'dart:convert';
import 'dart:io';

/// Minimum number of ASCII letters in the prose before a reply without Han
/// ideographs is judged (research Decision 4).
const int minLatinLetters = 30;

/// Code point ranges that count as Chinese: Han ideographs only, without
/// punctuation or full-width forms (research Decision 3).
const List<(int, int)> hanRanges = [
  (0x3400, 0x4dbf),
  (0x4e00, 0x9fff),
  (0xf900, 0xfaff),
];

/// The instruction Claude receives when a turn is sent back.
const String sendBackReason =
    'The final reply has no Traditional Chinese prose. CLAUDE.md requires '
    'every reply to the user in Traditional Chinese. Rewrite the same reply '
    'in Traditional Chinese now, keeping code, commands, paths and '
    'identifiers as they are; do not repeat tool calls.';

/// Why a reply passes or is sent back.
enum ReplyReason { chinese, tooShort, english, alreadySentBack, unreadable }

/// The decision for one reply.
final class ReplyVerdict {
  const ReplyVerdict(this.reason, {this.hanCount = 0, this.latinCount = 0});

  final ReplyReason reason;

  /// Han ideographs in the prose.
  final int hanCount;

  /// ASCII letters in the prose.
  final int latinCount;

  bool get sendBack => reason == ReplyReason.english;

  @override
  String toString() =>
      'ReplyVerdict(${reason.name}, han: $hanCount, latin: $latinCount)';
}

/// The reply without code blocks, inline code, link targets, URLs and
/// path-like or identifier-like tokens.
String replyProse(String reply) {
  final text = _withoutFencedBlocks(reply)
      .replaceAll(_inlineCode, ' ')
      .replaceAll(_linkTarget, ']')
      .replaceAll(_url, ' ');
  return text
      .split(_whitespace)
      .where((token) => token.isNotEmpty && !_looksLikeCode(token))
      .join(' ');
}

/// Judges [reply] as prose.
ReplyVerdict replyVerdict(String reply) {
  var han = 0;
  var latin = 0;
  for (final cp in replyProse(reply).runes) {
    if (_isHan(cp)) {
      han++;
    } else if ((cp >= 0x41 && cp <= 0x5a) || (cp >= 0x61 && cp <= 0x7a)) {
      latin++;
    }
  }
  final ReplyReason reason;
  if (han > 0) {
    reason = ReplyReason.chinese;
  } else if (latin < minLatinLetters) {
    reason = ReplyReason.tooShort;
  } else {
    reason = ReplyReason.english;
  }
  return ReplyVerdict(reason, hanCount: han, latinCount: latin);
}

/// Judges the Stop hook input [stdin] (JSON).
ReplyVerdict hookVerdict(String stdin) {
  final Object? input;
  try {
    input = jsonDecode(stdin);
  } on FormatException {
    return const ReplyVerdict(ReplyReason.unreadable);
  }
  if (input is! Map<String, Object?>) {
    return const ReplyVerdict(ReplyReason.unreadable);
  }
  final message = input['last_assistant_message'];
  if (message is! String || message.isEmpty) {
    return const ReplyVerdict(ReplyReason.unreadable);
  }
  if (input['stop_hook_active'] == true) {
    return const ReplyVerdict(ReplyReason.alreadySentBack);
  }
  return replyVerdict(message);
}

/// The block decision JSON to print for [stdin], or `null` to let the turn
/// end. Never throws.
String? stopHookOutput(String stdin) {
  try {
    if (!hookVerdict(stdin).sendBack) return null;
    return jsonEncode({'decision': 'block', 'reason': sendBackReason});
  } on Object {
    return null;
  }
}

const String _usage = 'Usage: dart tool/reply_language.dart [--file <path>]\n'
    'Without arguments: Stop hook mode (hook JSON on stdin).';

/// Runs the command line interface; returns the exit code.
int runReplyLanguage(
  List<String> args,
  String stdin,
  StringSink out,
  StringSink err,
) {
  if (args.isEmpty) {
    final output = stopHookOutput(stdin);
    if (output != null) out.writeln(output);
    return 0;
  }
  if (args.length != 2 || args.first != '--file') {
    err.writeln(_usage);
    return 2;
  }
  final String reply;
  try {
    reply = File(args[1]).readAsStringSync();
  } on Object catch (e) {
    err.writeln('Cannot read ${args[1]}: $e');
    return 2;
  }
  final verdict = replyVerdict(reply);
  final label = verdict.sendBack ? 'send back' : 'pass';
  out.writeln(
    '$label (${verdict.reason.name}): '
    'han=${verdict.hanCount} latin=${verdict.latinCount}',
  );
  return verdict.sendBack ? 1 : 0;
}

final RegExp _fence = RegExp(r'^\s*(`{3,}|~{3,})');
final RegExp _inlineCode = RegExp(r'(`+)(.+?)\1');
final RegExp _linkTarget = RegExp(r'\]\([^)]*\)');
final RegExp _url = RegExp(r'[A-Za-z][A-Za-z0-9+.-]*://\S+');
final RegExp _whitespace = RegExp(r'\s+');
final RegExp _dottedWord = RegExp(r'\w\.\w');

/// Removes fenced code blocks; an unclosed fence runs to the end.
String _withoutFencedBlocks(String text) {
  final kept = <String>[];
  String? openFence;
  for (final line in text.split('\n')) {
    final match = _fence.firstMatch(line);
    if (openFence == null) {
      if (match != null) {
        openFence = match.group(1);
      } else {
        kept.add(line);
      }
    } else if (match != null &&
        match.group(1)![0] == openFence[0] &&
        match.group(1)!.length >= openFence.length) {
      openFence = null;
    }
  }
  return kept.join('\n');
}

/// Paths, file names and identifiers (research Decision 4).
bool _looksLikeCode(String token) =>
    token.contains('/') ||
    token.contains(r'\') ||
    token.contains('_') ||
    token.contains('=') ||
    token.contains('@') ||
    token.contains('::') ||
    _dottedWord.hasMatch(token);

bool _isHan(int codePoint) {
  for (final (low, high) in hanRanges) {
    if (codePoint >= low && codePoint <= high) return true;
  }
  return false;
}

void main(List<String> args) {
  var input = '';
  if (args.isEmpty) {
    try {
      input = _readStdin();
    } on Object {
      input = '';
    }
  }
  exitCode = runReplyLanguage(args, input, stdout, stderr);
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
