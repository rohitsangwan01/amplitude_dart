import 'dart:convert';

import 'package:amplitude_sdk_flutter/amplitude_sdk_flutter.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeHttpClient implements HttpClientInterface {
  final List<Map<String, Object?>> events = [];

  @override
  Future<AnalyticsResponse> upload(String events, {String? diagnostics}) async {
    this.events.addAll((jsonDecode(events) as List).cast<Map<String, Object?>>());
    return AnalyticsResponse.create(200, null);
  }

  List<String> get types => events.map((e) => e['event_type'] as String).toList();
}

class FakeContextProvider implements DeviceContextProvider {
  FakeContextProvider({this.build = '1', this.version = '1.0.0'});
  final String build;
  final String version;

  @override
  Future<DeviceContext> load() async => DeviceContext(
        platform: 'iOS',
        osName: 'ios',
        osVersion: '18.0',
        deviceBrand: 'Apple',
        deviceManufacturer: 'Apple',
        deviceModel: 'iPhone16,1',
        versionName: version,
        buildNumber: build,
        language: 'en',
      );
}

class SilentLoggerProvider implements LoggerProvider {
  @override
  Logger getLogger(String instanceName) => ConsoleLogger(logMode: LogMode.off);
}

/// Shared persistent state, simulating app restarts.
class Device {
  final InMemoryKeyValueStore store = InMemoryKeyValueStore();

  Future<Amplitude> launch(
    FakeHttpClient http, {
    Set<AutocaptureOption> autocapture = const {AutocaptureOption.sessions},
    String build = '1',
    TrackingOptions? trackingOptions,
  }) {
    final storage = KeyValueStorageProvider(() => store);
    return Amplitude.create(
      Configuration(
        apiKey: 'key',
        httpClient: http,
        loggerProvider: SilentLoggerProvider(),
        storageProvider: storage,
        identifyInterceptStorageProvider: storage,
        identityStorageProvider: KeyValueIdentityStorageProvider(() => store),
        autocapture: autocapture,
        trackingOptions: trackingOptions,
        flushEventsOnClose: false,
      ),
      deviceContextProvider: FakeContextProvider(build: build),
    );
  }
}

