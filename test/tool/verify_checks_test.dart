// The judgement of a pushed head's checks on GitHub (020 research D14, contract V2–V3):
// required contexts present, the time GitHub took to show them, and whether GitHub calls
// the pull request blocked exactly when a required check is not green.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/verify_checks.dart';

final push = DateTime.utc(2026, 12, 1, 10);

/// A commit status of a local check, [seconds] after the push.
Map<String, Object?> status(String context, String state, int seconds) => {
      'context': context,
      'state': state,
      'created_at': push.add(Duration(seconds: seconds)).toIso8601String(),
    };

/// A check run of a GitHub check, completed [minutes] after the push (null: still running).
Map<String, Object?> run(String name, String? conclusion, int? minutes) => {
      'name': name,
      'status': minutes == null ? 'in_progress' : 'completed',
      'conclusion': conclusion,
      'completed_at': minutes == null
          ? null
          : push.add(Duration(minutes: minutes)).toIso8601String(),
    };

HeadInput input({
  List<String> required = const ['local/test', 'ci/test'],
  List<Map<String, Object?>>? statuses,
  List<Map<String, Object?>>? runs,
  bool current = true,
  String mergeState = 'CLEAN',
  bool draft = false,
  bool protected = true,
}) =>
    HeadInput(
      requiredContexts: required,
      pushTime: push,
      statuses: statuses ?? [status('local/test', 'success', 30)],
      checkRuns: runs ?? [run('ci/test', 'success', 9)],
      isCurrentHead: current,
      mergeState: mergeState,
      isDraft: draft,
      isProtected: protected,
    );

void main() {
  group('required contexts and times (V2)', () {
    test('every context green and in time passes', () {
      final v = verifyHead(input());
      expect(v.state, 'pass');
      expect(v.missing, isEmpty);
      expect(v.ciMinutes, 9);
      expect(v.localSeconds, 30);
      expect(v.blockedOk, 'yes');
    });

    test('a missing local context fails the head (SC-004)', () {
      final v = verifyHead(input(statuses: []));
      expect(v.state, 'fail');
      expect(v.missing, ['local/test']);
    });

    test('a missing GitHub check fails the head', () {
      final v = verifyHead(input(runs: [run('ci/other', 'success', 3)]));
      expect(v.state, 'fail');
      expect(v.missing, ['ci/test']);
    });

    test('a GitHub check still running leaves the head pending', () {
      final v = verifyHead(input(runs: [run('ci/test', null, null)]));
      expect(v.state, 'pending');
    });

    test('GitHub checks finishing after 15 minutes fail the head (SC-001)', () {
      final v = verifyHead(input(runs: [run('ci/test', 'success', 16)]));
      expect(v.state, 'fail');
      expect(v.ciMinutes, 16);
    });

    test('local reports later than 60 s fail the head (SC-006)', () {
      final v =
          verifyHead(input(statuses: [status('local/test', 'success', 61)]));
      expect(v.state, 'fail');
      expect(v.localSeconds, 61);
    });

    test('a failing check is present: not missing, and the head passes V2', () {
      final v = verifyHead(input(
          statuses: [status('local/test', 'failure', 20)],
          mergeState: 'BLOCKED'));
      expect(v.missing, isEmpty);
      expect(v.state, 'pass');
    });
  });

  group('blocked exactly when a required check is not green (V3)', () {
    test('all green and BLOCKED is a failure', () {
      final v = verifyHead(input(mergeState: 'BLOCKED'));
      expect(v.blockedOk, 'no');
      expect(v.state, 'fail');
    });

    test('a failing required check and CLEAN is a failure', () {
      final v = verifyHead(input(
          statuses: [status('local/test', 'failure', 20)],
          mergeState: 'CLEAN'));
      expect(v.blockedOk, 'no');
      expect(v.state, 'fail');
    });

    test('a missing required check and BLOCKED is right', () {
      final v = verifyHead(input(statuses: [], mergeState: 'BLOCKED'));
      expect(v.blockedOk, 'yes');
    });

    test('a skipped GitHub check counts as green, as for branch protection',
        () {
      final v = verifyHead(input(runs: [run('ci/test', 'skipped', 1)]));
      expect(v.blockedOk, 'yes');
      expect(v.state, 'pass');
    });

    test('an unprotected base is recorded and V3 is skipped', () {
      final v = verifyHead(input(mergeState: 'BLOCKED', protected: false));
      expect(v.blockedOk, 'not protected');
      expect(v.state, 'pass');
    });

    test('only the current head and no draft are judged', () {
      expect(verifyHead(input(current: false, mergeState: 'BLOCKED')).blockedOk,
          'n/a (not the head)');
      expect(verifyHead(input(draft: true, mergeState: 'BLOCKED')).blockedOk,
          'n/a (draft)');
      expect(verifyHead(input(mergeState: 'BEHIND')).blockedOk, 'n/a (BEHIND)');
    });
  });

  group('command line forms', () {
    test('a verdict prints as one tab-separated line', () {
      final v = verifyHead(input(statuses: [], mergeState: 'BLOCKED'));
      expect(v.toTsv('abc1234'), 'abc1234\tfail\tlocal/test\t9\t-\tyes');
    });

    test('the first open pull request of gh pr list is read', () {
      final json = jsonEncode([
        {
          'number': 2,
          'baseRefName': 'develop',
          'headRefOid': 'abc',
          'mergeStateStatus': 'BLOCKED',
          'isDraft': true,
        }
      ]);
      expect(parsePullRequest(json), '2\tdevelop\tabc\tBLOCKED\tyes');
      expect(parsePullRequest('[]'), '');
    });

    test(
        'statuses are read from the combined status, check runs from their list',
        () {
      expect(
          readStatuses(jsonEncode({
            'statuses': [status('local/test', 'success', 1)]
          })),
          hasLength(1));
      expect(
          readCheckRuns(jsonEncode({
            'check_runs': [run('ci/test', 'success', 1)]
          })),
          hasLength(1));
    });
  });
}
