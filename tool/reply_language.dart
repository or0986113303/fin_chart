// Decides whether texts of the assistant to the user are written in English
// prose without any Chinese, for the Claude Code language hooks in
// dev_config/claude/hooks/ (stop_reply_language.sh, pre_tool_language.sh,
// post_tool_language.sh).
//
// Usage:
//   dart tool/reply_language.dart              Stop hook mode: judges the
//                                              texts of the turn (transcript)
//                                              or the final reply; prints a
//                                              block decision or nothing.
//   dart tool/reply_language.dart --hook pre-tool
//                                              PreToolUse: denies an English
//                                              question or command
//                                              description once.
//   dart tool/reply_language.dart --hook post-tool
//                                              PostToolUse: reports English
//                                              text written since the last
//                                              step. Hook modes exit 0.
//   dart tool/reply_language.dart --file <p> [--min <n>]
//                                              judges the file content as a
//                                              reply; exit 0 pass, 1 send
//                                              back, 2 usage or I/O error.
//   dart tool/reply_language.dart --calibrate <transcript.jsonl>...
//                                              counts per kind and reason,
//                                              and the ids of send-backs of
//                                              texts with Han; never text.
//
// Design: specs/004-dev-guardrails/ (research.md Decisions 1-6, data-model.md
// "Reply check", contracts/guardrails.md "Stop hook"),
// specs/006-reply-language-guards/ (data-model.md, contracts/guardrails.md) and
// specs/016-fix-reply-kana/ (Japanese, mostly English, calibration;
// contracts/verdict.md).
import 'dart:convert';
import 'dart:io';

import 'transcript.dart';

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
    'The final reply has no Traditional Chinese prose. $_rewriteReply';

const String _rewriteReply = 'CLAUDE.md requires '
    'every reply to the user in Traditional Chinese. Rewrite the same reply '
    'in Traditional Chinese now, keeping code, commands, paths and '
    'identifiers as they are; do not repeat tool calls.';

/// The instruction for a final reply sent back for [reason] (016
/// contracts/verdict.md "Texts"): [sendBackReason] for English.
String finalReplyReason(ReplyReason reason) => switch (reason) {
      ReplyReason.japanese =>
        'The final reply is in Japanese (it contains kana). $_rewriteReply',
      ReplyReason.mostlyEnglish => 'The final reply is mostly English with '
          'only a few Chinese words. $_rewriteReply',
      _ => sendBackReason,
    };

/// The sentence that names a cause other than English in a deny reason, with
/// a trailing space; empty for English.
String _causeSentence(ReplyReason reason) => switch (reason) {
      ReplyReason.japanese => 'It is in Japanese (it contains kana). ',
      ReplyReason.mostlyEnglish =>
        'It is mostly English with only a few Chinese words. ',
      _ => '',
    };

/// The prefix of a quoted passage that names a cause other than English.
String _passagePrefix(ReplyReason reason) => switch (reason) {
      ReplyReason.japanese => '[Japanese] ',
      ReplyReason.mostlyEnglish => '[mostly English] ',
      _ => '',
    };

/// Code point ranges of kana letters: hiragana, katakana and the katakana
/// phonetic extensions, without the marks and the punctuation that Chinese
/// text shares (specs/016-fix-reply-kana/research.md D1).
const List<(int, int)> kanaRanges = [
  (0x3041, 0x3096),
  (0x30a1, 0x30fa),
  (0x31f0, 0x31ff),
];

/// English function words: prose with Han ideographs that uses several of
/// them reads as English sentences, not as Chinese naming English tools
/// (016 research.md D2, calibrated on the session transcripts).
const Set<String> englishFunctionWords = {
  'a',
  'all',
  'also',
  'an',
  'and',
  'are',
  'as',
  'at',
  'be',
  'been',
  'but',
  'by',
  'can',
  'could',
  'did',
  'do',
  'does',
  'for',
  'from',
  'had',
  'has',
  'have',
  'he',
  'here',
  'how',
  'i',
  'if',
  'in',
  'into',
  'is',
  'it',
  'its',
  'next',
  'no',
  'not',
  'now',
  'of',
  'on',
  'or',
  'she',
  'should',
  'so',
  'than',
  'that',
  'the',
  'then',
  'there',
  'these',
  'they',
  'this',
  'those',
  'to',
  'was',
  'we',
  'were',
  'what',
  'when',
  'which',
  'who',
  'why',
  'will',
  'with',
  'would',
  'you',
};

