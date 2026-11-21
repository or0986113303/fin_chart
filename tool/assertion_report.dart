// Reports the test assertions and test cases that the current branch changed
// or removed since it forked from develop, and the skip markers it added, for
// scripts/assertion_report.sh (run by scripts/check.sh).
//
// Usage: dart tool/assertion_report.dart
//
// The report is information for review: the exit code is 0 for every outcome
// (2 only for a usage error), and scripts/check.sh ignores it anyway.
// Design: specs/004-dev-guardrails/research.md (Decisions 7-11),
// data-model.md ("Assertion report") and contracts/guardrails.md
// ("Assertion report CLI", "Report format").
import 'dart:convert';
import 'dart:io';

/// The branch feature branches fork from.
const String baseBranch = 'develop';

/// Branches that are compared with nothing.
const Set<String> noCompareBranches = {'develop', 'main'};

/// Only `.dart` files below this directory are considered.
const String testDirectory = 'test/';

/// What a call is: an assertion (`expect` family), a test case (`test`,
/// `testWidgets`) or a group (`group`).
enum CallKind { assertion, testCase, group }

/// A call in a test source, from the line of its name to the line of its
/// matching closing parenthesis.
final class CallRange {
  const CallRange(this.kind, this.name, this.firstLine, this.lastLine);

  final CallKind kind;
  final String name;

  /// 1-based line of the name.
  final int firstLine;

  /// Line of the matching `)`, or the last line when unbalanced.
  final int lastLine;

  bool contains(int line) => line >= firstLine && line <= lastLine;

  @override
  bool operator ==(Object other) =>
      other is CallRange &&
      other.kind == kind &&
      other.name == name &&
      other.firstLine == firstLine &&
      other.lastLine == lastLine;

  @override
  int get hashCode => Object.hash(kind, name, firstLine, lastLine);

  @override
  String toString() => 'CallRange(${kind.name}, $name, $firstLine-$lastLine)';
}

/// The calls of a test source and the lines with a `skip:` marker in code.
final class TestSourceScan {
  const TestSourceScan(this.calls, this.skipLines);

  /// Ordered by [CallRange.firstLine].
  final List<CallRange> calls;
  final Set<int> skipLines;
}

/// A line of a diff: its line number (old for removed, new for added lines)
/// and its content.
typedef DiffLine = (int, String);

/// One hunk of a unified diff with zero context lines.
final class DiffHunk {
  DiffHunk({List<DiffLine>? removed, List<DiffLine>? added})
      : removed = removed ?? [],
        added = added ?? [];

  final List<DiffLine> removed;
  final List<DiffLine> added;

  bool get addsLines => added.isNotEmpty;
}

/// The hunks of one file; [oldPath] is `null` for a new file, [newPath] for a
/// deleted one.
final class DiffFile {
  DiffFile(this.oldPath, this.newPath, [List<DiffHunk>? hunks])
      : hunks = hunks ?? [];

  final String? oldPath;
  final String? newPath;
  final List<DiffHunk> hunks;

  bool get deleted => newPath == null;
}

enum ChangeKind { changed, removed, skipAdded }

/// One reported item: a touched assertion or test case, or an added skip
/// marker.
final class AssertionChange {
  const AssertionChange(
    this.kind,
    this.call,
    this.path,
    this.lines, {
    this.fileDeleted = false,
  });

  final ChangeKind kind;
  final CallKind call;
  final String path;

  /// Removed lines (old numbers) or the added skip line (new number); the
  /// first one is the reported line.
  final List<DiffLine> lines;
  final bool fileDeleted;

  int get line => lines.first.$1;

  @override
  bool operator ==(Object other) =>
      other is AssertionChange &&
      other.kind == kind &&
      other.call == call &&
      other.path == path &&
      other.fileDeleted == fileDeleted &&
      other.lines.length == lines.length &&
      [
        for (var i = 0; i < lines.length; i++) other.lines[i] == lines[i],
      ].every((same) => same);

  @override
  int get hashCode =>
      Object.hash(kind, call, path, fileDeleted, Object.hashAll(lines));

