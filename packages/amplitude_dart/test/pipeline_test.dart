import 'dart:io';

import 'package:amplitude_dart/amplitude_dart.dart';
import 'package:amplitude_dart/io.dart';
import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';

import 'helpers.dart';

StorageProvider kvStorage() {
  final store = InMemoryKeyValueStore();
  return KeyValueStorageProvider(() => store);
}

void main() {
  late FakeHttpClient http;
  setUp(() => http = FakeHttpClient());

  group('flush triggers', () {
    test('uploads when the queue size is reached', () {
      fakeAsync((async) {
        final amplitude = Amplitude(testConfig(http, deviceId: 'd', flushQueueSize: 3));
        amplitude
          ..track('1')
          ..track('2');
        async.flushMicrotasks();
        expect(http.uploads, isEmpty);
        amplitude.track('3');
        async.flushMicrotasks();
        expect(http.uploads, hasLength(1));
        expect(http.uploads.single, hasLength(3));
      });
    });

    test('uploads after the flush interval', () {
      fakeAsync((async) {
        final amplitude = Amplitude(testConfig(http, deviceId: 'd', flushIntervalMillis: 1000));
        amplitude.track('1');
        async.elapse(const Duration(milliseconds: 999));
        expect(http.uploads, isEmpty);
        async.elapse(const Duration(milliseconds: 2));
        expect(http.uploads, hasLength(1));
      });
    });

    test('does not upload while offline', () {
      fakeAsync((async) {
        final config = testConfig(http, deviceId: 'd', flushQueueSize: 1)..offline = true;
        final amplitude = Amplitude(config, state: null)..track('1');
        async.elapse(const Duration(minutes: 1));
        expect(http.uploads, isEmpty);
        config.offline = false;
        amplitude.flush();
        async.flushMicrotasks();
        expect(http.uploads, hasLength(1));
      });
    });
  });

  for (final (name, provider) in [('in-memory', () => null), ('key-value', kvStorage)]) {
    group('$name storage responses', () {
      test('retries failed uploads with backoff', () {
        fakeAsync((async) {
          http.respond(500);
          final amplitude = Amplitude(testConfig(http, deviceId: 'd', storageProvider: provider()));
          amplitude.track('e');
          amplitude.flush();
          async.flushMicrotasks();
          expect(http.uploads, hasLength(1));
          // Backoff for the first retry is 0.5s - 1.5s.
          async.elapse(const Duration(milliseconds: 1600));
          expect(http.uploads, hasLength(2));
          expect(http.uploads.last.single['event_type'], 'e');
          async.elapse(const Duration(minutes: 10));
          expect(http.uploads, hasLength(2));
        });
      });

      test('drops invalid events on 400 and resends the rest', () {
        fakeAsync((async) {
          final dropped = <String>[];
          http.respond(400, {
            'error': 'Invalid field values',
            'events_with_invalid_fields': {
              'time': [1]
            }
          });
          final config = testConfig(http, deviceId: 'd', storageProvider: provider())
            ..callback = (e, status, _) {
              if (status == 400) dropped.add(e.eventType);
            };
          final amplitude = Amplitude(config);
          amplitude
            ..track('a')
            ..track('b')
            ..track('c');
          amplitude.flush();
          async.flushMicrotasks();
          expect(dropped, ['b']);
          amplitude.flush();
          async.flushMicrotasks();
          expect(http.uploads.last.map((e) => e['event_type']), ['a', 'c']);
        });
      });

      test('drops events with too-short ids on 400', () {
        fakeAsync((async) {
          final dropped = <String>[];
          http.respond(400, {
            'error': 'Invalid id length for user_id or device_id',
            'events_with_invalid_id_lengths': {
              'user_id': [0, 2]
            }
          });
          final config = testConfig(http, deviceId: 'd', storageProvider: provider())
            ..callback = (e, status, _) {
              if (status == 400) dropped.add(e.eventType);
            };
          final amplitude = Amplitude(config);
          amplitude
            ..track('a')
            ..track('b')
            ..track('c');
          amplitude.flush();
          async.flushMicrotasks();
          expect(dropped, ['a', 'c']);
          amplitude.flush();
          async.flushMicrotasks();
          expect(http.uploads.last.map((e) => e['event_type']), ['b']);
        });
      });

      test('stops on invalid api key', () {
        fakeAsync((async) {
          http.respond(400, {'error': 'Invalid API key: xyz'});
          final amplitude = Amplitude(testConfig(http, deviceId: 'd', storageProvider: provider()));
          amplitude.track('a');
          amplitude.flush();
          async.elapse(const Duration(minutes: 10));
          expect(http.uploads, hasLength(1));
        });
      });

      test('waits 30s after 429', () {
        fakeAsync((async) {
          http.respond(429, {'error': 'Too many requests'});
          final amplitude = Amplitude(testConfig(http, deviceId: 'd', storageProvider: provider()));
          amplitude.track('a');
          amplitude.flush();
          async.flushMicrotasks();
          expect(http.uploads, hasLength(1));
          async.elapse(const Duration(seconds: 29));
          expect(http.uploads, hasLength(1));
          async.elapse(const Duration(seconds: 2));
          expect(http.uploads.length, greaterThanOrEqualTo(2));
        });
      });
    });
  }

  test('splits a batch on 413 (key-value storage)', () {
    fakeAsync((async) {
      http.respond(413, {'error': 'Payload too large'});
      final amplitude = Amplitude(testConfig(http, deviceId: 'd', storageProvider: kvStorage()));
      for (var i = 0; i < 4; i++) {
        amplitude.track('e$i');
      }
      amplitude.flush();
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 2));
      expect(http.uploads.map((u) => u.length), [4, 2, 2]);
      expect(http.uploads.skip(1).expand((u) => u).map((e) => e['event_type']), ['e0', 'e1', 'e2', 'e3']);
    });
  });

  group('identify batching', () {
    for (final (name, provider) in [('in-memory', () => null), ('key-value', kvStorage)]) {
      test('merges \$set identifies until another event ($name)', () async {
        final amplitude = Amplitude(testConfig(http, deviceId: 'd', identifyInterceptStorageProvider: provider()));
        amplitude
          ..identify(Identify()..set('a', 1))
          ..identify(Identify()
            ..set('b', 2)
            ..set('a', 3))
          ..track('event');
        await amplitude.flush();
        final events = http.allEvents;
        expect(events.map((e) => e['event_type']), [r'$identify', 'event']);
        expect(events.first['user_properties'], {
          r'$set': {'a': 3, 'b': 2}
        });
      });
    }

    test('does not intercept other operations', () async {
      final amplitude = Amplitude(testConfig(http, deviceId: 'd'));
      amplitude.identify(Identify()..add('n', 1));
      await amplitude.flush();
      expect(http.allEvents.single['user_properties'], {
        r'$add': {'n': 1}
      });
    });

    test('transfers after the batch interval', () {
      fakeAsync((async) {
        final config = testConfig(http, deviceId: 'd', flushIntervalMillis: 1000)..identifyBatchIntervalMillis = 5000;
        final amplitude = Amplitude(config);
        amplitude.identify(Identify()..set('a', 1));
        async.elapse(const Duration(seconds: 4));
        expect(http.uploads, isEmpty);
        async.elapse(const Duration(seconds: 3));
        expect(http.allEvents.single['event_type'], r'$identify');
      });
    });
  });

  test('retry handler schedule', () {
    final handler = ExponentialBackoffRetryHandler();
    for (final base in [1000, 8000, 32000, 128000, 300000, 300000]) {
      final delay = handler.nextDelay().inMilliseconds;
      expect(delay, inInclusiveRange(base ~/ 2, base ~/ 2 + base));
    }
    handler.reset();
    expect(handler.nextDelay().inMilliseconds, lessThanOrEqualTo(1500));
  });

  group('file storage', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('amplitude_test'));
    tearDown(() async => dir.delete(recursive: true));

    Configuration fileConfig({required bool offline}) => testConfig(
          http,
          deviceId: 'd',
          storageProvider: FileStorageProvider.directory(dir),
          identifyInterceptStorageProvider: FileStorageProvider.directory(dir),
          identityStorageProvider: FileIdentityStorageProvider.directory(dir),
        )..offline = offline;

    test('keeps events and identity across restarts', () async {
      final first = Amplitude(fileConfig(offline: true));
      first
        ..setUserId('u')
        ..track('saved');
      await first.flush();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await first.shutdown();
      expect(http.uploads, isEmpty);

      final second = Amplitude(fileConfig(offline: false));
      await second.flush();
      expect(http.allEvents.single['event_type'], 'saved');
      expect(http.allEvents.single['user_id'], 'u');
      expect(second.getUserId(), 'u');

      await second.flush();
      expect(http.uploads, hasLength(1), reason: 'uploaded batch is removed');
    });

    test('splits files on 413 and reads them in order', () async {
      final store = FileEventBatchStore(() async => dir, 'k');
      for (var i = 0; i < 4; i++) {
        await store.append('{"i":$i}');
      }
      await store.rollover();
      await store.append('{"i":4}');
      await store.rollover();
      var ids = await store.list();
      expect(ids, hasLength(2));
      await store.split(ids.first, ['{"i":0}', '{"i":1}'], ['{"i":2}', '{"i":3}']);
      ids = await store.list();
      expect(ids.map((p) => p.split('/').last), ['k-0-1', 'k-0-2', 'k-1']);
      expect(await store.read(ids.first), ['{"i":0}', '{"i":1}']);
    });

    test('file key value store persists', () async {
      final file = File('${dir.path}/kv.json');
      await FileKeyValueStore(file).setString('a', 'b');
      expect(await FileKeyValueStore(file).getString('a'), 'b');
    });
  });
}
