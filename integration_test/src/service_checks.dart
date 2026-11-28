// Shared checks of the groups that talk to real services (014 research.md D7):
// a network failure is reported with a reason starting `network:`, distinct
// from a wrong answer; live streams are watched for a bounded time.
import 'dart:async';

import 'package:fin_chart/data/market_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// The reason a service call failed: `network: <detail>` when the service
/// could not be reached, otherwise the error itself.
String failureReason(Object error) => switch (error) {
      MarketDataException(kind: MarketDataErrorKind.network, :final detail) =>
        'network: $detail',
      _ => '$error',
    };

/// Runs [call]; any failure of the service fails the test with
/// [failureReason], so the summary tells an unreachable service from a wrong
/// answer.
Future<T> fromService<T>(Future<T> Function() call) async {
  try {
    return await call();
  } on MarketDataException catch (e) {
    fail(failureReason(e));
  }
}

/// Whether [stream] delivers a [LiveUpdate] within [within]; the
/// subscription is cancelled either way (not awaited, see CLAUDE.md
/// "Async loading and live data").
Future<bool> receivesUpdate<T>(
  Stream<LiveEvent<T>> stream,
  Duration within,
) async {
  final got = Completer<bool>();
  final sub = stream.listen(
    (event) {
      if (event is LiveUpdate<T> && !got.isCompleted) {
        got.complete(true);
      }
    },
    onError: (Object _) {},
  );
  final result = await got.future.timeout(within, onTimeout: () => false);
  unawaited(sub.cancel());
  return result;
}
