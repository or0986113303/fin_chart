import 'dart:async';

import 'package:fin_chart/data/live_connection.dart';
import 'package:fin_chart/data/market_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// A socket the test controls.
class FakeSocket implements LiveSocket {
  final controller = StreamController<String>();
  bool closed = false;

  @override
  Stream<String> get messages => controller.stream;

  @override
  Future<void> close() async {
    closed = true;
    if (!controller.isClosed) {
      unawaited(controller.close());
    }
  }

  /// Simulates the server closing the connection.
  void drop() => controller.close();
}

/// A connect function that hands out [FakeSocket]s, or fails while [failing].
class FakeConnector {
  final sockets = <FakeSocket>[];
  int calls = 0;
  bool failing = false;

  Future<LiveSocket> connect() async {
    calls++;
    if (failing) {
      throw Exception('connection refused');
    }
    final socket = FakeSocket();
    sockets.add(socket);
    return socket;
  }
}

/// Parses integers; anything else is skipped.
int? parseInt(String message) => int.tryParse(message);

void main() {
  group('LiveConnection basics', () {
    late FakeConnector connector;
    late LiveConnection<int> connection;
    late List<LiveEvent<int>> events;

    setUp(() {
      connector = FakeConnector();
      connection = LiveConnection<int>(
        connect: connector.connect,
        parse: parseInt,
      );
      events = [];
    });

    test('does not connect before the stream is listened to', () async {
      final stream = connection.stream;
      await pumpEventQueue();
      expect(connector.calls, 0);
      final sub = stream.listen(events.add);
      await pumpEventQueue();
      expect(connector.calls, 1);
      await sub.cancel();
    });

    test('emits connecting, then live once connected', () async {
      final sub = connection.stream.listen(events.add);
      await pumpEventQueue();
      expect(events, const [
        LiveStatusChanged<int>(LiveStatus.connecting),
        LiveStatusChanged<int>(LiveStatus.live),
      ]);
      await sub.cancel();
    });

    test('parses messages and skips the ones that do not parse', () async {
      final sub = connection.stream.listen(events.add);
      await pumpEventQueue();
      final socket = connector.sockets.single;
      socket.controller
        ..add('1')
        ..add('x')
        ..add('2');
      await pumpEventQueue();
      expect(events.whereType<LiveUpdate<int>>().map((e) => e.value), [1, 2]);
      await sub.cancel();
    });

    test('the first connection emits no LiveResumed', () async {
      final sub = connection.stream.listen(events.add);
      await pumpEventQueue();
      connector.sockets.single.controller.add('1');
      await pumpEventQueue();
      expect(events.whereType<LiveResumed<int>>(), isEmpty);
      await sub.cancel();
    });

    test('cancelling the subscription closes the socket', () async {
      final sub = connection.stream.listen(events.add);
      await pumpEventQueue();
      final socket = connector.sockets.single;
      expect(socket.closed, isFalse);
      await sub.cancel();
      expect(socket.closed, isTrue);
    });
  });

  // Waits and silence run on the fake clock of testWidgets (research
  // Decision 11): tester.pump(duration) advances timers and microtasks.
  group('LiveConnection reconnecting', () {
    late FakeConnector connector;
    late List<LiveEvent<int>> events;
    late StreamSubscription<LiveEvent<int>> sub;

    /// Listens to a new connection and lets the first connect finish.
    Future<void> listen(WidgetTester tester) async {
      connector = FakeConnector();
      events = [];
      sub = LiveConnection<int>(connect: connector.connect, parse: parseInt)
          .stream
          .listen(events.add);
      await tester.pump();
    }

    /// The events after the first [skip] ones.
    List<LiveEvent<int>> since(int skip) => events.sublist(skip);

    testWidgets('waits 1, 2, 4, 8, 16, 30, 30 s between failed attempts',
        (tester) async {
      await listen(tester);
      expect(connector.calls, 1);
      connector.failing = true;
      connector.sockets.single.drop();
      await tester.pump();
      expect(
          events.last, const LiveStatusChanged<int>(LiveStatus.reconnecting));
      expect(connector.calls, 1);

      var calls = 1;
      for (final seconds in [1, 2, 4, 8, 16, 30, 30]) {
        await tester
            .pump(Duration(seconds: seconds) - const Duration(milliseconds: 1));
        expect(connector.calls, calls, reason: 'not before $seconds s');
        await tester.pump(const Duration(milliseconds: 1));
        calls++;
        expect(connector.calls, calls, reason: 'after $seconds s');
      }
      expect(
        events.whereType<LiveStatusChanged<int>>().last.status,
        LiveStatus.reconnecting,
        reason: 'one status event while retrying',
      );
      await sub.cancel();
    });

    testWidgets('a reconnect emits live, then LiveResumed', (tester) async {
      await listen(tester);
      final before = events.length;
      connector.sockets.single.drop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(since(before), const [
        LiveStatusChanged<int>(LiveStatus.reconnecting),
        LiveStatusChanged<int>(LiveStatus.live),
        LiveResumed<int>(),
      ]);
      await sub.cancel();
    });

    testWidgets('a delivered message resets the wait to 1 s', (tester) async {
      await listen(tester);
      connector.failing = true;
      connector.sockets.single.drop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1)); // attempt 2 fails
      connector.failing = false;
      await tester.pump(const Duration(seconds: 2)); // attempt 3 succeeds
      expect(connector.calls, 3);

      // Dropped again before any message: the waits continue (4 s).
      connector.sockets.last.drop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(connector.calls, 3);
      await tester.pump(const Duration(seconds: 3));
      expect(connector.calls, 4);

      // After a message the next wait is 1 s again.
      connector.sockets.last.controller.add('7');
      await tester.pump();
      connector.sockets.last.drop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(connector.calls, 5);
      await sub.cancel();
    });

    testWidgets('a failed first connect reports reconnecting', (tester) async {
      connector = FakeConnector()..failing = true;
      events = [];
      sub = LiveConnection<int>(connect: connector.connect, parse: parseInt)
          .stream
          .listen(events.add);
      await tester.pump();
      expect(events, const [
        LiveStatusChanged<int>(LiveStatus.connecting),
        LiveStatusChanged<int>(LiveStatus.reconnecting),
      ]);
      await sub.cancel();
    });

    testWidgets('a silent connection is replaced quietly with LiveResumed',
        (tester) async {
      await listen(tester);
      final before = events.length;
      await tester.pump(const Duration(seconds: 59));
      connector.sockets.single.controller.add('1');
      await tester.pump(const Duration(seconds: 59));
      expect(connector.calls, 1, reason: 'a message restarts the timer');

      await tester.pump(const Duration(seconds: 1));
      expect(connector.calls, 2);
      expect(connector.sockets.first.closed, isTrue);
      expect(since(before), const [
        LiveUpdate<int>(1),
        LiveResumed<int>(),
      ]);
      await sub.cancel();
    });

    testWidgets('a failed quiet replacement reports reconnecting',
        (tester) async {
      await listen(tester);
      connector.failing = true;
      await tester.pump(const Duration(seconds: 60));
      expect(connector.calls, 2);
      expect(
          events.last, const LiveStatusChanged<int>(LiveStatus.reconnecting));
      connector.failing = false;
      await tester.pump(const Duration(seconds: 1));
      expect(events.sublist(events.length - 2), const [
        LiveStatusChanged<int>(LiveStatus.live),
        LiveResumed<int>(),
      ]);
      await sub.cancel();
    });

    testWidgets('cancelling during a wait stops all retries', (tester) async {
      await listen(tester);
      connector.failing = true;
      connector.sockets.single.drop();
      await tester.pump();
      await sub.cancel();
      await tester.pump(const Duration(minutes: 5));
      expect(connector.calls, 1);
    });
  });
}
