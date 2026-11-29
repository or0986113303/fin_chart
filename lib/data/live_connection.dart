import 'dart:async';

import 'package:web_socket/web_socket.dart';

import 'market_repository.dart';

/// One open connection: its text messages and a way to close it.
abstract interface class LiveSocket {
  /// Text messages; done when the socket closes or fails.
  Stream<String> get messages;

  /// Sends a text message (018: subscriptions and keep-alive pings); does
  /// nothing once the connection is closed.
  void send(String message);

  /// Closes the connection.
  Future<void> close();
}

/// Opens a WebSocket to [uri] (Android and Web) as a [LiveSocket].
Future<LiveSocket> connectWebSocket(Uri uri) async =>
    _WebSocketLiveSocket(await WebSocket.connect(uri));

class _WebSocketLiveSocket implements LiveSocket {
  _WebSocketLiveSocket(this._socket);

  final WebSocket _socket;

  @override
  void send(String message) {
    try {
      _socket.sendText(message);
    } on WebSocketConnectionClosed {
      // Closed meanwhile; the reconnect sends the subscriptions again.
    }
  }

  @override
  Stream<String> get messages async* {
    await for (final event in _socket.events) {
      switch (event) {
        case TextDataReceived(:final text):
          yield text;
        case BinaryDataReceived():
          break;
        case CloseReceived():
          return;
      }
    }
  }

  @override
  Future<void> close() async {
    try {
      await _socket.close();
    } on WebSocketConnectionClosed {
      // Already closed by the server.
    }
  }
}

/// Turns a [connect] function into a reconnecting live stream.
///
/// Emits `LiveStatusChanged(connecting)` first, `live` once a connection is
/// open, `reconnecting` when it is lost; waits [backoff] between attempts (the
/// last value repeats, back to the first after a delivered message); replaces
/// a connection silent for [silenceTimeout] without a status event; emits
/// [LiveResumed] after every successful connect but the first.
///
/// After every connect, the messages of [subscribe] are sent before the
/// connection counts as live (a [subscribe] that throws counts as a failed
/// connect, 018 research D4 / D7), and [keepAlive]'s message is sent every
/// interval while the connection is open. Without either nothing is sent.
class LiveConnection<T> {
  LiveConnection({
    required this.connect,
    required this.parse,
    this.backoff = defaultBackoff,
    this.silenceTimeout = const Duration(seconds: 60),
    this.subscribe,
    this.keepAlive,
  });

  /// Default waits between connection attempts.
  static const defaultBackoff = [
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 8),
    Duration(seconds: 16),
    Duration(seconds: 30),
  ];

  /// Opens one connection; throws on failure.
  final Future<LiveSocket> Function() connect;

  /// Parses one message; `null` skips it.
  final T? Function(String message) parse;

  final List<Duration> backoff;
  final Duration silenceTimeout;

  /// The messages sent after every connect, in order; asked anew each time.
  final FutureOr<List<String>> Function()? subscribe;

  /// A message sent every [keepAlive.every] while connected.
  final ({Duration every, String message})? keepAlive;

  StreamController<LiveEvent<T>>? _controller;
  LiveSocket? _socket;
  StreamSubscription<String>? _messages;
  LiveStatus? _status;
  bool _cancelled = false;

  /// Whether a connection has been open before (later ones emit
  /// [LiveResumed]).
  bool _connectedBefore = false;

  /// Index into [backoff] of the next wait; reset by a delivered message.
  int _attempt = 0;
  Timer? _retryTimer;
  Timer? _silenceTimer;
  Timer? _keepAliveTimer;

  /// The live stream (single-subscription; connects when listened to).
  Stream<LiveEvent<T>> get stream => (_controller ??=
          StreamController<LiveEvent<T>>(onListen: _start, onCancel: _cancel))
      .stream;

  void _start() {
    _emitStatus(LiveStatus.connecting);
    unawaited(_open());
  }

  /// One connection attempt; on failure the status becomes `reconnecting`
  /// and the next attempt is scheduled.
  Future<void> _open() async {
    final LiveSocket socket;
    try {
      socket = await connect();
    } on Object {
      if (!_cancelled) {
        _lost();
      }
      return;
    }
    if (_cancelled) {
      await socket.close();
      return;
    }
    var subscriptions = const <String>[];
    final prepare = subscribe;
    if (prepare != null) {
      // Only awaited when given, so a connection without subscriptions keeps
      // its timing (Binance).
      try {
        subscriptions = await prepare();
      } on Object {
        unawaited(socket.close());
        if (!_cancelled) {
          _lost();
        }
        return;
      }
      if (_cancelled) {
        await socket.close();
        return;
      }
    }
    _socket = socket;
    subscriptions.forEach(socket.send);
    _emitStatus(LiveStatus.live);
    if (_connectedBefore) {
      _controller!.add(const LiveResumed());
    }
    _connectedBefore = true;
    _restartSilenceTimer();
    final alive = keepAlive;
    if (alive != null) {
      _keepAliveTimer =
          Timer.periodic(alive.every, (_) => socket.send(alive.message));
    }
    _messages = socket.messages.listen(
      _onMessage,
      onError: (Object _) => _onClosed(socket),
      onDone: () => _onClosed(socket),
      cancelOnError: true,
    );
  }

  void _onMessage(String message) {
    _attempt = 0;
    _restartSilenceTimer();
    final value = parse(message);
    if (value != null) {
      _controller!.add(LiveUpdate(value));
    }
  }

  void _onClosed(LiveSocket socket) {
    if (_cancelled || !identical(socket, _socket)) {
      return;
    }
    _dropSocket();
    _lost();
  }

  /// No message for [silenceTimeout]: replace the connection without a
  /// status event; only a failed replacement reports `reconnecting`.
  void _onSilence() {
    if (_cancelled || _socket == null) {
      return;
    }
    final socket = _socket!;
    _dropSocket();
    unawaited(socket.close());
    unawaited(_open());
  }

  /// Forgets the current socket without closing it.
  void _dropSocket() {
    _silenceTimer?.cancel();
    _silenceTimer = null;
    _keepAliveTimer?.cancel();
    _keepAliveTimer = null;
    unawaited(_messages?.cancel());
    _messages = null;
    _socket = null;
  }

  void _lost() {
    _emitStatus(LiveStatus.reconnecting);
    final wait = _attempt < backoff.length ? backoff[_attempt] : backoff.last;
    _attempt++;
    _retryTimer?.cancel();
    _retryTimer = Timer(wait, () {
      _retryTimer = null;
      unawaited(_open());
    });
  }

  void _restartSilenceTimer() {
    _silenceTimer?.cancel();
    _silenceTimer = Timer(silenceTimeout, _onSilence);
  }

  void _emitStatus(LiveStatus status) {
    if (_status == status) {
      return;
    }
    _status = status;
    _controller!.add(LiveStatusChanged(status));
  }

  /// Stops everything. The socket is closed in the background: the
  /// subscription's cancel does not wait for the network. Nothing is awaited
  /// here, and the returned future belongs to the caller's zone, because a
  /// stream cancel future from the root zone never completes under the
  /// `testWidgets` clock.
  Future<void> _cancel() async {
    _cancelled = true;
    _retryTimer?.cancel();
    _retryTimer = null;
    final socket = _socket;
    _dropSocket();
    if (socket != null) {
      unawaited(socket.close());
    }
  }
}
