// Classifies CJK characters in Dart sources as comment, text (string literal
// content) or code, for scripts/check_language.sh.
//
// Usage: dart tool/language_scan.dart [--text-resource <path>]... <file>...
//
// Every CJK hit is reported as `path:line: CJK in <kind>`, except hits of kind
// text in a file named with --text-resource. Exit code 0 when nothing is
// reported, 1 when something is, 2 for usage or I/O errors.
//
// The scanner follows the Dart lexical grammar only as far as token boundaries
// matter: nested block comments, single, double and triple quoted strings,
// raw strings, escapes and `$name` / `${ }` interpolation. It does not parse.
// Design: specs/003-i18n-language-setting/research.md (Decision 12) and
// data-model.md ("Language scan").
import 'dart:io';

/// Where a CJK character appears in a Dart source.
enum CjkKind { comment, text, code }

/// A line that contains at least one CJK character of [kind].
final class CjkHit {
  const CjkHit(this.line, this.kind);

  /// 1-based line number.
  final int line;
  final CjkKind kind;

  @override
  bool operator ==(Object other) =>
      other is CjkHit && other.line == line && other.kind == kind;

  @override
  int get hashCode => Object.hash(line, kind);

  @override
  String toString() => 'CjkHit($line, ${kind.name})';
}

/// The CJK ranges of scripts/check_language.sh: punctuation, ideographs,
/// extension A, compatibility ideographs and full-width forms.
const List<(int, int)> cjkRanges = [
  (0x3000, 0x303f),
  (0x3400, 0x4dbf),
  (0x4e00, 0x9fff),
  (0xf900, 0xfaff),
  (0xff00, 0xffef),
];

bool isCjk(int codePoint) {
  for (final (low, high) in cjkRanges) {
    if (codePoint >= low && codePoint <= high) return true;
  }
  return false;
}

/// Returns one hit per line and kind, ordered by line, then kind.
///
/// An unterminated string or comment runs to the end of the source (the
/// analyzer reports the syntax error itself).
List<CjkHit> scanCjk(String source) {
  final hits = _Scanner(source.runes.toList()).scan().toList()
    ..sort(
      (a, b) =>
          a.line != b.line ? a.line - b.line : a.kind.index - b.kind.index,
    );
  return hits;
}

const int _newline = 0x0a;
const int _slash = 0x2f;
const int _star = 0x2a;
const int _backslash = 0x5c;
const int _dollar = 0x24;
const int _openBrace = 0x7b;
const int _closeBrace = 0x7d;
const int _singleQuote = 0x27;
const int _doubleQuote = 0x22;
const int _lowerR = 0x72;

bool _isIdentifierStart(int cp) =>
    (cp >= 0x41 && cp <= 0x5a) || (cp >= 0x61 && cp <= 0x7a) || cp == 0x5f;

bool _isIdentifierPart(int cp) =>
    _isIdentifierStart(cp) || (cp >= 0x30 && cp <= 0x39) || cp == _dollar;

bool _isQuote(int? cp) => cp == _singleQuote || cp == _doubleQuote;

class _Scanner {
  _Scanner(this._source);

  final List<int> _source;
  final Set<CjkHit> _hits = {};
  int _index = 0;
  int _line = 1;

  Set<CjkHit> scan() {
    _code(interpolation: false);
    return _hits;
  }

  bool get _atEnd => _index >= _source.length;

  int? _peek([int offset = 0]) {
    final i = _index + offset;
    return i < _source.length ? _source[i] : null;
  }

  /// Consumes one code point, recording it as [kind] when it is CJK.
  void _advance(CjkKind kind) {
    final cp = _source[_index++];
    if (cp == _newline) {
      _line++;
    } else if (isCjk(cp)) {
      _hits.add(CjkHit(_line, kind));
    }
  }

