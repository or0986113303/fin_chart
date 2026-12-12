// The release rule of 030 (research D3-D5, data-model.md): version numbers, the features of a
// release from the specification index, the proposal, its notes and the validation of a
// version. Pure functions; scripts/release.sh gathers the inputs with git and gh and calls the
// command line.
//
// Usage:
//   dart tool/release_plan.dart propose --index <specs/README.md> --added <file> --tags <file>
//       --repo-url <https://github.com/owner/repo> [--previous <tag> --previous-body <file>]
//       [--version X.Y.Z] [--out <dir>]
//     prints the proposal as JSON (exit 0) or "refused: <reason>: <detail>" (exit 4);
//     --out writes proposal.json, notes.md and proposal.env (key=value lines for the script)
//   dart tool/release_plan.dart validate --version X.Y.Z [--previous <tag>] [--tags <file>]
//     prints "ok: v<version>" (exit 0) or the refusal (exit 4)
//   --added: one specification directory per line (`NNN-slug` or `specs/NNN-slug`);
//   --tags: one existing tag per line (local and GitHub). Exit 2: usage; 1: unreadable input.
import 'dart:convert';
import 'dart:io';

/// The version a project starts from before its first release (`pubspec.yaml` `0.1.0+1`).
const ReleaseVersion startVersion = ReleaseVersion(0, 1, 0);

/// The build number before the first release.
const int startBuild = 1;

/// The words of the debug-signing notice every release's notes carry (research D5); the
/// release check looks for them.
const String apkNotice = 'signed with the Android debug key';

/// The notes of a release without a new feature or bug fix specification.
const String documentsOnlyLine =
    'No new feature or bug fix specification: documentation and development changes only.';

/// What a release brings (data-model.md ReleaseKind).
enum ReleaseKind { feature, fixesOrDocuments }

/// Why a version or a proposal is refused (data-model.md "Validation").
enum RefusalReason { form, notGreater, tagged, unindexed }

/// A refusal with its reason and detail; [line] is what the script prints.
class ReleaseRefusal implements Exception {
  const ReleaseRefusal(this.reason, this.detail);

  final RefusalReason reason;
  final String detail;

  String get line => 'refused: ${reason.name}: $detail';

  @override
  String toString() => line;
}

/// `MAJOR.MINOR.PATCH` of a release (data-model.md ReleaseVersion).
class ReleaseVersion implements Comparable<ReleaseVersion> {
  const ReleaseVersion(this.major, this.minor, this.patch);

  final int major;
  final int minor;
  final int patch;

  static final RegExp _form =
      RegExp(r'^v?(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$');

  /// `MAJOR.MINOR.PATCH` or `vMAJOR.MINOR.PATCH`, digits only, no leading zeros; else null.
  static ReleaseVersion? parse(String text) {
    final m = _form.firstMatch(text);
    if (m == null) return null;
    return ReleaseVersion(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  }

  String get text => '$major.$minor.$patch';
  String get tag => 'v$text';

  /// The version the rule gives after this one for a release of [kind].
  ReleaseVersion next(ReleaseKind kind) => switch (kind) {
        ReleaseKind.feature => ReleaseVersion(major, minor + 1, 0),
        ReleaseKind.fixesOrDocuments => ReleaseVersion(major, minor, patch + 1),
      };

  @override
  int compareTo(ReleaseVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    return patch.compareTo(other.patch);
  }

  bool operator >(ReleaseVersion other) => compareTo(other) > 0;

  @override
  bool operator ==(Object other) =>
      other is ReleaseVersion && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(major, minor, patch);

  @override
  String toString() => text;
}

/// One feature row of `specs/README.md`.
class IndexRow {
  const IndexRow(this.directory, this.link, this.content);

  /// `NNN-slug`.
  final String directory;

  /// The link target relative to `specs/`.
  final String link;

  /// The content column, Markdown kept.
  final String content;
}

final RegExp _row = RegExp(r'^\| \[([0-9]{3}-[a-z0-9-]+)\]\(([^)]+)\) \| ');

/// The numbered feature rows of a specification index, by directory, in file order.
Map<String, IndexRow> parseSpecIndex(String index) {
  final rows = <String, IndexRow>{};
  for (final line in const LineSplitter().convert(index)) {
    final m = _row.firstMatch(line);
    if (m == null || !line.endsWith(' |')) continue;
    final rest = line.substring(m.end, line.length - 2);
    final last = rest.lastIndexOf(' | ');
    if (last < 0) continue;
    rows[m[1]!] = IndexRow(m[1]!, m[2]!, rest.substring(0, last).trim());
  }
  return rows;
}

/// A feature or fix of a release (data-model.md ReleaseFeature).
class ReleaseFeature {
  const ReleaseFeature({
    required this.directory,
    required this.number,
    required this.content,
    required this.link,
  });

  /// `specs/NNN-slug`.
  final String directory;
  final String number;
  final String content;

  /// The link target relative to `specs/`.
  final String link;

