import 'dart:async';

import 'package:amplitude_dart/amplitude_dart.dart' as core;

import 'amplitude.dart';
import 'configuration.dart';

/// Timeline that owns sessions. Port of `com.amplitude.android.Timeline`.
///
/// Events and foreground/background transitions are processed one at a time,
/// in order. Each event gets a session id and an incrementing event id; a new
/// session starts when an event arrives more than
/// [Configuration.minTimeBetweenSessionsMillis] after the previous one while
/// the app is in the background, or when the app returns to the foreground
/// after that long.
class SessionTimeline extends core.Timeline {
  SessionTimeline({this.initialSessionId});

  static const int defaultSessionId = -1;

  final int? initialSessionId;
  final core.SerialQueue _queue = core.SerialQueue();

  int _sessionId = defaultSessionId;
  bool _foreground = false;
  bool _sessionPendingForegroundCheck = false;
  int lastEventId = 0;
  int lastEventTime = 0;

  int get sessionId => _sessionId;

  Amplitude get _amplitude => amplitude as Amplitude;
  Configuration get _configuration => amplitude.configuration as Configuration;

  /// Restores session state from storage. Called while the client builds.
  Future<void> start() async {
    final storage = amplitude.storage;
    Future<int> readInt(core.StorageKey key, int fallback) async =>
        int.tryParse(await storage.read(key) ?? '') ?? fallback;
    if (initialSessionId == null) {
      _sessionId = await readInt(core.StorageKey.previousSessionId, defaultSessionId);
    } else {
      _sessionId = initialSessionId!;
    }
    if (_sessionId > defaultSessionId) _amplitude.notifySessionIdChanged(_sessionId);
    lastEventId = await readInt(core.StorageKey.lastEventId, 0);
    lastEventTime = await readInt(core.StorageKey.lastEventTime, 0);
  }

  /// Completes when every queued message has been processed.
  Future<void> drain() => _queue.run(() {});

  @override
  void process(core.BaseEvent incomingEvent) {
    incomingEvent.timestamp ??= DateTime.now().millisecondsSinceEpoch;
    _run(() => _processEvent(incomingEvent));
  }

  void onEnterForeground(int timestamp) => _run(() async {
        if (!_foreground) _sessionPendingForegroundCheck = true;
        final events = await _startNewSessionIfNeeded(timestamp);
        _foreground = true;
        await _processAndPersistEvents(events);
      });

  void onExitForeground(int timestamp) => _run(() async {
        _foreground = false;
        if (!_sessionPendingForegroundCheck) await _refreshSessionTime(timestamp);
      });

  void _run(Future<void> Function() task) => unawaited(_queue.run(() async {
        try {
          await task();
        } catch (e, s) {
          amplitude.logger.error('Session timeline failed: $e\n$s');
        }
      }));

  Future<void> _processEvent(core.BaseEvent event) async {
    final timestamp = event.timestamp ?? DateTime.now().millisecondsSinceEpoch;
    switch (event.eventType) {
      case core.Constants.startSessionEvent:
        await _setSessionId(event.sessionId ?? timestamp);
        await _refreshSessionTime(timestamp);
      case core.Constants.endSessionEvent:
        break;
      default:
        if (event.sessionId != defaultSessionId) {
          await _processAndPersistEvents(await _startNewSessionIfNeeded(timestamp));
        }
    }
    await _processAndPersistEvents([event]);
  }

  Future<void> _processAndPersistEvents(List<core.BaseEvent> events) async {
    if (events.isEmpty) return;
    final initialLastEventId = lastEventId;
    for (final event in events) {
      event.sessionId ??= _sessionId;
      event.eventId ??= ++lastEventId;
      super.process(event);
    }
    if (lastEventId > initialLastEventId) {
      await amplitude.storage.write(core.StorageKey.lastEventId, '$lastEventId');
    }
  }

  Future<List<core.BaseEvent>> _startNewSessionIfNeeded(int timestamp) async {
    if (amplitude.optOut) return [];
    final sessionActiveInForeground = _foreground && !_sessionPendingForegroundCheck;
    _sessionPendingForegroundCheck = false;
    if (_inSession && (sessionActiveInForeground || _isWithinMinTimeBetweenSessions(timestamp))) {
      await _refreshSessionTime(timestamp);
      return [];
    }
    return _startNewSession(timestamp);
  }

  Future<void> _setSessionId(int sessionId) async {
    _sessionPendingForegroundCheck = false;
    _sessionId = sessionId;
    await amplitude.storage.write(core.StorageKey.previousSessionId, '$sessionId');
    _amplitude.notifySessionIdChanged(sessionId);
  }

  Future<List<core.BaseEvent>> _startNewSession(int timestamp) async {
    final events = <core.BaseEvent>[];
    final trackSessionEvents = _configuration.autocapture.contains(AutocaptureOption.sessions);
    if (trackSessionEvents && _inSession) {
      events.add(core.BaseEvent(eventType: core.Constants.endSessionEvent)
        ..timestamp = lastEventTime > 0 ? lastEventTime : null
        ..sessionId = _sessionId);
    }
    await _setSessionId(timestamp);
    await _refreshSessionTime(timestamp);
    if (trackSessionEvents) {
      events.add(core.BaseEvent(eventType: core.Constants.startSessionEvent)
        ..timestamp = timestamp
        ..sessionId = _sessionId);
    }
    return events;
  }

  Future<void> _refreshSessionTime(int timestamp) async {
    if (!_inSession) return;
    lastEventTime = timestamp;
    await amplitude.storage.write(core.StorageKey.lastEventTime, '$lastEventTime');
  }

  bool _isWithinMinTimeBetweenSessions(int timestamp) =>
      timestamp - lastEventTime < _configuration.minTimeBetweenSessionsMillis;

  bool get _inSession => _sessionId > defaultSessionId;
}