  /// Code until the end of the source or, inside `${ }`, until the closing
  /// brace that matches the opening one (which the caller consumed).
  void _code({required bool interpolation}) {
    var depth = 0;
    while (!_atEnd) {
      final cp = _source[_index];
      final next = _peek(1);
      if (cp == _slash && next == _slash) {
        _lineComment();
      } else if (cp == _slash && next == _star) {
        _blockComment();
      } else if (cp == _lowerR && _isQuote(next) && !_followsIdentifier()) {
        _advance(CjkKind.code);
        _string(raw: true);
      } else if (_isQuote(cp)) {
        _string(raw: false);
      } else if (interpolation && cp == _openBrace) {
        depth++;
        _advance(CjkKind.code);
      } else if (interpolation && cp == _closeBrace) {
        _advance(CjkKind.code);
        if (depth == 0) return;
        depth--;
      } else {
        _advance(CjkKind.code);
      }
    }
  }

  bool _followsIdentifier() =>
      _index > 0 && _isIdentifierPart(_source[_index - 1]);

  void _lineComment() {
    while (!_atEnd && _source[_index] != _newline) {
      _advance(CjkKind.comment);
    }
  }

  void _blockComment() {
    var depth = 0;
    while (!_atEnd) {
      final cp = _source[_index];
      final next = _peek(1);
      if (cp == _slash && next == _star) {
        depth++;
        _advance(CjkKind.comment);
        _advance(CjkKind.comment);
      } else if (cp == _star && next == _slash) {
        depth--;
        _advance(CjkKind.comment);
        _advance(CjkKind.comment);
        if (depth == 0) return;
      } else {
        _advance(CjkKind.comment);
      }
    }
  }

  /// A string literal starting at its opening quote.
  void _string({required bool raw}) {
    final quote = _source[_index];
    final triple = _peek(1) == quote && _peek(2) == quote;
    final quoteLength = triple ? 3 : 1;
    for (var i = 0; i < quoteLength; i++) {
      _advance(CjkKind.code);
    }
    while (!_atEnd) {
      final cp = _source[_index];
      if (cp == quote &&
          (!triple || (_peek(1) == quote && _peek(2) == quote))) {
        for (var i = 0; i < quoteLength; i++) {
          _advance(CjkKind.code);
        }
        return;
      }
      if (!raw && cp == _backslash) {
        _advance(CjkKind.text);
        if (!_atEnd) _advance(CjkKind.text);
      } else if (!raw && cp == _dollar && _peek(1) == _openBrace) {
        _advance(CjkKind.code);
        _advance(CjkKind.code);
        _code(interpolation: true);
      } else if (!raw && cp == _dollar && _isIdentifierStart(_peek(1) ?? 0)) {
        _advance(CjkKind.code);
        while (!_atEnd &&
            _isIdentifierPart(_source[_index]) &&
            _source[_index] != _dollar) {
          _advance(CjkKind.code);
        }
      } else {
        _advance(CjkKind.text);
      }
    }
  }
}

const String _usage =
    'Usage: dart tool/language_scan.dart [--text-resource <path>]... <file>...';

String _normalize(String path) =>
    path.startsWith('./') ? path.substring(2) : path;

/// Runs the command line interface; returns the exit code.
int runLanguageScan(List<String> args, StringSink out, StringSink err) {
  final resources = <String>{};
  final files = <String>[];
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg == '--text-resource') {
      if (i + 1 >= args.length) {
        err.writeln('--text-resource needs a path.\n$_usage');
        return 2;
      }
      resources.add(_normalize(args[++i]));
    } else if (arg.startsWith('--')) {
      err.writeln('Unknown option $arg.\n$_usage');
      return 2;
    } else {
      files.add(arg);
    }
  }
  if (files.isEmpty) {
    err.writeln('No files given.\n$_usage');
    return 2;
  }

  var reported = false;
  for (final path in files) {
    final String source;
    try {
      source = File(path).readAsStringSync();
    } on Object catch (e) {
      err.writeln('Cannot read $path: $e');
      return 2;
    }
    final isResource = resources.contains(_normalize(path));
    for (final hit in scanCjk(source)) {
      if (hit.kind == CjkKind.text && isResource) continue;
      final suffix =
          hit.kind == CjkKind.text ? ' (allowed only in text resources)' : '';
      out.writeln('$path:${hit.line}: CJK in ${hit.kind.name}$suffix');
      reported = true;
    }
  }
  return reported ? 1 : 0;
}

void main(List<String> args) {
  exitCode = runLanguageScan(args, stdout, stderr);
}
