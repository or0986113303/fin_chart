import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/assertion_report.dart';

CallRange assertion(int first, int last, [String name = 'expect']) =>
    CallRange(CallKind.assertion, name, first, last);

CallRange testCase(int first, int last, [String name = 'test']) =>
    CallRange(CallKind.testCase, name, first, last);

/// Lines of [source] as diff lines numbered from [first] to [last].
List<DiffLine> linesOf(String source, int first, int last) {
  final lines = source.split('\n');
  return [for (var i = first; i <= last; i++) (i, lines[i - 1])];
}

const String oldTest = '''
void main() {
  test('a', () {
    expect(1, 1);
    expect(
      2,
      equals(2),
    );
  });
  // note
}''';

const String skippedTest = '''
void main() {
  group('g', () {
    test('a', () {
      expect(1, 1);
    }, skip: true);
  }, skip: 'later');
}''';

void main() {
  group('scanTestSource', () {
    test('finds single-line and multi-line assertions and test cases', () {
      expect(scanTestSource('expect(a, 1);').calls, [assertion(1, 1)]);
      expect(scanTestSource(oldTest).calls, [
        testCase(2, 8),
        assertion(3, 3),
        assertion(4, 7),
      ]);
    });

    test('knows the expect family, testWidgets and group', () {
      final scan = scanTestSource(
        'group(\'g\', () {\n'
        '  testWidgets(\'w\', (t) async {\n'
        '    await expectLater(f, completes);\n'
        '    expectAsync1((x) {});\n'
        '  });\n'
        '});',
      );
      expect(scan.calls, [
        const CallRange(CallKind.group, 'group', 1, 6),
        testCase(2, 5, 'testWidgets'),
        assertion(3, 3, 'expectLater'),
        assertion(4, 4, 'expectAsync1'),
      ]);
    });

    test('parentheses in strings do not end a call', () {
      final scan = scanTestSource(
        r"""expect(f(')'), "(");
expect(r'(', '''
)
''');
expect('${g(1)}', 1);""",
      );
      expect(scan.calls, [assertion(1, 1), assertion(2, 4), assertion(5, 5)]);
    });

    test('names in comments and strings are ignored', () {
      final scan = scanTestSource(
        "// expect(a)\n/* test( */ expect(b, 1);\nvar s = 'expect(x)';",
      );
      expect(scan.calls, [assertion(2, 2)]);
    });

    test('similar names and member calls are ignored', () {
      expect(
        scanTestSource(
          'myexpect(a); expected(b); foo.test(c); _test(d); tests(e);',
        ).calls,
        isEmpty,
      );
    });

    test('an unbalanced call runs to the end of the source', () {
      expect(scanTestSource('expect(a,\n  b').calls, [assertion(1, 2)]);
    });

    test('records skip markers in code only', () {
      final scan = scanTestSource(
        "test('a', () {}, skip: true);\n"
        "group('g', () {}, skip :'r');\n"
        '// skip: true\n'
        "var s = 'skip: true';\n"
        'x.skip: 1;\n'
        'skipped: true;',
      );
      expect(scan.skipLines, {1, 2});
    });
  });

  group('parseUnifiedDiff', () {
    const diff = r'''
diff --git a/test/a_test.dart b/test/a_test.dart
index 1111111..2222222 100644
--- a/test/a_test.dart
+++ b/test/a_test.dart
@@ -5 +5 @@ void main() {
-  expect(a, 1);
+  expect(a, 2);
@@ -9,2 +8,0 @@
-  x
---- not a header
@@ -20,0 +19,2 @@
+  p
++++ not a header
\ No newline at end of file
diff --git a/test/b_test.dart b/test/b_test.dart
deleted file mode 100644
--- a/test/b_test.dart
+++ /dev/null
@@ -1,2 +0,0 @@
-l1
-l2
diff --git a/test/n_test.dart b/test/n_test.dart
new file mode 100644
--- /dev/null
+++ b/test/n_test.dart
@@ -0,0 +1 @@
+new
diff --git a/test/old_test.dart b/test/new_test.dart
similarity index 90%
rename from test/old_test.dart
rename to test/new_test.dart
--- a/test/old_test.dart
+++ b/test/new_test.dart
@@ -3 +3 @@
-o
+n
''';

    test('reads paths, hunks and line numbers', () {
      final files = parseUnifiedDiff(diff);
      expect(files, hasLength(4));

      final a = files[0];
      expect((
        a.oldPath,
        a.newPath,
        a.deleted
      ), (
        'test/a_test.dart',
        'test/a_test.dart',
        false,
      ));
      expect(a.hunks, hasLength(3));
      expect(a.hunks[0].removed, [(5, '  expect(a, 1);')]);
      expect(a.hunks[0].added, [(5, '  expect(a, 2);')]);
      expect(a.hunks[1].removed, [(9, '  x'), (10, '--- not a header')]);
      expect(a.hunks[1].addsLines, isFalse);
      expect(a.hunks[2].removed, isEmpty);
      expect(a.hunks[2].added, [(19, '  p'), (20, '+++ not a header')]);

      final b = files[1];
      expect(
          (b.oldPath, b.newPath, b.deleted), ('test/b_test.dart', null, true));
      expect(b.hunks.single.removed, [(1, 'l1'), (2, 'l2')]);

      final n = files[2];
      expect((n.oldPath, n.newPath), (null, 'test/n_test.dart'));
      expect(n.hunks.single.added, [(1, 'new')]);

      final r = files[3];
      expect(
          (r.oldPath, r.newPath), ('test/old_test.dart', 'test/new_test.dart'));
      expect(r.hunks.single.removed, [(3, 'o')]);
    });

    test('empty diff has no files', () {
      expect(parseUnifiedDiff(''), isEmpty);
    });
  });

  group('findChanges', () {
    const path = 'test/a_test.dart';

    List<AssertionChange> changes(List<DiffHunk> hunks, {String? newSource}) =>
        findChanges(
          DiffFile(path, path, hunks),
          oldSource: oldTest,
          newSource: newSource,
        );

    test('a hunk that also adds lines is a change', () {
      expect(
        changes([
          DiffHunk(removed: linesOf(oldTest, 6, 6), added: [(6, 'x')]),
        ]),
        [
          AssertionChange(
            ChangeKind.changed,
            CallKind.assertion,
            path,
            linesOf(oldTest, 6, 6),
          ),
        ],
      );
    });

    test('a hunk that only removes lines is a removal', () {
      expect(changes([DiffHunk(removed: linesOf(oldTest, 3, 3))]), [
        AssertionChange(
          ChangeKind.removed,
          CallKind.assertion,
          path,
          linesOf(oldTest, 3, 3),
        ),
      ]);
    });

    test('lines outside assertions and test case names are ignored', () {
      expect(
        changes([
          DiffHunk(removed: linesOf(oldTest, 9, 9), added: [(9, '// x')]),
        ]),
        isEmpty,
      );
      expect(
        changes([
          DiffHunk(removed: linesOf(oldTest, 8, 8), added: [(8, '  },);')]),
        ]),
        isEmpty,
      );
    });

    test('a removed test case lists its name line and its assertions', () {
      expect(changes([DiffHunk(removed: linesOf(oldTest, 2, 8))]), [
        AssertionChange(
          ChangeKind.removed,
          CallKind.testCase,
          path,
          linesOf(oldTest, 2, 2),
        ),
        AssertionChange(
          ChangeKind.removed,
          CallKind.assertion,
          path,
          linesOf(oldTest, 3, 3),
        ),
        AssertionChange(
          ChangeKind.removed,
          CallKind.assertion,
          path,
          linesOf(oldTest, 4, 7),
        ),
      ]);
    });

    test('one item per range across hunks', () {
      expect(
        changes([
          DiffHunk(removed: linesOf(oldTest, 4, 4)),
          DiffHunk(removed: linesOf(oldTest, 6, 6), added: [(5, 'x')]),
        ]),
        [
          AssertionChange(ChangeKind.changed, CallKind.assertion, path, [
            ...linesOf(oldTest, 4, 4),
            ...linesOf(oldTest, 6, 6),
          ]),
        ],
      );
    });

    test('every range of a deleted file is removed', () {
      final result = findChanges(
        DiffFile(path, null, [DiffHunk(removed: linesOf(oldTest, 1, 10))]),
        oldSource: oldTest,
      );
      expect(result, hasLength(3));
      expect(
        result.every((c) => c.kind == ChangeKind.removed && c.fileDeleted),
        isTrue,
      );
    });

    test('added skip markers name the innermost test case or group', () {
      final result = findChanges(
        DiffFile(path, 'test/new_test.dart', [
          DiffHunk(added: linesOf(skippedTest, 5, 6)),
        ]),
        newSource: skippedTest,
      );
      expect(result, [
        AssertionChange(
          ChangeKind.skipAdded,
          CallKind.testCase,
          'test/new_test.dart',
          linesOf(skippedTest, 5, 5),
        ),
        AssertionChange(
          ChangeKind.skipAdded,
          CallKind.group,
          'test/new_test.dart',
          linesOf(skippedTest, 6, 6),
        ),
      ]);
    });

    test('skip false to skip true is one added skip marker', () {
      final old = skippedTest.replaceFirst('skip: true', 'skip: false');
      final result = findChanges(
        DiffFile(path, path, [
          DiffHunk(
            removed: linesOf(old, 5, 5),
            added: linesOf(skippedTest, 5, 5),
          ),
        ]),
        oldSource: old,
        newSource: skippedTest,
      );
      expect(result, [
        AssertionChange(
          ChangeKind.skipAdded,
          CallKind.testCase,
          path,
          linesOf(skippedTest, 5, 5),
        ),
      ]);
    });

    test('an added assertion is not reported', () {
      expect(
        findChanges(
          DiffFile(path, path, [DiffHunk(added: linesOf(skippedTest, 4, 4))]),
          oldSource: oldTest,
          newSource: skippedTest,
        ),
        isEmpty,
      );
    });
  });

  group('formatReport', () {
    test('summary lines without items', () {
      expect(
        formatReport(const OnNoCompareBranch('develop')),
        '[assertions] On develop: no feature branch to compare.\n',
      );
      expect(
        formatReport(const OnNoCompareBranch('main')),
        '[assertions] On main: no feature branch to compare.\n',
      );
      expect(
        formatReport(const NoBaseBranch()),
        '[assertions] No develop branch: cannot find the starting point.\n',
      );
      expect(
        formatReport(const GitFailed('fatal: bad revision')),
        '[assertions] git failed: fatal: bad revision\n',
      );
      expect(
        formatReport(const Compared('abc1234', [])),
        '[assertions] None changed, removed or skipped since develop '
        '(abc1234, uncommitted changes included).\n',
      );
    });

    test('items are ordered by path, then line', () {
      final report = formatReport(
        const Compared('abc1234', [
          AssertionChange(ChangeKind.skipAdded, CallKind.group, 'test/b.dart', [
            (9, '  }, skip: true);  '),
          ]),
          AssertionChange(
            ChangeKind.removed,
            CallKind.assertion,
            'test/a.dart',
            [(15, '  expect('), (16, '    x,')],
            fileDeleted: true,
          ),
          AssertionChange(
              ChangeKind.changed, CallKind.testCase, 'test/a.dart', [
            (3, "  test('t', () {"),
          ]),
        ]),
      );
      expect(
        report,
        '[assertions] 3 changed, removed or skipped since develop '
        '(abc1234, uncommitted changes included):\n'
        'changed test case test/a.dart:3\n'
        "  -3:   test('t', () {\n"
        'removed assertion test/a.dart:15 (file deleted)\n'
        '  -15:   expect(\n'
        '  -16:     x,\n'
        'skip added group test/b.dart:9\n'
        '  +9:   }, skip: true);\n',
      );
    });
  });

  group('runAssertionReport', () {
    late Directory repo;

    Future<void> git(List<String> args) async {
      final result = await Process.run(
          'git',
          [
            '-c',
            'user.name=test',
            '-c',
            'user.email=test@example.invalid',
            ...args,
          ],
          workingDirectory: repo.path);
      expect(result.exitCode, 0, reason: '${result.stderr}');
    }

    void write(String path, String content) {
      File('${repo.path}/$path')
        ..createSync(recursive: true)
        ..writeAsStringSync(content);
    }

    Future<(int, String, String)> report([List<String> args = const []]) async {
      final out = StringBuffer();
      final err = StringBuffer();
      final code = await runAssertionReport(
        args,
        out,
        err,
        workingDirectory: repo.path,
      );
      return (code, out.toString(), err.toString());
    }

    const aTest = '''
import 'package:test/test.dart';

void main() {
  test('one', () {
    expect(1, 1);
    final x = 2;
    expect(2, 2);
    final y = 3;
  });

  test('two', () {
    expect(3, 3);
  });

  test('four', () {
    expect(4, 4);
  });
}
''';

    const aTestChanged = '''
import 'package:test/test.dart';

void main() {
  test('one', () {
    expect(1, 10);
    final x = 2;
    final y = 3;
  });

  test('four', () {
    expect(4, 4);
    expect(9, 9);
  }, skip: true);
}
''';

    const bTest = '''
void main() {
  test('b', () {
    expect('b', 'b');
  });
}
''';

    final summary = RegExp(
      r'since develop \([0-9a-f]{7,}, uncommitted changes included\)',
    );

    setUp(() async {
      repo = Directory.systemTemp.createTempSync('assertion_report_');
      await git(['init', '-q', '-b', 'develop']);
      write('test/a_test.dart', aTest);
      write('test/b_test.dart', bTest);
      await git(['add', '.']);
      await git(['commit', '-q', '-m', 'base']);
      await git(['switch', '-q', '-c', 'feature']);
    });

    tearDown(() => repo.deleteSync(recursive: true));

    test('lists changed, removed and skipped items, not added ones', () async {
      write('test/a_test.dart', aTestChanged);
      await git(['commit', '-q', '-am', 'change']);
      final (code, out, _) = await report();
      expect(code, 0);
      expect(out, contains(summary));
      expect(out, startsWith('[assertions] 5 changed, removed or skipped'));
      expect(
        out,
        stringContainsInOrder([
          'changed assertion test/a_test.dart:5\n',
          '  -5:     expect(1, 1);\n',
          'removed assertion test/a_test.dart:7\n',
          'removed test case test/a_test.dart:11\n',
          'removed assertion test/a_test.dart:12\n',
          'skip added test case test/a_test.dart:13\n',
          '  +13:   }, skip: true);\n',
        ]),
      );
      expect(out, isNot(contains('expect(9, 9)')));
    });

    test('uncommitted changes are included', () async {
      write('test/b_test.dart', bTest.replaceFirst("'b', 'b'", "'b', 'c'"));
      final (code, out, _) = await report();
      expect(code, 0);
      expect(out, contains('changed assertion test/b_test.dart:3\n'));
    });

    test('a deleted file lists its ranges as removed', () async {
      await git(['rm', '-q', 'test/b_test.dart']);
      await git(['commit', '-q', '-m', 'delete']);
      final (_, out, _) = await report();
      expect(out, startsWith('[assertions] 2 changed, removed or skipped'));
      expect(
          out, contains('removed test case test/b_test.dart:2 (file deleted)'));
      expect(
          out, contains('removed assertion test/b_test.dart:3 (file deleted)'));
    });

    test('only additions, renames and comments report none', () async {
      write('test/b_test.dart', '$bTest\nvoid more() {\n  expect(1, 1);\n}\n');
      write('test/a_test.dart', '// header\n$aTest');
      await git(['mv', 'test/b_test.dart', 'test/c_test.dart']);
      await git(['add', '.']);
      await git(['commit', '-q', '-m', 'additions']);
      final (code, out, _) = await report();
      expect(code, 0);
      expect(out, startsWith('[assertions] None changed, removed or skipped'));
      expect(out, contains(summary));
    });

    test('develop and main compare nothing', () async {
      write('test/b_test.dart', '');
      await git(['switch', '-q', 'develop']);
      expect((await report()).$2,
          '[assertions] On develop: no feature branch to compare.\n');
      await git(['switch', '-q', '-c', 'main']);
      expect((await report()).$2,
          '[assertions] On main: no feature branch to compare.\n');
    });

    test('changes made on develop after the fork are not reported', () async {
      await git(['switch', '-q', 'develop']);
      write('test/b_test.dart', bTest.replaceFirst("'b', 'b'", "'b', 'x'"));
      await git(['commit', '-q', '-am', 'develop moves on']);
      await git(['switch', '-q', 'feature']);
      expect((await report()).$2, startsWith('[assertions] None changed'));
    });

    test('a detached HEAD is compared like a feature branch', () async {
      write('test/b_test.dart', bTest.replaceFirst("'b', 'b'", "'b', 'c'"));
      await git(['commit', '-q', '-am', 'change']);
      await git(['switch', '-q', '--detach']);
      expect(
        (await report()).$2,
        contains('changed assertion test/b_test.dart:3\n'),
      );
    });

    test('a repository without develop has no starting point', () async {
      await git(['branch', '-q', '-m', 'develop', 'trunk']);
      final (code, out, _) = await report();
      expect(code, 0);
      expect(
        out,
        '[assertions] No develop branch: cannot find the starting point.\n',
      );
    });

    test('a directory that is not a repository reports the git failure',
        () async {
      final plain = Directory.systemTemp.createTempSync('assertion_plain_');
      addTearDown(() => plain.deleteSync(recursive: true));
      final out = StringBuffer();
      final code = await runAssertionReport(
        [],
        out,
        StringBuffer(),
        workingDirectory: plain.path,
      );
      expect(code, 0);
      expect(out.toString(), startsWith('[assertions] git failed: '));
    });

    test('arguments are a usage error', () async {
      final (code, out, err) = await report(['--base', 'main']);
      expect(code, 2);
      expect(out, isEmpty);
      expect(err, contains('Usage: dart tool/assertion_report.dart'));
    });
  });
}
