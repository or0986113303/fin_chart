// Judges the checks GitHub shows for a pushed head (020 research D14, contract V2–V3):
// every required context present, the time GitHub took to show the ci/* results
// (SC-001) and the local/* reports (SC-006), and whether GitHub calls the pull
// request blocked exactly when a required check is not green (SC-005).
// scripts/verify_pr_checks.sh fetches the answers with gh and calls this tool.
//
// Usage:
//   dart tool/verify_checks.dart pr <gh pr list JSON file>
//       prints "number<TAB>base<TAB>head sha<TAB>mergeStateStatus<TAB>draft (yes/no)"
//       of the first pull request, or nothing
//   dart tool/verify_checks.dart head --sha <sha> --required <file> --push-time <epoch>
//       --status <combined status JSON file> --check-runs <check runs JSON file>
//       --current yes|no --merge-state <state> --draft yes|no --protected yes|no
//       prints "sha<TAB>state<TAB>missing<TAB>ci minutes<TAB>local seconds<TAB>blocked ok"
//       (state pass | fail | pending; "-" for an empty field)
import 'dart:convert';
import 'dart:io';

/// The longest time from the push to the last ci/* result (SC-001).
const int ciMinutesBudget = 15;

/// The longest time from the push to the last local/* report (SC-006).
const int localSecondsBudget = 60;

/// Check run conclusions that branch protection counts as passed.
const Set<String> _greenConclusions = {'success', 'skipped', 'neutral'};

/// `mergeStateStatus` values of a pull request that can be merged.
const Set<String> _mergeableStates = {'CLEAN', 'UNSTABLE', 'HAS_HOOKS'};

/// What GitHub shows for one pushed head.
class HeadInput {
  const HeadInput({
    required this.requiredContexts,
    required this.pushTime,
    required this.statuses,
    required this.checkRuns,
    required this.isCurrentHead,
    required this.mergeState,
    required this.isDraft,
    required this.isProtected,
  });

  /// The required contexts of the base branch (`scripts/check_items.sh --required`).
  final List<String> requiredContexts;

  /// When the head was pushed (written by the reporter).
  final DateTime pushTime;

  /// The commit statuses (`context`, `state`, `created_at`): the local/* reports.
  final List<Map<String, Object?>> statuses;

  /// The check runs (`name`, `status`, `conclusion`, `completed_at`): the ci/* checks.
  final List<Map<String, Object?>> checkRuns;

  /// Whether the head is the pull request's current head (only then does
  /// `mergeStateStatus` describe it).
  final bool isCurrentHead;

  /// The pull request's `mergeStateStatus`.
  final String mergeState;

  /// Whether the pull request is a draft (GitHub does not judge mergeability).
  final bool isDraft;

  /// Whether the base branch is protected.
  final bool isProtected;
}

/// The judgement of one head (data-model.md "Verification record").
class Verdict {
  const Verdict(this.state, this.missing, this.ciMinutes, this.localSeconds,
      this.blockedOk);

  /// `pass`, `fail` or `pending` (a ci/* check still running).
  final String state;

  /// Required contexts GitHub does not show.
  final List<String> missing;

  /// Whole minutes from the push to the last ci/* completion, or null.
  final int? ciMinutes;

  /// Seconds from the push to the last local/* report, or null.
  final int? localSeconds;

  /// `yes`, `no`, `not protected` or `n/a (<reason>)`.
  final String blockedOk;

  /// The tab-separated line the verifier logs.
  String toTsv(String sha) => [
        sha,
        state,
        missing.isEmpty ? '-' : missing.join(','),
        ciMinutes?.toString() ?? '-',
        localSeconds?.toString() ?? '-',
        blockedOk,
      ].join('\t');
}