  bool get isFix => content.startsWith('Bug fix:');

  /// `NNN-slug`.
  String get name => directory.substring('specs/'.length);

  Map<String, Object?> toJson() => {
        'directory': directory,
        'number': number,
        'content': content,
        'link': link,
        'isFix': isFix,
      };
}

/// The features of the [added] directories, in number order; a directory without an index
/// row is refused as `unindexed`.
List<ReleaseFeature> releaseFeatures(Iterable<String> added, String index) {
  final rows = parseSpecIndex(index);
  final features = <ReleaseFeature>[];
  final missing = <String>[];
  for (final raw in added) {
    final name = raw.trim().replaceFirst(RegExp(r'^specs/'), '');
    if (name.isEmpty) continue;
    final row = rows[name];
    if (row == null) {
      missing.add(name);
      continue;
    }
    features.add(ReleaseFeature(
      directory: 'specs/$name',
      number: name.substring(0, 3),
      content: row.content,
      link: row.link,
    ));
  }
  if (missing.isNotEmpty) {
    missing.sort();
    throw ReleaseRefusal(RefusalReason.unindexed, missing.join(', '));
  }
  features.sort((a, b) => a.name.compareTo(b.name));
  return features;
}

/// `feature` when at least one feature is not a bug fix.
ReleaseKind releaseKind(List<ReleaseFeature> features) =>
    features.any((f) => !f.isFix)
        ? ReleaseKind.feature
        : ReleaseKind.fixesOrDocuments;

/// The refusal of [requested] after [previous] (the start version when null) with the
/// existing [tags], or null when it is accepted.
ReleaseRefusal? validateRelease(String requested,
    {ReleaseVersion? previous, Set<String> tags = const {}}) {
  final version = ReleaseVersion.parse(requested);
  if (version == null) {
    return ReleaseRefusal(RefusalReason.form,
        '"$requested" is not MAJOR.MINOR.PATCH (digits, no leading zeros)');
  }
  final base = previous ?? startVersion;
  if (!(version > base)) {
    return ReleaseRefusal(RefusalReason.notGreater,
        '${version.text} is not greater than ${base.text}');
  }
  if (tags.contains(version.tag)) {
    return ReleaseRefusal(RefusalReason.tagged, version.tag);
  }
  return null;
}

/// The hidden last line of a release body holding its build number (research D7).
String buildLine(int build) => '<!-- fin_chart-release build=$build -->';

final RegExp _buildLine = RegExp(r'<!-- fin_chart-release build=([0-9]+) -->');

/// The build number of a release body, or null.
int? buildFromBody(String body) {
  final m = _buildLine.firstMatch(body);
  return m == null ? null : int.parse(m[1]!);
}

/// The release title.
String releaseTitle(ReleaseVersion version) => 'fin_chart ${version.tag}';

/// The name of the release's one asset.
String assetNameOf(ReleaseVersion version) =>
    'fin_chart-${version.tag}-debug-signed.apk';

/// The release notes of research D5.
String releaseNotes({
  required ReleaseVersion version,
  required int build,
  required List<ReleaseFeature> features,
  required String repoUrl,
}) {
  final b = StringBuffer()
    ..writeln('Version ${version.text} (build $build).')
    ..writeln();
  void section(String heading, Iterable<ReleaseFeature> list) {
    if (list.isEmpty) return;
    b
      ..writeln('## $heading')
      ..writeln();
    for (final f in list) {
      b.writeln('- [${f.name}]($repoUrl/blob/${version.tag}/specs/${f.link}): '
          '${f.content}');
    }
    b.writeln();
  }

  if (features.isEmpty) {
    b
      ..writeln(documentsOnlyLine)
      ..writeln();
  }
  section('Features', features.where((f) => !f.isFix));
  section('Bug fixes', features.where((f) => f.isFix));
  b
    ..writeln('## Android APK')
    ..writeln()
    ..writeln(
        '`${assetNameOf(version)}` is $apkNotice: it is for trying the app '
        'only, and a later switch to a release key will require uninstalling it '
        'first.')
    ..writeln()
    ..writeln(buildLine(build));
  return b.toString();
}

/// The proposal of a release (data-model.md ReleaseProposal).
class ReleaseProposal {
  const ReleaseProposal({
    required this.previous,
    required this.previousBuild,
    required this.kind,
    required this.version,
    required this.build,
    required this.features,
    required this.notes,
  });

  final ReleaseVersion? previous;
  final int previousBuild;
  final ReleaseKind kind;
  final ReleaseVersion version;
  final int build;
  final List<ReleaseFeature> features;
  final String notes;

  String get title => releaseTitle(version);
  String get assetName => assetNameOf(version);

  Map<String, Object?> toJson() => {
        'previous': previous?.text,
        'previousBuild': previousBuild,
        'kind': kind.name,
        'version': version.text,
        'tag': version.tag,
        'build': build,
        'title': title,
        'assetName': assetName,
        'features': [for (final f in features) f.toJson()],
        'notes': notes,
      };