/// Prose with Han ideographs is mostly English when its Latin letters are at
/// least this many times its Han ideographs (016 research.md D2) ...
const int mostlyEnglishRatio = 5;

/// ... and it has at least this many [englishFunctionWords] (D2).
const int mostlyEnglishMinWords = 3;

/// Why a reply passes or is sent back (016 adds [japanese] and
/// [mostlyEnglish]).
enum ReplyReason {
  chinese,
  tooShort,
  english,
  japanese,
  mostlyEnglish,
  alreadySentBack,
  unreadable,
}

/// The decision for one reply.
final class ReplyVerdict {
  const ReplyVerdict(
    this.reason, {
    this.hanCount = 0,
    this.latinCount = 0,
    this.kanaCount = 0,
    this.functionWordCount = 0,
  });

  final ReplyReason reason;

  /// Han ideographs in the prose.
  final int hanCount;

  /// ASCII letters in the prose.
  final int latinCount;

  /// Kana letters ([kanaRanges]) in the prose.
  final int kanaCount;

  /// Words of the prose in [englishFunctionWords], ignoring case.
  final int functionWordCount;

  bool get sendBack =>
      reason == ReplyReason.english ||
      reason == ReplyReason.japanese ||
      reason == ReplyReason.mostlyEnglish;

  @override
  String toString() =>
      'ReplyVerdict(${reason.name}, han: $hanCount, latin: $latinCount)';
}

/// Minimum number of ASCII letters for a one-line command description
/// (specs/006-reply-language-guards/research.md, Decision 4).
const int minDescriptionLetters = 10;

/// How many denied tool inputs the hook state remembers.
const int maxDenied = 50;

/// What the language hooks remember per session in
/// `.dev/hooks/<session_id>.json` (006 data-model.md "Hook state").
final class HookState {
  const HookState({this.offset, this.denied = const []});

  /// Transcript bytes already judged by the per-step check; `null` when the
  /// state is missing or invalid (the reset rule applies).
  final int? offset;

  /// Hashes of tool inputs that were denied once, oldest first.
  final List<String> denied;

  /// This state with [hash] added to [denied], keeping the last [maxDenied].
  HookState withDenied(String hash) {
    final all = [...denied, hash];
    final kept =
        all.length > maxDenied ? all.sublist(all.length - maxDenied) : all;
    return HookState(offset: offset, denied: kept);
  }

  /// This state with [offset] replaced.
  HookState withOffset(int offset) => HookState(offset: offset, denied: denied);
}

final RegExp _sessionIdPattern = RegExp(r'^[A-Za-z0-9_-]+$');

/// The state file of [sessionId], or `null` when the id is not a plain name
/// (never used as a path then).
File? _stateFile(String stateDir, String sessionId) =>
    _sessionIdPattern.hasMatch(sessionId)
        ? File('$stateDir/$sessionId.json')
        : null;

/// Loads the state of [sessionId] from [stateDir]; an empty state when the
/// file is missing, unreadable or invalid.
HookState loadHookState(String stateDir, String sessionId) {
  try {
    final file = _stateFile(stateDir, sessionId);
    if (file == null || !file.existsSync()) return const HookState();
    final json = jsonDecode(file.readAsStringSync());
    if (json is! Map<String, Object?>) return const HookState();
    final offset = json['offset'];
    final denied = json['denied'];
    return HookState(
      offset: offset is int && offset >= 0 ? offset : null,
      denied: denied is List<Object?>
          ? [
              for (final hash in denied)
                if (hash is String) hash
            ]
          : const [],
    );
  } on Object {
    return const HookState();
  }
}

/// Saves [state]; failures are ignored.
void saveHookState(String stateDir, String sessionId, HookState state) {
  try {
    final file = _stateFile(stateDir, sessionId);
    if (file == null) return;
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(
      jsonEncode({'offset': state.offset, 'denied': state.denied}),
    );
  } on Object {
    // A state that cannot be written only means a text may be judged again.
  }
}

/// 64-bit FNV-1a (hex) of [toolName] and the canonical JSON of [toolInput]
/// (object keys sorted), so equal inputs give equal hashes.
String inputHash(String toolName, Object? toolInput) {
  final bytes = utf8.encode('$toolName\n${jsonEncode(_canonical(toolInput))}');
  var hash = 0xcbf29ce484222325;
  for (final byte in bytes) {
    hash ^= byte;
    hash *= 0x100000001b3;
  }
  // Ints are signed 64-bit on the VM: print the two 32-bit halves.
  String half(int value) =>
      (value & 0xffffffff).toRadixString(16).padLeft(8, '0');
  return half(hash >>> 32) + half(hash);
}