DateTime? _time(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toUtc() : null;

/// Judges one head.
Verdict verifyHead(HeadInput input) {
  final ciRuns = [
    for (final run in input.checkRuns)
      if ((run['name'] as String? ?? '').startsWith('ci/')) run,
  ];
  if (ciRuns.any((run) => run['status'] != 'completed')) {
    return const Verdict('pending', [], null, null, 'n/a (running)');
  }
  final localStatuses = [
    for (final s in input.statuses)
      if ((s['context'] as String? ?? '').startsWith('local/')) s,
  ];

  // The newest result per name: GitHub keeps every run and status.
  final runByName = <String, Map<String, Object?>>{};
  for (final run in ciRuns) {
    final name = run['name'] as String;
    final known = _time(runByName[name]?['completed_at']);
    final completed = _time(run['completed_at']);
    if (known == null || (completed != null && completed.isAfter(known))) {
      runByName[name] = run;
    }
  }
  final statusByContext = <String, Map<String, Object?>>{};
  for (final s in localStatuses) {
    final context = s['context'] as String;
    final known = _time(statusByContext[context]?['created_at']);
    final created = _time(s['created_at']);
    if (known == null || (created != null && created.isAfter(known))) {
      statusByContext[context] = s;
    }
  }

  final missing = <String>[];
  var allGreen = true;
  for (final context in input.requiredContexts) {
    if (context.startsWith('ci/')) {
      final run = runByName[context];
      if (run == null) {
        missing.add(context);
        allGreen = false;
      } else if (!_greenConclusions.contains(run['conclusion'])) {
        allGreen = false;
      }
    } else {
      final s = statusByContext[context];
      if (s == null) {
        missing.add(context);
        allGreen = false;
      } else if (s['state'] != 'success') {
        allGreen = false;
      }
    }
  }

  int? ciMinutes;
  final lastCi = [
    for (final run in ciRuns) _time(run['completed_at']),
  ]
      .whereType<DateTime>()
      .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
  if (lastCi != null) {
    ciMinutes = lastCi.difference(input.pushTime).inMinutes;
  }
  int? localSeconds;
  final lastLocal = [
    for (final s in localStatuses) _time(s['created_at']),
  ]
      .whereType<DateTime>()
      .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
  if (lastLocal != null) {
    localSeconds = lastLocal.difference(input.pushTime).inSeconds;
  }

  final String blockedOk;
  if (!input.isProtected) {
    blockedOk = 'not protected';
  } else if (!input.isCurrentHead) {
    blockedOk = 'n/a (not the head)';
  } else if (input.isDraft) {
    blockedOk = 'n/a (draft)';
  } else if (input.mergeState == 'BLOCKED') {
    blockedOk = allGreen ? 'no' : 'yes';
  } else if (_mergeableStates.contains(input.mergeState)) {
    blockedOk = allGreen ? 'yes' : 'no';
  } else {
    blockedOk = 'n/a (${input.mergeState})';
  }

  final failed = missing.isNotEmpty ||
      (ciMinutes != null && ciMinutes > ciMinutesBudget) ||
      (localSeconds != null && localSeconds > localSecondsBudget) ||
      blockedOk == 'no';
  return Verdict(
      failed ? 'fail' : 'pass', missing, ciMinutes, localSeconds, blockedOk);
}

/// The first pull request of a `gh pr list --json
/// number,baseRefName,headRefOid,mergeStateStatus,isDraft` answer, tab-separated,
/// or an empty string.
String parsePullRequest(String json) {
  final list = jsonDecode(json) as List<dynamic>;
  if (list.isEmpty) return '';
  final pr = list.first as Map<String, dynamic>;
  return [
    pr['number'].toString(),
    pr['baseRefName'] as String,
    pr['headRefOid'] as String,
    pr['mergeStateStatus'] as String? ?? 'UNKNOWN',
    (pr['isDraft'] as bool? ?? false) ? 'yes' : 'no',
  ].join('\t');
}

/// The statuses of a combined status answer (`repos/<r>/commits/<sha>/status`).
List<Map<String, Object?>> readStatuses(String json) => [
      for (final s in (jsonDecode(json) as Map<String, dynamic>)['statuses']
          as List<dynamic>)
        (s as Map<String, dynamic>).cast<String, Object?>(),
    ];

/// The check runs of a check runs answer (`repos/<r>/commits/<sha>/check-runs`).
List<Map<String, Object?>> readCheckRuns(String json) => [
      for (final r in (jsonDecode(json) as Map<String, dynamic>)['check_runs']
          as List<dynamic>)
        (r as Map<String, dynamic>).cast<String, Object?>(),
    ];

/// The value after [name] in [args], or null.
String? _option(List<String> args, String name) {
  final i = args.indexOf(name);
  return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
}

void main(List<String> args) {
  if (args.length == 2 && args[0] == 'pr') {
    final line = parsePullRequest(File(args[1]).readAsStringSync());
    if (line.isNotEmpty) stdout.writeln(line);
    return;
  }
  if (args.isNotEmpty && args[0] == 'head') {
    final names = [
      '--sha',
      '--required',
      '--push-time',
      '--status',
      '--check-runs',
      '--current',
      '--merge-state',
      '--draft',
      '--protected',
    ];
    final values = {for (final n in names) n: _option(args, n)};
    final absent = [
      for (final e in values.entries)
        if (e.value == null) e.key
    ];
    if (absent.isEmpty) {
      final verdict = verifyHead(HeadInput(
        requiredContexts: [
          for (final line in File(values['--required']!).readAsLinesSync())
            if (line.trim().isNotEmpty) line.trim(),
        ],
        pushTime: DateTime.fromMillisecondsSinceEpoch(
            int.parse(values['--push-time']!) * 1000,
            isUtc: true),
        statuses: readStatuses(File(values['--status']!).readAsStringSync()),
        checkRuns:
            readCheckRuns(File(values['--check-runs']!).readAsStringSync()),
        isCurrentHead: values['--current'] == 'yes',
        mergeState: values['--merge-state']!,
        isDraft: values['--draft'] == 'yes',
        isProtected: values['--protected'] == 'yes',
      ));
      stdout.writeln(verdict.toTsv(values['--sha']!));
      return;
    }
    stderr.writeln('verify_checks: missing ${absent.join(', ')}');
    exitCode = 2;
    return;
  }
  stderr
      .writeln('Usage: dart tool/verify_checks.dart pr <file> | head --sha ... '
          '(see the header of tool/verify_checks.dart)');
  exitCode = 2;
}
