import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/language_scan.dart';

/// A CJK ideograph built at run time, so this file contains no CJK text.
final String c = String.fromCharCode(0x6e2c);

CjkHit hit(int line, CjkKind kind) => CjkHit(line, kind);

void main() {
  group('isCjk', () {
    test('covers the same ranges as scripts/check_language.sh', () {
      for (final cp in [0x3000, 0x303f, 0x3400, 0x4dbf, 0x4e00, 0x9fff]) {
        expect(isCjk(cp), isTrue, reason: cp.toRadixString(16));
      }
      for (final cp in [0xf900, 0xfaff, 0xff00, 0xffef]) {
        expect(isCjk(cp), isTrue, reason: cp.toRadixString(16));
      }
      for (final cp in [0x41, 0x2fff, 0x3040, 0xa000, 0xfb00, 0xfff0]) {
        expect(isCjk(cp), isFalse, reason: cp.toRadixString(16));
      }
    });
  });

  group('scanCjk', () {
    test('source without CJK has no hits', () {
      expect(scanCjk(''), isEmpty);
      expect(scanCjk("var a = 'b'; // c\n/* d */"), isEmpty);
    });

    test('line and doc comments are comment', () {
      expect(scanCjk('var a = 1; // $c'), [hit(1, CjkKind.comment)]);
      expect(scanCjk('\n/// $c\nvar a;'), [hit(2, CjkKind.comment)]);
    });

    test('block comments nest', () {
      expect(scanCjk('/* outer /* inner */ still $c */ x$c'), [
        hit(1, CjkKind.comment),
        hit(1, CjkKind.code),
      ]);
    });

    test('an unterminated block comment runs to the end of the file', () {
      expect(scanCjk('/* open\n$c'), [hit(2, CjkKind.comment)]);
    });

    test('single and double quoted strings are text', () {
      expect(scanCjk("const a = '$c';"), [hit(1, CjkKind.text)]);
      expect(scanCjk('const a = "$c";'), [hit(1, CjkKind.text)]);
    });

    test('multi-line strings are text on every line', () {
      expect(scanCjk("const a = '''\nx $c\n''';"), [hit(2, CjkKind.text)]);
      expect(scanCjk('const a = """\n\n$c""";'), [hit(3, CjkKind.text)]);
    });

    test('a quote inside a triple-quoted string does not end it', () {
      expect(scanCjk("const a = '''it's $c''';"), [hit(1, CjkKind.text)]);
    });

    test('raw strings: a backslash does not escape the closing quote', () {
      expect(scanCjk("const a = r'\\'; // $c"), [hit(1, CjkKind.comment)]);
    });

    test(r'raw strings: ${ } is literal text', () {
      expect(scanCjk("const a = r'\${$c}';"), [hit(1, CjkKind.text)]);
      expect(scanCjk("const a = r'''\n\${$c}''';"), [hit(2, CjkKind.text)]);
    });

    test('an escaped quote does not end the string', () {
      expect(scanCjk("const a = '\\'$c';"), [hit(1, CjkKind.text)]);
      expect(scanCjk('const a = "\\"$c";'), [hit(1, CjkKind.text)]);
    });

    test(r'$name interpolation keeps the rest of the string as text', () {
      expect(scanCjk("final a = '\$name $c';"), [hit(1, CjkKind.text)]);
    });

    test(r'${ } expressions are code, strings nested in them are text', () {
      expect(scanCjk("final a = '\${f('$c')}';\nfinal b = '\${g($c)}';"), [
        hit(1, CjkKind.text),
        hit(2, CjkKind.code),
      ]);
    });

    test(r'braces inside ${ } do not end the interpolation early', () {
      expect(scanCjk("final a = '\${ {'k': 1}['k'] } $c';"), [
        hit(1, CjkKind.text),
      ]);
      expect(scanCjk("final a = '\${ {'k': $c} }';"), [hit(1, CjkKind.code)]);
    });

    test('comment markers inside strings and quotes inside comments', () {
      expect(scanCjk("final a = '// $c';"), [hit(1, CjkKind.text)]);
      expect(scanCjk("final a = '/* $c */';"), [hit(1, CjkKind.text)]);
      expect(scanCjk("// '$c'\nvar b;"), [hit(1, CjkKind.comment)]);
    });

    test('CJK in an identifier is code', () {
      expect(scanCjk('var x$c = 1;'), [hit(1, CjkKind.code)]);
    });

    test('an unterminated string runs to the end of the file', () {
      expect(scanCjk("final a = 'open\n$c"), [hit(2, CjkKind.text)]);
    });

    test('one hit per line and kind, ordered by line then kind', () {
      expect(scanCjk("x$c$c; '$c$c' // $c$c\n'$c'"), [
        hit(1, CjkKind.comment),
        hit(1, CjkKind.text),
        hit(1, CjkKind.code),
        hit(2, CjkKind.text),
      ]);
    });

    test('characters outside the BMP do not shift the line count', () {
      final emoji = String.fromCharCode(0x1f600);
      expect(scanCjk("'$emoji'\n// $c"), [hit(2, CjkKind.comment)]);
    });
  });

  group('runLanguageScan', () {
    late Directory dir;
    late StringBuffer out;
    late StringBuffer err;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('language_scan_test');
      out = StringBuffer();
      err = StringBuffer();
    });

    tearDown(() => dir.deleteSync(recursive: true));

    String file(String name, String content) {
      final f = File('${dir.path}/$name')..writeAsStringSync(content);
      return f.path;
    }

    int run(List<String> args) => runLanguageScan(args, out, err);

    test('text in a text resource is allowed', () {
      final res = file('res.dart', "const a = '$c';\n");
      expect(run(['--text-resource', res, res]), 0);
      expect(out.toString(), isEmpty);
    });

    test('text in any other file is reported', () {
      final res = file('res.dart', "const a = 'a';\n");
      final other = file('other.dart', "\nconst a = '$c';\n");
      expect(run(['--text-resource', res, res, other]), 1);
      expect(
        out.toString(),
        '$other:2: CJK in text (allowed only in text resources)\n',
      );
    });

    test('comments and code in a text resource are reported', () {
      final res = file('res.dart', "// $c\nfinal a = '\${b$c}';\n");
      expect(run(['--text-resource', res, res]), 1);
      expect(out.toString(), '$res:1: CJK in comment\n$res:2: CJK in code\n');
    });

    test('a file without CJK passes', () {
      final plain = file('plain.dart', "const a = 'a';\n");
      expect(run([plain]), 0);
      expect(out.toString(), isEmpty);
    });

    test('usage errors exit with 2', () {
      expect(run([]), 2);
      expect(run(['--text-resource']), 2);
      expect(run(['--unknown', file('a.dart', '')]), 2);
      expect(err.toString(), contains('Usage'));
    });

    test('an unreadable file exits with 2', () {
      expect(run(['${dir.path}/missing.dart']), 2);
      expect(err.toString(), contains('missing.dart'));
    });
  });
}