  @override
  String toString() =>
      'AssertionChange(${kind.name}, ${call.name}, $path, $lines'
      '${fileDeleted ? ', deleted' : ''})';
}

/// The result of one report run.
sealed class ReportOutcome {
  const ReportOutcome();
}

/// The current branch is `develop` or `main`.
final class OnNoCompareBranch extends ReportOutcome {
  const OnNoCompareBranch(this.branch);
  final String branch;
}

/// The repository has no `develop` branch.
final class NoBaseBranch extends ReportOutcome {
  const NoBaseBranch();
}

/// A git command failed.
final class GitFailed extends ReportOutcome {
  const GitFailed(this.message);
  final String message;
}

/// The branch was compared with [base] (abbreviated merge-base commit).
final class Compared extends ReportOutcome {
  const Compared(this.base, this.changes);
  final String base;
  final List<AssertionChange> changes;
}

/// Finds the calls and skip markers of a test source.
TestSourceScan scanTestSource(String source) =>
    _TestScanner(source.runes.toList()).scan();

final RegExp _hunkHeader =
    RegExp(r'^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@');

/// Parses `git diff --unified=0` output.
List<DiffFile> parseUnifiedDiff(String diff) {
  final files = <DiffFile>[];
  String? oldPath;
  var inHeader = false;
  DiffHunk? hunk;
  var oldLeft = 0;
  var newLeft = 0;
  var oldLine = 0;
  var newLine = 0;

  for (final line in diff.split('\n')) {
    if (hunk != null && (oldLeft > 0 || newLeft > 0)) {
      if (line.startsWith('-') && oldLeft > 0) {
        hunk.removed.add((oldLine++, line.substring(1)));
        oldLeft--;
        continue;
      }
      if (line.startsWith('+') && newLeft > 0) {
        hunk.added.add((newLine++, line.substring(1)));
        newLeft--;
        continue;
      }
      if (line.startsWith(r'\')) continue;
    }
    if (line.startsWith('diff --git ')) {
      inHeader = true;
      oldPath = null;
      hunk = null;
    } else if (inHeader && line.startsWith('--- ')) {
      oldPath = _diffPath(line.substring(4), 'a/');
    } else if (inHeader && line.startsWith('+++ ')) {
      files.add(DiffFile(oldPath, _diffPath(line.substring(4), 'b/')));
      inHeader = false;
    } else if (line.startsWith('@@ ') && files.isNotEmpty) {
      final match = _hunkHeader.firstMatch(line);
      if (match == null) continue;
      oldLine = int.parse(match.group(1)!);
      oldLeft = int.parse(match.group(2) ?? '1');
      newLine = int.parse(match.group(3)!);
      newLeft = int.parse(match.group(4) ?? '1');
      hunk = DiffHunk();
      files.last.hunks.add(hunk);
    }
  }
  return files;
}

String? _diffPath(String raw, String prefix) {
  final path = raw.trimRight();
  if (path == '/dev/null') return null;
  return path.startsWith(prefix) ? path.substring(prefix.length) : path;
}

/// The reported items of one file: touched assertion and test case ranges of
/// [oldSource], and added skip markers in test case and group ranges of
/// [newSource].
List<AssertionChange> findChanges(
  DiffFile file, {
  String? oldSource,
  String? newSource,
}) {
  final result = <AssertionChange>[];
  final oldPath = file.oldPath;
  if (oldSource != null && oldPath != null) {
    for (final range in scanTestSource(oldSource).calls) {
      if (range.kind == CallKind.group) continue;
      final lines = <DiffLine>[];
      var adds = false;
      for (final hunk in file.hunks) {
        for (final removed in hunk.removed) {
          final inRange = range.kind == CallKind.assertion
              ? range.contains(removed.$1)
              : removed.$1 == range.firstLine;
          if (!inRange) continue;
          lines.add(removed);
          adds = adds || hunk.addsLines;
        }
      }
      if (lines.isEmpty) continue;
      result.add(
        AssertionChange(
          adds && !file.deleted ? ChangeKind.changed : ChangeKind.removed,
          range.kind,
          oldPath,
          lines,
          fileDeleted: file.deleted,
        ),
      );
    }
  }

  final newPath = file.newPath;
  if (newSource != null && newPath != null) {
    final scan = scanTestSource(newSource);
    final containers =
        scan.calls.where((c) => c.kind != CallKind.assertion).toList();
    for (final hunk in file.hunks) {
      for (final added in hunk.added) {
        if (!scan.skipLines.contains(added.$1)) continue;
        CallRange? innermost;
        for (final call in containers) {
          if (call.contains(added.$1) &&
              (innermost == null || call.firstLine > innermost.firstLine)) {
            innermost = call;
          }
        }
        if (innermost == null) continue;
        result.add(
          AssertionChange(ChangeKind.skipAdded, innermost.kind, newPath, [
            added,
          ]),
        );
      }
    }
  }
  return result;
}

const String _since = 'since $baseBranch (%s, uncommitted changes included)';

/// The report text (summary line, then one block per item).
String formatReport(ReportOutcome outcome) {
  switch (outcome) {
    case OnNoCompareBranch(:final branch):
      return '[assertions] On $branch: no feature branch to compare.\n';
    case NoBaseBranch():
      return '[assertions] No $baseBranch branch: '
          'cannot find the starting point.\n';
    case GitFailed(:final message):
      return '[assertions] git failed: $message\n';
    case Compared(:final base, :final changes) when changes.isEmpty:
      return '[assertions] None changed, removed or skipped '
          '${_since.replaceFirst('%s', base)}.\n';
    case Compared(:final base, :final changes):
      final sorted = [...changes]..sort(
          (a, b) => a.path != b.path
              ? a.path.compareTo(b.path)
              : a.line.compareTo(b.line),
        );
      final buffer = StringBuffer(
        '[assertions] ${changes.length} changed, removed or skipped '
        '${_since.replaceFirst('%s', base)}:\n',
      );
      for (final change in sorted) {
        final kind = switch (change.kind) {
          ChangeKind.changed => 'changed',
          ChangeKind.removed => 'removed',
          ChangeKind.skipAdded => 'skip added',
        };
        final call = switch (change.call) {
          CallKind.assertion => 'assertion',
          CallKind.testCase => 'test case',
          CallKind.group => 'group',
        };
        final deleted = change.fileDeleted ? ' (file deleted)' : '';
        buffer.writeln('$kind $call ${change.path}:${change.line}$deleted');
        final sign = change.kind == ChangeKind.skipAdded ? '+' : '-';
        for (final (number, text) in change.lines) {
          buffer.writeln('  $sign$number: ${text.trimRight()}');
        }
      }
      return buffer.toString();
  }
}

const String _usage = 'Usage: dart tool/assertion_report.dart (no arguments)';

/// A failed git command, reported as [GitFailed].
final class _GitError implements Exception {
  const _GitError(this.message);
  final String message;
}

/// Runs the command line interface in [workingDirectory]; returns the exit
/// code.
Future<int> runAssertionReport(
  List<String> args,
  StringSink out,
  StringSink err, {
  String? workingDirectory,
}) async {
  if (args.isNotEmpty) {
    err.writeln(_usage);
    return 2;
  }
  ReportOutcome outcome;
  try {
    outcome = await _compare(workingDirectory ?? Directory.current.path);
  } on _GitError catch (e) {
    outcome = GitFailed(e.message);
  } on ProcessException catch (e) {
    outcome = GitFailed(e.message);
  }
  out.write(formatReport(outcome));
  return 0;
}

Future<ReportOutcome> _compare(String directory) async {
  Future<ProcessResult> git(List<String> args, String dir) => Process.run(
        'git',
        args,
        workingDirectory: dir,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
      );

  Future<String> gitOut(List<String> args, String dir) async {
    final result = await git(args, dir);
    if (result.exitCode != 0) {
      final message = (result.stderr as String).trim().split('\n').first;
      throw _GitError(message.isEmpty ? 'git ${args.first}' : message);
    }
    return result.stdout as String;
  }

  final root =
      (await gitOut(['rev-parse', '--show-toplevel'], directory)).trim();
  final branch =
      (await gitOut(['rev-parse', '--abbrev-ref', 'HEAD'], root)).trim();
  if (noCompareBranches.contains(branch)) return OnNoCompareBranch(branch);

  final hasBase = await git([
    'rev-parse',
    '--verify',
    '--quiet',
    'refs/heads/$baseBranch',
  ], root);
  if (hasBase.exitCode != 0) return const NoBaseBranch();

  final base = (await gitOut(['merge-base', 'HEAD', baseBranch], root)).trim();
  final short = (await gitOut(['rev-parse', '--short', base], root)).trim();
  final diff = await gitOut([
    'diff',
    '-M',
    '--unified=0',
    '--no-color',
    '--no-ext-diff',
    '--src-prefix=a/',
    '--dst-prefix=b/',
    base,
    '--',
    testDirectory,
  ], root);

  final changes = <AssertionChange>[];
  for (final file in parseUnifiedDiff(diff)) {
    final path = file.newPath ?? file.oldPath;
    if (path == null || !path.endsWith('.dart')) continue;
    final oldPath = file.oldPath;
    final newPath = file.newPath;
    final hasRemoved = file.hunks.any((h) => h.removed.isNotEmpty);
    final oldSource = hasRemoved && oldPath != null
        ? await gitOut(['show', '$base:$oldPath'], root)
        : null;
    final newSource = file.hunks.any((h) => h.addsLines) && newPath != null
        ? File('$root/$newPath').readAsStringSync()
        : null;
    changes.addAll(
      findChanges(file, oldSource: oldSource, newSource: newSource),
    );
  }
  return Compared(short, changes);
}

Future<void> main(List<String> args) async {
  exitCode = await runAssertionReport(args, stdout, stderr);
}

const int _newline = 0x0a;
const int _slash = 0x2f;
const int _star = 0x2a;
const int _backslash = 0x5c;
const int _dollar = 0x24;
const int _openBrace = 0x7b;
const int _closeBrace = 0x7d;
const int _openParen = 0x28;
const int _closeParen = 0x29;
const int _singleQuote = 0x27;
const int _doubleQuote = 0x22;
const int _dot = 0x2e;
const int _colon = 0x3a;
const int _space = 0x20;
const int _tab = 0x09;

bool _isIdentifierStart(int cp) =>
    (cp >= 0x41 && cp <= 0x5a) || (cp >= 0x61 && cp <= 0x7a) || cp == 0x5f;

bool _isIdentifierPart(int cp) =>
    _isIdentifierStart(cp) || (cp >= 0x30 && cp <= 0x39) || cp == _dollar;

bool _isQuote(int? cp) => cp == _singleQuote || cp == _doubleQuote;

CallKind? _callKind(String name) {
  if (name == 'expect' ||
      name == 'expectLater' ||
      name.startsWith('expectAsync')) {
    return CallKind.assertion;
  }
  if (name == 'test' || name == 'testWidgets') return CallKind.testCase;
  if (name == 'group') return CallKind.group;
  return null;
}

/// An opened call: its kind, name and first line.
typedef _OpenCall = (CallKind, String, int);

/// Skips comments and strings (with `${ }` treated as code) and matches
/// parentheses; the same lexical rules as tool/language_scan.dart.
class _TestScanner {
  _TestScanner(this._source);

  final List<int> _source;
  final List<CallRange> _calls = [];
  final Set<int> _skipLines = {};

  /// One entry per open `(`: the call it starts, or `null`.
  final List<_OpenCall?> _parens = [];
  int _index = 0;
  int _line = 1;

  /// The last code character that is not whitespace.
  int? _lastCode;

  TestSourceScan scan() {
    _code(interpolation: false);
    for (final open in _parens) {
      if (open != null) _calls.add(CallRange(open.$1, open.$2, open.$3, _line));
    }
    _calls.sort((a, b) => a.firstLine.compareTo(b.firstLine));
    return TestSourceScan(_calls, _skipLines);
  }

  bool get _atEnd => _index >= _source.length;

  int? _peek([int offset = 0]) {
    final i = _index + offset;
    return i < _source.length ? _source[i] : null;
  }

  void _advance() {
    if (_source[_index++] == _newline) _line++;
  }

  /// The next character after spaces and tabs (not newlines).
  int? _peekAfterBlanks() {
    var i = _index;
    while (i < _source.length && (_source[i] == _space || _source[i] == _tab)) {
      i++;
    }
    return i < _source.length ? _source[i] : null;
  }

  void _code({required bool interpolation}) {
    var depth = 0;
    while (!_atEnd) {
      final cp = _source[_index];
      final next = _peek(1);
      if (cp == _slash && next == _slash) {
        _lineComment();
      } else if (cp == _slash && next == _star) {
        _blockComment();
      } else if (_isQuote(cp)) {
        _string(raw: false);
        _lastCode = cp;
      } else if (_isIdentifierStart(cp)) {
        _identifier();
      } else if (cp == _openParen) {
        _parens.add(null);
        _advance();
        _lastCode = cp;
      } else if (cp == _closeParen) {
        if (_parens.isNotEmpty) {
          final open = _parens.removeLast();
          if (open != null) {
            _calls.add(CallRange(open.$1, open.$2, open.$3, _line));
          }
        }
        _advance();
        _lastCode = cp;
      } else if (interpolation && cp == _openBrace) {
        depth++;
        _advance();
        _lastCode = cp;
      } else if (interpolation && cp == _closeBrace) {
        _advance();
        _lastCode = cp;
        if (depth == 0) return;
        depth--;
      } else {
        final blank = cp == _space || cp == _tab || cp == _newline;
        _advance();
        if (!blank) _lastCode = cp;
      }
    }
  }

  void _identifier() {
    final start = _index;
    final afterDot = _lastCode == _dot;
    while (!_atEnd && _isIdentifierPart(_source[_index])) {
      _advance();
    }
    final name = String.fromCharCodes(_source, start, _index);
    _lastCode = _source[_index - 1];
    if (name == 'r' && _isQuote(_peek())) {
      _string(raw: true);
      _lastCode = _singleQuote;
      return;
    }
    if (afterDot) return;
    final following = _peekAfterBlanks();
    if (name == 'skip' && following == _colon) {
      _skipLines.add(_line);
      return;
    }
    final kind = _callKind(name);
    if (kind != null && following == _openParen) {
      while (_source[_index] != _openParen) {
        _advance();
      }
      _parens.add((kind, name, _line));
      _advance();
      _lastCode = _openParen;
    }
  }

  void _lineComment() {
    while (!_atEnd && _source[_index] != _newline) {
      _advance();
    }
  }

  void _blockComment() {
    var depth = 0;
    while (!_atEnd) {
      final cp = _source[_index];
      final next = _peek(1);
      if (cp == _slash && next == _star) {
        depth++;
        _advance();
        _advance();
      } else if (cp == _star && next == _slash) {
        depth--;
        _advance();
        _advance();
        if (depth == 0) return;
      } else {
        _advance();
      }
    }
  }

  /// A string literal starting at its opening quote.
  void _string({required bool raw}) {
    final quote = _source[_index];
    final triple = _peek(1) == quote && _peek(2) == quote;
    final quoteLength = triple ? 3 : 1;
    for (var i = 0; i < quoteLength; i++) {
      _advance();
    }
    while (!_atEnd) {
      final cp = _source[_index];
      if (cp == quote &&
          (!triple || (_peek(1) == quote && _peek(2) == quote))) {
        for (var i = 0; i < quoteLength; i++) {
          _advance();
        }
        return;
      }
      if (!raw && cp == _backslash) {
        _advance();
        if (!_atEnd) _advance();
      } else if (!raw && cp == _dollar && _peek(1) == _openBrace) {
        _advance();
        _advance();
        _code(interpolation: true);
      } else {
        _advance();
      }
    }
  }
}
