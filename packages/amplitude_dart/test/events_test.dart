import 'package:amplitude_dart/amplitude_dart.dart';
import 'package:test/test.dart';

void main() {
  group('Identify', () {
    test('builds operations', () {
      final identify = Identify()
        ..set('plan', 'pro')
        ..setOnce('first', true)
        ..add('logins', 2)
        ..append('tags', ['a'])
        ..prepend('p', 1)
        ..preInsert('pi', 'x')
        ..postInsert('po', 'y')
        ..remove('r', 'z')
        ..unset('gone');
      expect(identify.properties, {
        r'$set': {'plan': 'pro'},
        r'$setOnce': {'first': true},
        r'$add': {'logins': 2},
        r'$append': {
          'tags': ['a']
        },
        r'$prepend': {'p': 1},
        r'$preInsert': {'pi': 'x'},
        r'$postInsert': {'po': 'y'},
        r'$remove': {'r': 'z'},
        r'$unset': {'gone': '-'},
      });
    });

    test('ignores a property used twice and empty names', () {
      final identify = Identify()
        ..set('a', 1)
        ..add('a', 2)
        ..set('', 3);
      expect(identify.properties, {
        r'$set': {'a': 1}
      });
    });

    test('clearAll wipes and blocks other operations', () {
      final identify = Identify()
        ..set('a', 1)
        ..clearAll()
        ..set('b', 2);
      expect(identify.properties, {r'$clearAll': '-'});
    });

    test('properties is a deep copy', () {
      final identify = Identify()..set('a', 1);
      (identify.properties[r'$set'] as Map)['a'] = 99;
      expect((identify.properties[r'$set'] as Map)['a'], 1);
    });
  });

  group('Revenue', () {
    test('converts to event properties', () {
      final revenue = Revenue()
        ..productId = 'sku'
        ..price = 2.5
        ..quantity = 3
        ..revenueType = 'purchase'
        ..currency = 'USD'
        ..revenue = 7.5
        ..properties = {'k': 'v'}
        ..setReceipt('r', 's');
      final event = revenue.toRevenueEvent();
      expect(event.eventType, 'revenue_amount');
      expect(event.eventProperties, {
        'k': 'v',
        r'$productId': 'sku',
        r'$quantity': 3,
        r'$price': 2.5,
        r'$revenueType': 'purchase',
        r'$currency': 'USD',
        r'$receipt': 'r',
        r'$receiptSig': 's',
        r'$revenue': 7.5,
      });
    });

    test('is invalid without price and ignores bad values', () {
      final revenue = Revenue()
        ..quantity = 0
        ..productId = '';
      expect(revenue.isValid(), isFalse);
      expect(revenue.quantity, 1);
      expect(revenue.productId, isNull);
    });
  });

  group('JSON', () {
    test('round trips events with snake_case keys', () {
      final event = BaseEvent(eventType: 'e', eventProperties: {
        'n': {'x': 1}
      })
        ..userId = 'u'
        ..deviceId = 'd'
        ..timestamp = 1
        ..sessionId = 2
        ..eventId = 3
        ..insertId = 'i'
        ..appSetId = 'set'
        ..price = 1.5
        ..plan = const Plan(branch: 'main')
        ..ingestionMetadata = const IngestionMetadata(sourceName: 's');
      final json = event.toJson();
      expect(json['user_id'], 'u');
      expect(json['android_app_set_id'], 'set');
      expect(json['session_id'], 2);
      expect(json['plan'], {'branch': 'main'});
      expect(json['user_properties'], <String, Object?>{});
      final parsed = BaseEvent.fromJson(json);
      expect(parsed.toJson(), json);
    });

    test('truncates long strings and rejects too many keys', () {
      final long = 'x' * 2000;
      final event = BaseEvent(eventType: 'e', eventProperties: {
        'a': long,
        'list': [long],
        'map': {'b': long}
      });
      final props = event.toJson()['event_properties'] as Map;
      expect((props['a'] as String).length, Constants.maxStringLength);
      expect(((props['list'] as List).first as String).length, Constants.maxStringLength);
      expect(((props['map'] as Map)['b'] as String).length, Constants.maxStringLength);

      final tooMany = BaseEvent(eventType: 'e', eventProperties: {for (var i = 0; i < 1025; i++) '$i': i});
      expect(tooMany.toJson, throwsArgumentError);
    });

    test('converts non-JSON values', () {
      final event = BaseEvent(eventType: 'e', eventProperties: {
        'date': DateTime.utc(2024),
        'set': {1, 2},
        'nan': double.nan
      });
      expect(event.toJson()['event_properties'], {
        'date': '2024-01-01T00:00:00.000Z',
        'set': [1, 2],
        'nan': 'NaN'
      });
    });
  });

  test('mergeEventOptions copies non-null fields', () {
    final event = BaseEvent(eventType: 'e')..userId = 'keep';
    event.mergeEventOptions(EventOptions(deviceId: 'd', sessionId: 5, language: 'en'));
    expect(event.userId, 'keep');
    expect(event.deviceId, 'd');
    expect(event.sessionId, 5);
    expect(event.language, 'en');
  });

  test('server URLs and compression', () {
    final config = Configuration(apiKey: 'k');
    expect(config.getApiHost(), Constants.defaultApiHost);
    expect(config.shouldCompressUploadBody(), isTrue);
    config
      ..serverZone = ServerZone.eu
      ..useBatch = true;
    expect(config.getApiHost(), Constants.euBatchApiHost);
    config.serverUrl = 'https://proxy';
    expect(config.getApiHost(), 'https://proxy');
    expect(config.shouldCompressUploadBody(), isFalse);
    expect(Configuration(apiKey: ' ').isValid(), isFalse);
  });

  test('AnalyticsRequest body', () {
    final request = AnalyticsRequest(
      apiKey: 'k',
      events: '[]',
      minIdLength: 3,
      clientUploadTime: DateTime.utc(2024, 1, 2, 3, 4, 5, 678, 999),
    );
    expect(request.getBodyStr(),
        '{"api_key":"k","client_upload_time":"2024-01-02T03:04:05.678Z","events":[],"options":{"min_id_length":3}}');
  });
}
