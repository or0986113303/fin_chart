// The release rule, proposal, notes and validation of 030 (research D3-D5, data-model.md
// ReleaseVersion / ReleaseFeature / ReleaseProposal / Validation) and the command line that
// scripts/release.sh calls.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/release_plan.dart';

const repoUrl = 'https://github.com/owner/fin_chart';

/// A specification index in the layout of specs/README.md.
const index = '''
# Specifications and Design Documents

## Project-wide

| Document | Content | Status |
| --- | --- | --- |
| [architecture.md](architecture.md) | Overall architecture | Describes `develop` |

## Features

| Feature | Content | Status |
| --- | --- | --- |
| [001-spec-kit-integration](001-spec-kit-integration/design.md) | Spec Kit adoption (legacy format) | Implemented |
| [002-english-source-text](002-english-source-text/spec.md) | English comments in `lib/` | Implemented |
| [015-fix-web-day-opens](015-fix-web-day-opens/spec.md) | Bug fix: day opens on the web | Implemented |
| [020-github-ci-checks](020-github-ci-checks/spec.md) | Check items (`local | ci`) and protection | Implemented |

## Legacy (before Spec Kit)

| Document | Content | Status |
| --- | --- | --- |
| [legacy/pane-order.md](legacy/pane-order.md) | Vertical order | Implemented |
''';

ReleaseVersion v(String text) => ReleaseVersion.parse(text)!;