const int minTime = Configuration.defaultMinTimeBetweenSessionsMillis;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHttpClient http;
  late Device device;
  setUp(() {
    http = FakeHttpClient();
    device = Device();
  });

  test('starts a session on launch and numbers events', () async {
    final amplitude = await device.launch(http);
    amplitude
      ..track('a')
      ..track('b');
    await amplitude.flush();

    expect(http.types, ['session_start', 'a', 'b']);
    final sessionId = amplitude.sessionId;
    expect(sessionId, greaterThan(0));
    expect(http.events.map((e) => e['session_id']).toSet(), {sessionId});
    expect(http.events.map((e) => e['event_id']), [1, 2, 3]);
  });

  test('adds device context and a persistent device id', () async {
    final amplitude = await device.launch(http);
    amplitude.track('a');
    await amplitude.flush();
    final event = http.events.last;
    expect(event['platform'], 'iOS');
    expect(event['os_name'], 'ios');
    expect(event['os_version'], '18.0');
    expect(event['device_model'], 'iPhone16,1');
    expect(event['version_name'], '1.0.0');
    expect(event['language'], 'en');
    expect(event['library'], 'amplitude-sdk-flutter/0.1.0');
    expect(event['device_id'], endsWith('R'));
    final deviceId = amplitude.getDeviceId();
    await amplitude.shutdown();

    final relaunched = await device.launch(http);
    expect(relaunched.getDeviceId(), deviceId);
  });

  test('respects tracking options', () async {
    final amplitude = await device.launch(http, trackingOptions: TrackingOptions()..disableDeviceModel()..disableIpAddress());
    amplitude.track('a');
    await amplitude.flush();
    expect(http.events.last.containsKey('device_model'), isFalse);
    expect(http.events.last.containsKey('ip'), isFalse);
  });

  test('starts a new session after the app was in the background long enough', () async {
    final amplitude = await device.launch(http);
    final lifecycle = amplitude.findPlugin<FlutterLifecyclePlugin>()!;
    final first = amplitude.sessionId;
    final background = first + 1000;
    lifecycle.onAppBackground(background);

    // Within the limit: same session.
    amplitude.track('soon', options: EventOptions(timestamp: background + minTime - 1));
    await amplitude.flush();
    expect(amplitude.sessionId, first);

    // Past the limit since the last event: new session.
    final late = background + 2 * minTime + 10;
    amplitude.track('late', options: EventOptions(timestamp: late));
    await amplitude.flush();
    expect(http.types, ['session_start', 'soon', 'session_end', 'session_start', 'late']);
    expect(amplitude.sessionId, late);
    expect(http.events[2]['session_id'], first);
  });

  test('foreground within the limit keeps the session; after it starts a new one', () async {
    final amplitude = await device.launch(http);
    final lifecycle = amplitude.findPlugin<FlutterLifecyclePlugin>()!;
    final first = amplitude.sessionId;

    lifecycle.onAppBackground(first + 10);
    lifecycle.onAppForeground(first + 20);
    await amplitude.flush();
    expect(amplitude.sessionId, first);

    lifecycle.onAppBackground(first + 30);
    lifecycle.onAppForeground(first + 30 + minTime + 1);
    await amplitude.flush();
    expect(amplitude.sessionId, first + 30 + minTime + 1);
    expect(http.types, ['session_start', 'session_end', 'session_start']);
  });

  test('events in the foreground never start a new session', () async {
    final amplitude = await device.launch(http);
    final first = amplitude.sessionId;
    amplitude.track('much later', options: EventOptions(timestamp: first + 10 * minTime));
    await amplitude.flush();
    expect(amplitude.sessionId, first);
  });

  test('restores session and event ids after a restart', () async {
    final amplitude = await device.launch(http);
    amplitude.track('a');
    await amplitude.flush();
    final session = amplitude.sessionId;
    await amplitude.shutdown();

    final relaunched = await device.launch(http);
    relaunched.track('b');
    await relaunched.flush();
    expect(relaunched.sessionId, session, reason: 'relaunch within the limit keeps the session');
    expect(http.events.last['event_type'], 'b');
    expect(http.events.last['event_id'], 3);
  });

  test('does not track session events without the sessions option', () async {
    final amplitude = await device.launch(http, autocapture: {});
    amplitude.track('a');
    await amplitude.flush();
    expect(http.types, ['a']);
    expect(amplitude.sessionId, greaterThan(0), reason: 'sessions are still tracked');
  });

  test('tracks install, open, background and update', () async {
    final amplitude = await device.launch(http, autocapture: {AutocaptureOption.appLifecycles});
    final lifecycle = amplitude.findPlugin<FlutterLifecyclePlugin>()!;
    final now = DateTime.now().millisecondsSinceEpoch;
    lifecycle.onAppBackground(now);
    lifecycle.onAppForeground(now + 1);
    await amplitude.flush();
    expect(http.types, [
      '[Amplitude] Application Installed',
      '[Amplitude] Application Opened',
      '[Amplitude] Application Backgrounded',
      '[Amplitude] Application Opened',
    ]);
    expect(http.events[0]['event_properties'], {'[Amplitude] Version': '1.0.0', '[Amplitude] Build': '1'});
    expect((http.events[1]['event_properties'] as Map)['[Amplitude] From Background'], false);
    expect((http.events[3]['event_properties'] as Map)['[Amplitude] From Background'], true);
    await amplitude.shutdown();

    http.events.clear();
    final updated = await device.launch(http, autocapture: {AutocaptureOption.appLifecycles}, build: '2');
    await updated.flush();
    expect(http.types.first, '[Amplitude] Application Updated');
    expect(http.events.first['event_properties'], {
      '[Amplitude] Previous Version': '1.0.0',
      '[Amplitude] Previous Build': '1',
      '[Amplitude] Version': '1.0.0',
      '[Amplitude] Build': '2',
    });
  });

  test('navigator observer tracks screen views', () async {
    final amplitude = await device.launch(http, autocapture: {AutocaptureOption.screenViews});
    final observer = AmplitudeNavigatorObserver(amplitude);
    PageRoute<void> route([String? name]) =>
        PageRouteBuilder<void>(pageBuilder: (_, _, _) => const SizedBox(), settings: RouteSettings(name: name));
    final home = route('/home');
    final details = route('/details');
    final unnamed = route();
    observer
      ..didPush(home, null)
      ..didPush(details, home)
      ..didPop(details, home)
      ..didPush(unnamed, home);
    await amplitude.flush();
    expect(http.events.map((e) => (e['event_properties'] as Map)['[Amplitude] Screen Name']), ['/home', '/details', '/home']);
  });

  test('notifies plugins of session changes', () async {
    final amplitude = await device.launch(http);
    final plugin = _SessionPlugin();
    amplitude.add(plugin);
    final lifecycle = amplitude.findPlugin<FlutterLifecyclePlugin>()!;
    lifecycle.onAppBackground(amplitude.sessionId + 1);
    lifecycle.onAppForeground(amplitude.sessionId + minTime + 10);
    await amplitude.flush();
    expect(plugin.sessions, [amplitude.sessionId]);
  });
}

class _SessionPlugin extends Plugin {
  final List<int> sessions = [];
  @override
  PluginType get type => PluginType.observe;
  @override
  void onSessionIdChanged(int sessionId) => sessions.add(sessionId);
}
