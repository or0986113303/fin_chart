// Reports package version changes between the committed pubspec.lock (HEAD)
// and the one in the working tree, and whether pubspec.yaml changed with it,
// so a lock change that no dependency change explains is seen before a commit.
//
// The report is information for review: the exit code is 0 for every outcome
// and 2 only for a usage error.
//
// Usage: dart tool/lock_report.dart (no arguments)
//
// Design: specs/006-reply-language-guards/research.md (Decision 8),
// data-model.md ("Lock file report") and contracts/guardrails.md.
import 'dart:convert';
import 'dart:io';

/// One package whose locked version differs: added (`before == null`),
/// removed (`after == null`) or changed.
final class LockChange {
  const LockChange(this.name, {this.before, this.after});

  final String name;
  final String? before;
  final String? after;

  @override
  bool operator ==(Object other) =>
      other is LockChange &&
      other.name == name &&
      other.before == before &&
      other.after == after;

  @override
  int get hashCode => Object.hash(name, before, after);

  @override
  String toString() => 'LockChange($name, $before -> $after)';
}

final RegExp _packageLine = RegExp(r'^  ([A-Za-z0-9_.-]+):\s*$');
final RegExp _versionLine = RegExp(r'^    version: "?([^"\s]+)"?\s*$');

/// `name → version` of the `packages:` section of [lockContent]; an empty map
/// when the content has no such section.
Map<String, String> lockVersions(String lockContent) {
  final versions = <String, String>{};
  var inPackages = false;
  String? current;
  for (final line in const LineSplitter().convert(lockContent)) {
    if (line.isEmpty || line.startsWith('#')) continue;
    if (!line.startsWith(' ')) {
      // A top-level key starts or ends the packages section.
      inPackages = line.trimRight() == 'packages:';
      current = null;
      continue;
    }
    if (!inPackages) continue;
    final package = _packageLine.firstMatch(line);
    if (package != null) {
      current = package.group(1);
      continue;
    }
    final version = _versionLine.firstMatch(line);
    if (version != null && current != null) {
      versions[current] = version.group(1)!;
    }
  }
  return versions;
}

/// The packages whose versions differ between [before] and [after], sorted
/// by name; equal versions are omitted.
List<LockChange> lockChanges(
  Map<String, String> before,
  Map<String, String> after,
) {
  final names = {...before.keys, ...after.keys}.toList()..sort();
  return [
    for (final name in names)
      if (before[name] != after[name])
        LockChange(name, before: before[name], after: after[name]),
  ];
}

/// The report lines for [changes] (contract "Lock file report").
String _formatChanges(String heading, List<LockChange> changes) {
  final count =
      changes.length == 1 ? '1 package' : '${changes.length} packages';
  final buffer = StringBuffer('[lock] $heading: $count\n');
  for (final change in changes) {
    final line = switch ((change.before, change.after)) {
      (null, final String after) => '+ ${change.name} $after',
      (final String before, null) => '- ${change.name} $before',
      (final before, final after) => '~ ${change.name} $before -> $after',
    };
    buffer.writeln('  $line');
  }
  return buffer.toString();
}

const String _usage = 'Usage: dart tool/lock_report.dart (no arguments)';
const String _noHead =
    '[lock] Not a git repository or no HEAD; nothing to compare.\n';

/// Runs the command line interface in [workingDirectory]; returns the exit
/// code.
Future<int> runLockReport(
  List<String> args,
  StringSink out,
  StringSink err, {
  String? workingDirectory,
}) async {
  if (args.isNotEmpty) {
    err.writeln(_usage);
    return 2;
  }
  String report;
  try {
    report = await _report(workingDirectory ?? Directory.current.path);
  } on ProcessException {
    report = _noHead;
  }
  out.write(report);
  return 0;
}

Future<String> _report(String directory) async {
  Future<ProcessResult> git(List<String> args, String dir) => Process.run(
        'git',
        args,
        workingDirectory: dir,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
      );

  final top = await git(['rev-parse', '--show-toplevel'], directory);
  if (top.exitCode != 0) return _noHead;
  final root = (top.stdout as String).trim();
  final head = await git(['rev-parse', '--verify', '--quiet', 'HEAD'], root);
  if (head.exitCode != 0) return _noHead;

  final committed = await git(['show', 'HEAD:pubspec.lock'], root);
  final before = committed.exitCode == 0 ? committed.stdout as String : '';
  final lockFile = File('$root/pubspec.lock');
  final after = lockFile.existsSync() ? lockFile.readAsStringSync() : '';
  if (before == after) return '[lock] No pubspec.lock change since HEAD.\n';

  final changes = lockChanges(lockVersions(before), lockVersions(after));
  if (changes.isEmpty) {
    return '[lock] pubspec.lock changed, but no package version changed.\n';
  }
  final pubspec =
      await git(['diff', '--quiet', 'HEAD', '--', 'pubspec.yaml'], root);
  return pubspec.exitCode == 0
      ? _formatChanges(
          'pubspec.lock changed WITHOUT a pubspec.yaml change: review before '
          'committing',
          changes,
        )
      : _formatChanges(
          'pubspec.lock changed with pubspec.yaml (expected)', changes);
}

Future<void> main(List<String> args) async {
  exitCode = await runLockReport(args, stdout, stderr);
}