  /// `key=value` lines for scripts/release.sh.
  String toEnv() => [
        'version=${version.text}',
        'tag=${version.tag}',
        'build=$build',
        'kind=${kind.name}',
        'previous=${previous?.text ?? ''}',
        'asset=$assetName',
        'title=$title',
      ].map((l) => '$l\n').join();
}

/// The proposal of a release after [previous] (null: the first release) whose body is
/// [previousBody], with the [added] specification directories; [requested] is the owner's
/// version. Throws [ReleaseRefusal], or [StateError] when the previous body has no build line.
ReleaseProposal proposeRelease({
  ReleaseVersion? previous,
  String? previousBody,
  Set<String> tags = const {},
  required Iterable<String> added,
  required String index,
  required String repoUrl,
  String? requested,
}) {
  final features = releaseFeatures(added, index);
  final kind = releaseKind(features);
  var previousBuild = startBuild;
  if (previous != null) {
    final build = buildFromBody(previousBody ?? '');
    if (build == null) {
      throw StateError('the release ${previous.tag} has no build line '
          '(${buildLine(0).replaceFirst('0', 'N')})');
    }
    previousBuild = build;
  }
  final version = requested ?? (previous ?? startVersion).next(kind).text;
  final refusal = validateRelease(version, previous: previous, tags: tags);
  if (refusal != null) throw refusal;
  final parsed = ReleaseVersion.parse(version)!;
  final build = previousBuild + 1;
  return ReleaseProposal(
    previous: previous,
    previousBuild: previousBuild,
    kind: kind,
    version: parsed,
    build: build,
    features: features,
    notes: releaseNotes(
        version: parsed, build: build, features: features, repoUrl: repoUrl),
  );
}

/// The value after [name] in [args], or null.
String? _option(List<String> args, String name) {
  final i = args.indexOf(name);
  return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
}

Set<String> _lines(String? path) => path == null
    ? <String>{}
    : {
        for (final l in File(path).readAsLinesSync())
          if (l.trim().isNotEmpty) l.trim(),
      };

const String _usage =
    'Usage: dart tool/release_plan.dart propose --index <file> --added <file> '
    '--tags <file> --repo-url <url> [--previous <tag> --previous-body <file>] '
    '[--version X.Y.Z] [--out <dir>] | validate --version X.Y.Z [--previous <tag>] '
    '[--tags <file>]';

/// The command line; returns the exit code.
int runReleasePlan(List<String> args, StringSink out, StringSink err) {
  final mode = args.isEmpty ? '' : args.first;
  if (mode != 'propose' && mode != 'validate') {
    err.writeln(_usage);
    return 2;
  }
  final required = mode == 'propose'
      ? ['--index', '--added', '--tags', '--repo-url']
      : ['--version'];
  final absent = [
    for (final n in required)
      if (_option(args, n) == null) n
  ];
  final previousText = _option(args, '--previous');
  final previous =
      previousText == null ? null : ReleaseVersion.parse(previousText);
  if (absent.isNotEmpty || (previousText != null && previous == null)) {
    err.writeln(absent.isNotEmpty
        ? 'release_plan: missing ${absent.join(', ')}'
        : 'release_plan: --previous $previousText is not a version tag');
    err.writeln(_usage);
    return 2;
  }
  try {
    final tags = _lines(_option(args, '--tags'));
    if (mode == 'validate') {
      final refusal = validateRelease(_option(args, '--version')!,
          previous: previous, tags: tags);
      if (refusal != null) {
        out.writeln(refusal.line);
        return 4;
      }
      out.writeln(
          'ok: ${ReleaseVersion.parse(_option(args, '--version')!)!.tag}');
      return 0;
    }
    final bodyPath = _option(args, '--previous-body');
    final proposal = proposeRelease(
      previous: previous,
      previousBody: bodyPath == null ? null : File(bodyPath).readAsStringSync(),
      tags: tags,
      added: _lines(_option(args, '--added')),
      index: File(_option(args, '--index')!).readAsStringSync(),
      repoUrl: _option(args, '--repo-url')!,
      requested: _option(args, '--version'),
    );
    final json = jsonEncode(proposal.toJson());
    final dir = _option(args, '--out');
    if (dir != null) {
      Directory(dir).createSync(recursive: true);
      File('$dir/proposal.json').writeAsStringSync('$json\n');
      File('$dir/notes.md').writeAsStringSync(proposal.notes);
      File('$dir/proposal.env').writeAsStringSync(proposal.toEnv());
    }
    out.writeln(json);
    return 0;
  } on ReleaseRefusal catch (r) {
    out.writeln(r.line);
    return 4;
  } on StateError catch (e) {
    err.writeln('release_plan: ${e.message}');
    return 1;
  } on FileSystemException catch (e) {
    err.writeln('release_plan: ${e.message}: ${e.path}');
    return 1;
  }
}

void main(List<String> args) {
  exitCode = runReleasePlan(args, stdout, stderr);
}
