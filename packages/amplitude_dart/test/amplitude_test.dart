import 'package:amplitude_dart/amplitude_dart.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late FakeHttpClient http;
  setUp(() => http = FakeHttpClient());

  test('tracks events with context fields', () async {
    final amplitude = Amplitude(testConfig(http, deviceId: 'device-1'));
    amplitude
      ..setUserId('user-1')
      ..track('Button Clicked', eventProperties: {'color': 'red'});
    await amplitude.flush();

    expect(http.uploads, hasLength(1));
    final event = http.allEvents.single;
    expect(event['event_type'], 'Button Clicked');
    expect(event['user_id'], 'user-1');
    expect(event['device_id'], 'device-1');
    expect(event['event_properties'], {'color': 'red'});
    expect(event['library'], 'amplitude-dart/${Constants.sdkVersion}');
    expect(event['ip'], r'$remote');
    expect(event['insert_id'], isA<String>());
    expect(event['time'], isA<int>());
  });

  test('buffers events tracked before build', () async {
    final amplitude = Amplitude(testConfig(http, deviceId: 'd'))..track('early');
    await amplitude.flush();
    expect(http.allEvents.map((e) => e['event_type']), ['early']);
  });

  test('copies caller maps', () async {
    final props = <String, Object?>{
      'nested': {'a': 1}
    };
    final amplitude = Amplitude(testConfig(http, deviceId: 'd'))..track('e', eventProperties: props);
    (props['nested'] as Map)['a'] = 2;
    await amplitude.flush();
    expect(http.allEvents.single['event_properties'], {
      'nested': {'a': 1}
    });
  });

  test('drops events when opted out and with empty type', () async {
    final amplitude = Amplitude(testConfig(http, deviceId: 'd'));
    await amplitude.isBuilt;
    final plugin = RecordingPlugin(PluginType.utility);
    amplitude.add(plugin);
    amplitude
      ..optOut = true
      ..track('ignored')
      ..optOut = false
      ..track('')
      ..track('kept');
    await amplitude.flush();
    expect(http.allEvents.map((e) => e['event_type']), ['kept']);
    expect(plugin.calls, ['optOut:true', 'optOut:false']);
  });

  test('drops events without user or device id', () async {
    final amplitude = Amplitude(testConfig(http))..track('no ids');
    await amplitude.flush();
    expect(http.uploads, isEmpty);
  });

  test('runs plugins in order and lets them drop events', () async {
    final amplitude = Amplitude(testConfig(http, deviceId: 'd'));
    final order = <String>[];
    amplitude
      ..add(_FnPlugin(PluginType.enrichment, (e) {
        order.add('enrichment');
        return e.eventType == 'drop' ? null : e;
      }))
      ..add(_FnPlugin(PluginType.before, (e) {
        order.add('before');
        return e;
      }));
    amplitude
      ..track('keep')
      ..track('drop');
    await amplitude.flush();
    expect(order, ['before', 'enrichment', 'before', 'enrichment']);
    expect(http.allEvents.map((e) => e['event_type']), ['keep']);
    expect(amplitude.findPlugin<AmplitudeDestination>(), isNotNull);
    expect(amplitude.plugin('amplitude-destination'), isA<AmplitudeDestination>());
  });

  test('ignores a second plugin with the same name', () async {
    final amplitude = Amplitude(testConfig(http, deviceId: 'd'));
    await amplitude.isBuilt;
    final before = amplitude.plugins<AmplitudeDestination>().length;
    amplitude.add(AmplitudeDestination());
    expect(amplitude.plugins<AmplitudeDestination>(), hasLength(before));
  });

  test('notifies identity callbacks only on change', () async {
    final amplitude = Amplitude(testConfig(http, deviceId: 'd'));
    await amplitude.isBuilt;
    final plugin = RecordingPlugin();
    amplitude.add(plugin);
    amplitude
      ..setUserId('a')
      ..setUserId('a')
      ..setDeviceId('d2');
    expect(plugin.calls, ['userId:a', 'identity:a', 'deviceId:d2', 'identity:a']);
  });

  test('reset clears user and rotates device id', () async {
    final amplitude = Amplitude(testConfig(http, deviceId: 'd'));
    await amplitude.isBuilt;
    final plugin = RecordingPlugin();
    amplitude
      ..add(plugin)
      ..setUserId('a')
      ..identify(Identify()..set('k', 'v'));
    plugin.calls.clear();
    amplitude.reset();
    expect(amplitude.getUserId(), isNull);
    expect(amplitude.getDeviceId(), isNot('d'));
    expect(amplitude.getDeviceId(), endsWith('R'));
    expect(amplitude.identity.userProperties, isEmpty);
    expect(plugin.calls.first, 'userId:null');
    expect(plugin.calls.last, 'reset');
  });

  test('identify updates local user properties', () async {
    final amplitude = Amplitude(testConfig(http, deviceId: 'd'));
    amplitude.identify(Identify()
      ..set('plan', 'pro')
      ..set('x', 1));
    amplitude.identify(Identify()..unset('x'));
    expect(amplitude.identity.userProperties, {'plan': 'pro'});
    amplitude.identify(Identify()..add('count', 1), options: EventOptions(userId: 'opt-user'));
    expect(amplitude.getUserId(), 'opt-user');
  });

  test('setIdentity uploads new user properties', () async {
    final amplitude = Amplitude(testConfig(http));
    amplitude.setIdentity(userId: 'u', deviceId: 'd', userProperties: {'a': 1});
    await amplitude.flush();
    final event = http.allEvents.single;
    expect(event['event_type'], r'$identify');
    expect(event['user_properties'], {
      r'$set': {'a': 1}
    });
  });

  test('group identify, setGroup and revenue', () async {
    final amplitude = Amplitude(testConfig(http, deviceId: 'd'));
    amplitude
      ..groupIdentify('org', 'acme', Identify()..set('size', 10))
      ..setGroup('team', ['a', 'b'])
      ..revenue(Revenue()..price = 1.0)
      ..revenue(Revenue());
    await amplitude.flush();
    final events = http.allEvents;
    expect(events.map((e) => e['event_type']), [r'$groupidentify', r'$identify', 'revenue_amount']);
    expect(events[0]['groups'], {'org': 'acme'});
    expect(events[0]['group_properties'], {
      r'$set': {'size': 10}
    });
    expect(events[1]['groups'], {
      'team': ['a', 'b']
    });
  });

  test('event callbacks receive the upload status', () async {
    final results = <(String, int)>[];
    final config = testConfig(http, deviceId: 'd')..callback = (e, status, _) => results.add((e.eventType, status));
    final amplitude = Amplitude(config);
    amplitude.trackEvent(BaseEvent(eventType: 'cb'), callback: (e, status, _) => results.add(('own', status)));
    await amplitude.flush();
    expect(results, [('cb', 200), ('own', 200)]);
  });

  test('rejects an invalid configuration', () {
    expect(() => Amplitude(Configuration(apiKey: '')), throwsArgumentError);
  });

  test('persists identity across instances', () async {
    final store = InMemoryKeyValueStore();
    final provider = KeyValueIdentityStorageProvider(() => store);
    final first = Amplitude(testConfig(http, identityStorageProvider: provider));
    first
      ..setUserId('persisted')
      ..setDeviceId('device');
    await first.shutdown();

    final second = Amplitude(testConfig(http, identityStorageProvider: provider));
    await second.isBuilt;
    expect(second.getUserId(), 'persisted');
    expect(second.getDeviceId(), 'device');
  });

  test('ids set before build win over persisted ones', () async {
    final store = InMemoryKeyValueStore({'amplitude.identity.test.user_id': 'old'});
    final amplitude =
        Amplitude(testConfig(http, identityStorageProvider: KeyValueIdentityStorageProvider(() => store)))
          ..setUserId('new');
    await amplitude.isBuilt;
    expect(amplitude.getUserId(), 'new');
  });
}

class _FnPlugin extends Plugin {
  _FnPlugin(this.type, this.fn);
  @override
  final PluginType type;
  final BaseEvent? Function(BaseEvent) fn;

  @override
  BaseEvent? execute(BaseEvent event) => fn(event);
}