/// [value] with every map's keys in sorted order.
Object? _canonical(Object? value) => switch (value) {
      final Map<Object?, Object?> map => {
          for (final key in (map.keys.map((k) => '$k').toList()..sort()))
            key: _canonical(map[key]),
        },
      final List<Object?> list => [for (final item in list) _canonical(item)],
      _ => value,
    };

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

/// Judges [reply] as prose; English needs at least [minLatin] letters.
ReplyVerdict replyVerdict(String reply, {int minLatin = minLatinLetters}) {
  var han = 0;
  var latin = 0;
  var kana = 0;
  final prose = replyProse(reply);
  for (final cp in prose.runes) {
    if (_isHan(cp)) {
      han++;
    } else if (_isKana(cp)) {
      kana++;
    } else if ((cp >= 0x41 && cp <= 0x5a) || (cp >= 0x61 && cp <= 0x7a)) {
      latin++;
    }
  }
  final words = _asciiWord
      .allMatches(prose)
      .where((m) => englishFunctionWords.contains(m[0]!.toLowerCase()))
      .length;
  // Rules in order (016 contracts/verdict.md): kana first, then as in 004,
  // with mostly English prose told apart from Chinese.
  final ReplyReason reason;
  if (kana > 0) {
    reason = ReplyReason.japanese;
  } else if (han > 0) {
    reason = latin >= minLatin &&
            latin >= mostlyEnglishRatio * han &&
            words >= mostlyEnglishMinWords
        ? ReplyReason.mostlyEnglish
        : ReplyReason.chinese;
  } else if (latin < minLatin) {
    reason = ReplyReason.tooShort;
  } else {
    reason = ReplyReason.english;
  }
  return ReplyVerdict(
    reason,
    hanCount: han,
    latinCount: latin,
    kanaCount: kana,
    functionWordCount: words,
  );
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

/// The instruction Claude receives when a question is stopped (006 contract).
const String askUserQuestionReason =
    'The question is not in Traditional Chinese. CLAUDE.md requires every '
    'question to the user in Traditional Chinese, including the header, the '
    'option labels and descriptions. Ask the same question again in '
    'Traditional Chinese now, keeping code, commands, paths and identifiers '
    'as they are.';

/// The directory of the per-session hook state: `FIN_CHART_HOOK_STATE_DIR`
/// (tests), else `<PROJECT_DIR or the working directory>/.dev/hooks`.
String defaultStateDir() {
  final env = Platform.environment;
  final override = env['FIN_CHART_HOOK_STATE_DIR'];
  if (override != null && override.isNotEmpty) return override;
  final project = env['PROJECT_DIR'];
  final root =
      project != null && project.isNotEmpty ? project : Directory.current.path;
  return '$root/.dev/hooks';
}

/// The PreToolUse deny JSON for [stdin], or `null` to let the tool run.
/// Never throws (006 contract "Pre-tool check").
String? preToolOutput(String stdin, {required String stateDir}) {
  try {
    final input = jsonDecode(stdin);
    if (input is! Map<String, Object?>) return null;
    final sessionId = input['session_id'];
    final toolName = input['tool_name'];
    final toolInput = input['tool_input'];
    if (sessionId is! String ||
        toolName is! String ||
        toolInput is! Map<String, Object?>) {
      return null;
    }
    final String? reason = switch (toolName) {
      'AskUserQuestion' => _questionDenyReason(toolInput),
      'Bash' => _descriptionDenyReason(toolInput),
      _ => null,
    };
    if (reason == null) return null;
    final hash = inputHash(toolName, toolInput);
    final state = loadHookState(stateDir, sessionId);
    if (state.denied.contains(hash)) return null;
    saveHookState(stateDir, sessionId, state.withDenied(hash));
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

/// The instruction Claude receives when a Bash command is stopped for its
/// [description] (006 contract).
/// For a [reason] other than English, its cause sentence follows the first
/// sentence (016 contracts/verdict.md "Texts").
String bashDescriptionReason(
  String description, {
  ReplyReason reason = ReplyReason.english,
}) =>
    'The command description "$description" is not in Traditional Chinese. '
    '${_causeSentence(reason)}'
    'Run the same command again with the description in Traditional Chinese, '
    'keeping code, commands, paths and identifiers as they are.';

/// [askUserQuestionReason] with the cause sentence of [reason] after its
/// first sentence; unchanged for English.
String questionDenyReason(ReplyReason reason) =>
    askUserQuestionReason.replaceFirst(
      'Traditional Chinese. ',
      'Traditional Chinese. ${_causeSentence(reason)}',
    );

/// [bashDescriptionReason] when the `description` of a Bash [toolInput] is
/// sent back (at least [minDescriptionLetters] letters for English), else
/// `null`.
String? _descriptionDenyReason(Map<String, Object?> toolInput) {
  final description = toolInput['description'];
  if (description is! String || description.trim().isEmpty) return null;
  final verdict = replyVerdict(description, minLatin: minDescriptionLetters);
  return verdict.sendBack
      ? bashDescriptionReason(description, reason: verdict.reason)
      : null;
}

/// [questionDenyReason] when the joined texts of the questions in
/// [toolInput] are sent back, else `null`.
String? _questionDenyReason(Map<String, Object?> toolInput) {
  final text = _questionText(toolInput);
  if (text == null) return null;
  final verdict = replyVerdict(text);
  return verdict.sendBack ? questionDenyReason(verdict.reason) : null;
}

/// The texts of an `AskUserQuestion` [toolInput] (question, header, option
/// labels and descriptions) joined by newlines; `null` when there are none.
String? _questionText(Map<String, Object?> toolInput) {
  final questions = toolInput['questions'];
  if (questions is! List<Object?>) return null;
  final texts = <String>[];
  void add(Object? value) {
    if (value is String) texts.add(value);
  }

  for (final question in questions) {
    if (question is! Map<String, Object?>) continue;
    add(question['question']);
    add(question['header']);
    final options = question['options'];
    if (options is! List<Object?>) continue;
    for (final option in options) {
      if (option is! Map<String, Object?>) continue;
      add(option['label']);
      add(option['description']);
    }
  }
  return texts.isEmpty ? null : texts.join('\n');
}

/// Longest quoted passage in a reason, in characters.
const int maxPassageLength = 120;

/// How many passages the per-step and the end-of-turn reasons quote.
const int maxStepPassages = 3;
const int maxTurnPassages = 5;

/// [text] for a reason: trimmed, newlines as spaces, cut to
/// [maxPassageLength] characters with an ellipsis.
String quotePassage(String text) {
  final flat = text.trim().replaceAll(RegExp(r'\r?\n'), ' ');
  return flat.length > maxPassageLength
      ? '${flat.substring(0, maxPassageLength)}…'
      : flat;
}

String _quoted(Iterable<String> passages) =>
    passages.map((p) => '"$p"').join(' / ');

/// The per-step reason for the failing [blocks] (006 contract).
String stepReason(List<AssistantBlock> blocks) {
  final shown = blocks.take(maxStepPassages).map((block) {
    final passage = '${_passagePrefix(replyVerdict(block.text).reason)}'
        '${quotePassage(block.text)}';
    return block.kind == BlockKind.thinking ? 'thinking: $passage' : passage;
  });
  final thinking = blocks.any((block) => block.kind == BlockKind.thinking);
  return 'These messages to the user were not in Traditional Chinese: '
      '${_quoted(shown)}. CLAUDE.md requires every message to the user, '
      'including messages between tool calls, in Traditional Chinese. Write '
      'your next messages in Traditional Chinese, keeping code, commands, '
      'paths and identifiers as they are.'
      '${thinking ? ' CLAUDE.md asks for visible thinking in Traditional '
          'Chinese too.' : ''}';
}

/// The end-of-turn reason for the failing [texts] (006 contract).
String turnReason(List<String> texts) =>
    'Some of your messages in this turn were not in Traditional Chinese: '
    '${_quoted(texts.take(maxTurnPassages).map((text) => '${_passagePrefix(replyVerdict(text).reason)}${quotePassage(text)}'))}. CLAUDE.md '
    'requires every message to the user in Traditional Chinese. Reply once '
    'more in Traditional Chinese: restate briefly what those messages said, '
    'keeping code, commands, paths and identifiers as they are; do not repeat '
    'tool calls.';

/// The PostToolUse block JSON for [stdin], or `null` when every new message
/// passes (006 contract "Per-step check"). Never throws.
String? postToolOutput(String stdin, {required String stateDir}) {
  try {
    final input = jsonDecode(stdin);
    if (input is! Map<String, Object?>) return null;
    final sessionId = input['session_id'];
    final path = input['transcript_path'];
    if (sessionId is! String || path is! String) return null;
    var state = loadHookState(stateDir, sessionId);
    final offset = state.offset;
    final int length = File(path).lengthSync();
    final int start;
    if (offset == null || length < offset) {
      // Reset rule (data-model.md "Hook state"): judge the current turn only.
      final turnStart = currentTurnStart(path);
      if (turnStart == null) return null;
      start = turnStart;
      state = const HookState();
    } else {
      start = offset;
    }
    final chunk = readTranscript(path, from: start);
    if (chunk == null) return null;
    saveHookState(stateDir, sessionId, state.withOffset(chunk.endOffset));
    final failing = [
      for (final block in chunk.blocks)
        if (replyVerdict(block.text).sendBack) block,
    ];
    if (failing.isEmpty) return null;
    return jsonEncode({'decision': 'block', 'reason': stepReason(failing)});
  } on Object {
    return null;
  }
}

/// The reason to send the turn back for the Stop hook [input], judged on
/// the texts of the turn in its transcript; `null` when the transcript cannot
/// be read (the 004 rule applies then) and `''` when the turn passes.
String? _turnSendBack(Map<String, Object?> input) {
  final path = input['transcript_path'];
  if (path is! String) return null;
  final texts = currentTurnTexts(path);
  if (texts == null) return null;
  final last = input['last_assistant_message'];
  final finalReply = last is String && last.trim().isNotEmpty ? last : null;
  // Blocks that belong to the final reply are judged as part of it.
  final earlier = [
    for (final block in texts)
      if (finalReply == null || !finalReply.contains(block.text.trim()))
        block.text,
  ];
  final failing = [
    for (final text in earlier)
      if (replyVerdict(text).sendBack) text,
  ];
  final finalVerdict = finalReply == null ? null : replyVerdict(finalReply);
  final finalFails = finalVerdict != null && finalVerdict.sendBack;
  if (failing.isEmpty) {
    return finalFails ? finalReplyReason(finalVerdict.reason) : '';
  }
  return turnReason(
      [...failing, if (finalFails && finalReply != null) finalReply]);
}

/// The block decision JSON to print for [stdin], or `null` to let the turn
/// end. Never throws.
String? stopHookOutput(String stdin) {
  try {
    final input = jsonDecode(stdin);
    if (input is Map<String, Object?> && input['stop_hook_active'] != true) {
      final reason = _turnSendBack(input);
      if (reason != null) {
        return reason.isEmpty
            ? null
            : jsonEncode({'decision': 'block', 'reason': reason});
      }
    }
  } on Object {
    // Fall back to the 004 rule below.
  }
  try {
    final verdict = hookVerdict(stdin);
    if (!verdict.sendBack) return null;
    return jsonEncode(
      {'decision': 'block', 'reason': finalReplyReason(verdict.reason)},
    );
  } on Object {
    return null;
  }
}

/// The tool texts of one decoded transcript line that the pre-tool hook
/// judges, as (kind, text, minimum letters, tool_use id): Bash descriptions
/// and AskUserQuestion texts of a non-sidechain assistant line (016 D8).
List<(String, String, int, Object?)> _toolTexts(Object? json) {
  if (json is! Map<String, Object?> || json['isSidechain'] == true) {
    return const [];
  }
  final message = json['message'];
  final content = message is Map<String, Object?> ? message['content'] : null;
  if (content is! List<Object?>) return const [];
  final texts = <(String, String, int, Object?)>[];
  for (final item in content) {
    if (item is! Map<String, Object?> || item['type'] != 'tool_use') continue;
    final input = item['input'];
    if (input is! Map<String, Object?>) continue;
    final description = input['description'];
    if (item['name'] == 'Bash' &&
        description is String &&
        description.trim().isNotEmpty) {
      texts
          .add(('description', description, minDescriptionLetters, item['id']));
    }
    final question =
        item['name'] == 'AskUserQuestion' ? _questionText(input) : null;
    if (question != null) {
      texts.add(('question', question, minLatinLetters, item['id']));
    }
  }
  return texts;
}

/// `--calibrate` (016 research.md D8): counts per kind and reason over the
/// transcripts at [paths], then one location per send-back of a text with
/// Han ideographs. Only counts and ids are printed.
void _calibrate(List<String> paths, StringSink out) {
  const kinds = ['text', 'thinking', 'description', 'question'];
  const reasons = [
    ReplyReason.chinese,
    ReplyReason.tooShort,
    ReplyReason.english,
    ReplyReason.japanese,
    ReplyReason.mostlyEnglish,
  ];
  final counts = {for (final kind in kinds) kind: <ReplyReason, int>{}};
  final locations = <String>[];
  var unreadableFiles = 0;
  var unreadableLines = 0;

  void count(String kind, String text, int minLatin, String file, Object? id) {
    final verdict = replyVerdict(text, minLatin: minLatin);
    final byReason = counts[kind]!;
    byReason[verdict.reason] = (byReason[verdict.reason] ?? 0) + 1;
    if (verdict.sendBack && verdict.hanCount > 0) {
      locations.add('$kind ${verdict.reason.name} $file $id');
    }
  }

  for (final path in paths) {
    final chunk = readTranscript(path);
    if (chunk == null) {
      unreadableFiles++;
      continue;
    }
    final file = path.split('/').last;
    for (final block in chunk.blocks) {
      count(block.kind.name, block.text, minLatinLetters, file, block.uuid);
    }
    for (final line in File(path).readAsLinesSync()) {
      if (line.trim().isEmpty) continue;
      final Object? json;
      try {
        json = jsonDecode(line);
      } on FormatException {
        unreadableLines++;
        continue;
      }
      for (final (kind, text, minLatin, id) in _toolTexts(json)) {
        count(kind, text, minLatin, file, id);
      }
    }
  }
  out.writeln('[calibrate] ${paths.length} transcripts ($unreadableFiles '
      'unreadable), $unreadableLines unreadable lines skipped');
  for (final kind in kinds) {
    final byReason = counts[kind]!;
    out.writeln('$kind: ${[
      for (final reason in reasons) '${reason.name}=${byReason[reason] ?? 0}',
    ].join(' ')}');
  }
  locations.forEach(out.writeln);
}

const String _usage = 'Usage: dart tool/reply_language.dart '
    '[--file <path> [--min <letters>] | --hook pre-tool | --hook post-tool |\n'
    '  --calibrate <transcript.jsonl>...]\n'
    'Without arguments: Stop hook mode (hook JSON on stdin).';

/// Runs the command line interface; returns the exit code.
int runReplyLanguage(
  List<String> args,
  String stdin,
  StringSink out,
  StringSink err, {
  String? stateDir,
}) {
  if (args.isNotEmpty && args.first == '--calibrate') {
    if (args.length < 2) {
      err.writeln(_usage);
      return 2;
    }
    _calibrate(args.sublist(1), out);
    return 0;
  }
  if (args.isEmpty) {
    final output = stopHookOutput(stdin);
    if (output != null) out.writeln(output);
    return 0;
  }
  if (args case ['--hook', final mode]
      when mode == 'pre-tool' || mode == 'post-tool') {
    final dir = stateDir ?? defaultStateDir();
    final output = mode == 'pre-tool'
        ? preToolOutput(stdin, stateDir: dir)
        : postToolOutput(stdin, stateDir: dir);
    if (output != null) out.writeln(output);
    return 0;
  }
  final int? minLatin = switch (args) {
    ['--file', _] => minLatinLetters,
    ['--file', _, '--min', final value] => int.tryParse(value),
    _ => null,
  };
  if (minLatin == null || minLatin < 0) {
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
  final verdict = replyVerdict(reply, minLatin: minLatin);
  final label = verdict.sendBack ? 'send back' : 'pass';
  out.writeln(
    '$label (${verdict.reason.name}): '
    'han=${verdict.hanCount} latin=${verdict.latinCount}'
    '${switch (verdict.reason) {
      ReplyReason.japanese => ' kana=${verdict.kanaCount}',
      ReplyReason.mostlyEnglish => ' words=${verdict.functionWordCount}',
      _ => '',
    }}',
  );
  return verdict.sendBack ? 1 : 0;
}

final RegExp _fence = RegExp(r'^\s*(`{3,}|~{3,})');
final RegExp _inlineCode = RegExp(r'(`+)(.+?)\1');
final RegExp _linkTarget = RegExp(r'\]\([^)]*\)');
final RegExp _url = RegExp(r'[A-Za-z][A-Za-z0-9+.-]*://\S+');
final RegExp _whitespace = RegExp(r'\s+');
final RegExp _dottedWord = RegExp(r'\w\.\w');

/// A whole ASCII word, for counting [englishFunctionWords].
final RegExp _asciiWord = RegExp('[A-Za-z]+');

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

bool _isKana(int codePoint) {
  for (final (low, high) in kanaRanges) {
    if (codePoint >= low && codePoint <= high) return true;
  }
  return false;
}

void main(List<String> args) {
  var input = '';
  if (args.isEmpty || args.first == '--hook') {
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