void main() {
  group('ReleaseVersion', () {
    test('parses MAJOR.MINOR.PATCH with and without v', () {
      expect(ReleaseVersion.parse('0.2.0'), const ReleaseVersion(0, 2, 0));
      expect(ReleaseVersion.parse('v1.10.3'), const ReleaseVersion(1, 10, 3));
    });

    test('refuses leading zeros, other forms, pre-releases and metadata', () {
      for (final text in [
        '',
        '0.2',
        '0.2.0.1',
        '00.2.0',
        '0.02.0',
        '0.2.01',
        'V0.2.0',
        'vv0.2.0',
        '0.2.0-beta',
        '0.2.0+2',
        ' 0.2.0',
        '0.2.x',
      ]) {
        expect(ReleaseVersion.parse(text), isNull, reason: text);
      }
    });

    test('tag and text', () {
      expect(v('0.2.0').tag, 'v0.2.0');
      expect(v('v0.2.0').text, '0.2.0');
    });

    test('orders by major, minor, patch', () {
      expect(v('0.10.0').compareTo(v('0.9.9')), greaterThan(0));
      expect(v('1.0.0').compareTo(v('0.99.99')), greaterThan(0));
      expect(v('0.2.1').compareTo(v('0.2.0')), greaterThan(0));
      expect(v('0.2.0').compareTo(v('0.2.0')), 0);
      expect(v('0.2.0') > v('0.1.9'), isTrue);
    });

    test('next: a feature raises MINOR and resets PATCH, fixes raise PATCH',
        () {
      expect(v('0.2.3').next(ReleaseKind.feature), v('0.3.0'));
      expect(v('0.2.3').next(ReleaseKind.fixesOrDocuments), v('0.2.4'));
      expect(startVersion.next(ReleaseKind.feature), v('0.2.0'));
    });
  });

  group('features and kind', () {
    test('index rows give number, content and link; legacy rows are ignored',
        () {
      final rows = parseSpecIndex(index);
      expect(rows.keys, [
        '001-spec-kit-integration',
        '002-english-source-text',
        '015-fix-web-day-opens',
        '020-github-ci-checks',
      ]);
      expect(rows['001-spec-kit-integration']!.link,
          '001-spec-kit-integration/design.md');
      expect(rows['020-github-ci-checks']!.content,
          'Check items (`local | ci`) and protection');
    });

    test('features of the added directories, in number order', () {
      final features = releaseFeatures(
          ['specs/015-fix-web-day-opens', '001-spec-kit-integration'], index);
      expect(features.map((f) => f.number), ['001', '015']);
      final first = features.first;
      expect(first.directory, 'specs/001-spec-kit-integration');
      expect(first.content, 'Spec Kit adoption (legacy format)');
      expect(first.link, '001-spec-kit-integration/design.md');
      expect(first.isFix, isFalse);
      expect(features.last.isFix, isTrue);
    });

    test('a release with a feature is a feature release', () {
      expect(
          releaseKind(releaseFeatures(
              ['015-fix-web-day-opens', '002-english-source-text'], index)),
          ReleaseKind.feature);
    });

    test('bug fixes only, or no directory, is fixesOrDocuments', () {
      expect(releaseKind(releaseFeatures(['015-fix-web-day-opens'], index)),
          ReleaseKind.fixesOrDocuments);
      expect(releaseKind(releaseFeatures([], index)),
          ReleaseKind.fixesOrDocuments);
    });

    test('a directory without an index row is refused as unindexed', () {
      expect(
        () => releaseFeatures(
            ['031-new-thing', '002-english-source-text'], index),
        throwsA(isA<ReleaseRefusal>()
            .having((r) => r.reason, 'reason', RefusalReason.unindexed)
            .having(
                (r) => r.line, 'line', 'refused: unindexed: 031-new-thing')),
      );
    });
  });

  group('proposal and validation', () {
    test('the first release starts from 0.1.0 and build 1', () {
      final p = proposeRelease(
        added: ['001-spec-kit-integration', '015-fix-web-day-opens'],
        index: index,
        repoUrl: repoUrl,
      );
      expect(p.previous, isNull);
      expect(p.previousBuild, 1);
      expect(p.kind, ReleaseKind.feature);
      expect(p.version, v('0.2.0'));
      expect(p.build, 2);
      expect(p.assetName, 'fin_chart-v0.2.0-debug-signed.apk');
      expect(p.title, 'fin_chart v0.2.0');
      expect(p.features, hasLength(2));
    });

    test('a later release reads the previous build from its body', () {
      final p = proposeRelease(
        previous: v('v0.2.0'),
        previousBody: releaseNotes(
            version: v('0.2.0'), build: 2, features: [], repoUrl: repoUrl),
        tags: {'v0.2.0'},
        added: ['015-fix-web-day-opens'],
        index: index,
        repoUrl: repoUrl,
      );
      expect(p.previousBuild, 2);
      expect(p.kind, ReleaseKind.fixesOrDocuments);
      expect(p.version, v('0.2.1'));
      expect(p.build, 3);
      expect(p.assetName, 'fin_chart-v0.2.1-debug-signed.apk');
    });

    test('a previous release without a build line is an error, not a guess',
        () {
      expect(
        () => proposeRelease(
          previous: v('0.2.0'),
          previousBody: 'notes without the line',
          added: const [],
          index: index,
          repoUrl: repoUrl,
        ),
        throwsStateError,
      );
    });

    test('the build line is read back from a release body', () {
      expect(buildFromBody('text\n${buildLine(7)}\n'), 7);
      expect(buildFromBody('<!-- fin_chart-release build=12 -->'), 12);
      expect(buildFromBody('no line'), isNull);
      expect(buildFromBody('<!-- fin_chart-release build=x -->'), isNull);
    });

    test("the owner's version is accepted when greater and not tagged", () {
      final p = proposeRelease(
        previous: v('0.2.0'),
        previousBody: buildLine(2),
        tags: {'v0.2.0'},
        added: const [],
        index: index,
        repoUrl: repoUrl,
        requested: '1.0.0',
      );
      expect(p.version, v('1.0.0'));
      expect(p.build, 3);
    });

    test('validation reasons: form, notGreater, tagged', () {
      RefusalReason? reason(String requested,
              {ReleaseVersion? previous, Set<String> tags = const {}}) =>
          validateRelease(requested, previous: previous, tags: tags)?.reason;
      expect(reason('0.3'), RefusalReason.form);
      expect(reason('0.3.0-rc1'), RefusalReason.form);
      expect(reason('0.1.0'), RefusalReason.notGreater);
      expect(reason('0.0.9'), RefusalReason.notGreater);
      expect(reason('0.2.0', previous: v('0.2.0')), RefusalReason.notGreater);
      expect(reason('0.1.5', previous: v('0.2.0')), RefusalReason.notGreater);
      expect(reason('0.3.0', previous: v('0.2.0'), tags: {'v0.3.0'}),
          RefusalReason.tagged);
      expect(reason('0.3.0', previous: v('0.2.0')), isNull);
      expect(reason('v0.2.0'), isNull);
    });

    test('a refused version stops the proposal with its line', () {
      expect(
        () => proposeRelease(
          added: const [],
          index: index,
          repoUrl: repoUrl,
          tags: {'v0.1.1'},
        ),
        throwsA(isA<ReleaseRefusal>()
            .having((r) => r.line, 'line', 'refused: tagged: v0.1.1')),
      );
    });

    test('an unindexed directory refuses before the version', () {
      expect(
        () => proposeRelease(
          added: ['031-new-thing'],
          index: index,
          repoUrl: repoUrl,
          requested: 'bad',
        ),
        throwsA(isA<ReleaseRefusal>()
            .having((r) => r.reason, 'reason', RefusalReason.unindexed)),
      );
    });
  });

  group('notes (research D5)', () {
    test(
        'features and bug fixes with links at the tag, the APK notice and '
        'the build line', () {
      final notes = releaseNotes(
        version: v('0.2.0'),
        build: 2,
        features: releaseFeatures([
          '001-spec-kit-integration',
          '015-fix-web-day-opens',
          '002-english-source-text'
        ], index),
        repoUrl: repoUrl,
      );
      expect(
        notes,
        'Version 0.2.0 (build 2).\n'
        '\n'
        '## Features\n'
        '\n'
        '- [001-spec-kit-integration]($repoUrl/blob/v0.2.0/specs/001-spec-kit-integration/design.md): '
        'Spec Kit adoption (legacy format)\n'
        '- [002-english-source-text]($repoUrl/blob/v0.2.0/specs/002-english-source-text/spec.md): '
        'English comments in `lib/`\n'
        '\n'
        '## Bug fixes\n'
        '\n'
        '- [015-fix-web-day-opens]($repoUrl/blob/v0.2.0/specs/015-fix-web-day-opens/spec.md): '
        'Bug fix: day opens on the web\n'
        '\n'
        '## Android APK\n'
        '\n'
        '`fin_chart-v0.2.0-debug-signed.apk` is $apkNotice: it is for trying the app only, '
        'and a later switch to a release key will require uninstalling it first.\n'
        '\n'
        '<!-- fin_chart-release build=2 -->\n',
      );
    });

    test(
        'no Bug fixes heading without fixes, no Features heading without '
        'features', () {
      final features = releaseNotes(
        version: v('0.3.0'),
        build: 3,
        features: releaseFeatures(['002-english-source-text'], index),
        repoUrl: repoUrl,
      );
      expect(features, contains('## Features'));
      expect(features, isNot(contains('## Bug fixes')));
      final fixes = releaseNotes(
        version: v('0.3.1'),
        build: 4,
        features: releaseFeatures(['015-fix-web-day-opens'], index),
        repoUrl: repoUrl,
      );
      expect(fixes, isNot(contains('## Features')));
      expect(fixes, contains('## Bug fixes'));
    });

    test('documents only say so', () {
      final notes = releaseNotes(
          version: v('0.3.1'), build: 4, features: [], repoUrl: repoUrl);
      expect(notes, contains(documentsOnlyLine));
      expect(notes, isNot(contains('## Features')));
      expect(notes, contains(apkNotice));
      expect(buildFromBody(notes), 4);
    });
  });

  group('command line', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('release_plan_'));
    tearDown(() => dir.deleteSync(recursive: true));

    String file(String name, String content) {
      final f = File('${dir.path}/$name')..writeAsStringSync(content);
      return f.path;
    }

    Future<(int, String, String)> run(List<String> args) async {
      final out = StringBuffer();
      final err = StringBuffer();
      final code = runReleasePlan(args, out, err);
      return (code, out.toString(), err.toString());
    }

    List<String> propose({
      String added = '001-spec-kit-integration\n015-fix-web-day-opens\n',
      String tags = '',
      List<String> extra = const [],
    }) =>
        [
          'propose',
          '--index',
          file('README.md', index),
          '--added',
          file('added.txt', added),
          '--tags',
          file('tags.txt', tags),
          '--repo-url',
          repoUrl,
          '--out',
          '${dir.path}/out',
          ...extra,
        ];

    test('propose prints the proposal as JSON and writes its files', () async {
      final (code, out, err) = await run(propose());
      expect(code, 0, reason: err);
      final json = jsonDecode(out) as Map<String, dynamic>;
      expect(json['previous'], isNull);
      expect(json['previousBuild'], 1);
      expect(json['kind'], 'feature');
      expect(json['version'], '0.2.0');
      expect(json['tag'], 'v0.2.0');
      expect(json['build'], 2);
      expect(json['title'], 'fin_chart v0.2.0');
      expect(json['assetName'], 'fin_chart-v0.2.0-debug-signed.apk');
      final features = json['features'] as List<dynamic>;
      expect(features, hasLength(2));
      expect((features.last as Map<String, dynamic>)['isFix'], isTrue);
      expect(File('${dir.path}/out/notes.md').readAsStringSync(),
          json['notes'] as String);
      expect(File('${dir.path}/out/proposal.json').readAsStringSync().trim(),
          out.trim());
      expect(
        File('${dir.path}/out/proposal.env').readAsLinesSync(),
        [
          'version=0.2.0',
          'tag=v0.2.0',
          'build=2',
          'kind=feature',
          'previous=',
          'asset=fin_chart-v0.2.0-debug-signed.apk',
          'title=fin_chart v0.2.0',
        ],
      );
    });

    test('previous release and the owner version', () async {
      final (code, out, err) = await run(propose(
        added: '\n',
        tags: 'v0.2.0\n',
        extra: [
          '--previous',
          'v0.2.0',
          '--previous-body',
          file('body.md', buildLine(2)),
          '--version',
          '0.2.5',
        ],
      ));
      expect(code, 0, reason: err);
      final json = jsonDecode(out) as Map<String, dynamic>;
      expect(json['previous'], '0.2.0');
      expect(json['kind'], 'fixesOrDocuments');
      expect(json['version'], '0.2.5');
      expect(json['build'], 3);
    });

    test('a refusal prints its line and exits 4', () async {
      final (code, out, _) = await run(propose(extra: ['--version', '0.1.0']));
      expect(code, 4);
      expect(
          out.trim(), 'refused: notGreater: 0.1.0 is not greater than 0.1.0');
      expect(Directory('${dir.path}/out').existsSync(), isFalse);
    });

    test('missing options, unknown modes and bad previous bodies exit 2 or 1',
        () async {
      expect((await run(['propose'])).$1, 2);
      expect((await run(['other'])).$1, 2);
      expect((await run([])).$1, 2);
      final (code, _, err) = await run(propose(extra: [
        '--previous',
        'v0.2.0',
        '--previous-body',
        file('body.md', 'nothing'),
      ]));
      expect(code, 1);
      expect(err, contains('build'));
    });

    test('the validate mode checks one version alone', () async {
      final tags = file('tags.txt', 'v0.3.0\n');
      expect(
          (await run([
            'validate',
            '--version',
            '0.3.0',
            '--previous',
            'v0.2.0',
            '--tags',
            tags
          ]))
              .$2
              .trim(),
          'refused: tagged: v0.3.0');
      final (code, out, _) = await run([
        'validate',
        '--version',
        '0.4.0',
        '--previous',
        'v0.2.0',
        '--tags',
        tags
      ]);
      expect(code, 0);
      expect(out.trim(), 'ok: v0.4.0');
    });
  });
}
