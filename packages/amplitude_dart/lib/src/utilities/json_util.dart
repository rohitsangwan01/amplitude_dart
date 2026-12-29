import 'dart:convert';

import '../constants.dart';
import '../events/base_event.dart';
import '../events/plan.dart';

/// Deep-copies a JSON-like map so nested maps and lists are not shared with the caller.
Map<String, Object?> deepCopyMap(Map<String, Object?> source) =>
    source.map((key, value) => MapEntry(key, deepCopyValue(value)));

/// Deep-copies maps and lists, leaving other values as they are.
Object? deepCopyValue(Object? value) {
  if (value is Map) {
    return value.map((k, v) => MapEntry(k.toString(), deepCopyValue(v)));
  }
  if (value is Iterable && value is! String) {
    return value.map(deepCopyValue).toList();
  }
  return value;
}

/// Converts arbitrary values to JSON-encodable values.
Object? toJsonValue(Object? value) {
  if (value == null || value is String || value is bool || value is int) return value;
  if (value is double) return value.isFinite ? value : value.toString();
  if (value is num) return value;
  if (value is Map) {
    return value.map((k, v) => MapEntry(k.toString(), toJsonValue(v)));
  }
  if (value is Iterable) return value.map(toJsonValue).toList();
  if (value is DateTime) return value.toIso8601String();
  if (value is Enum) return value.name;
  return value.toString();
}

/// JSON helpers for events, ported from `JSONUtil.kt`.
abstract final class JsonUtil {
  static Map<String, Object?> eventToJson(BaseEvent event) {
    final json = <String, Object?>{'event_type': event.eventType};
    void add(String key, Object? value) {
      if (value != null) json[key] = value;
    }

    add('user_id', event.userId);
    add('device_id', event.deviceId);
    add('time', event.timestamp);
    add('event_properties', truncateMap(_props(event.eventProperties)));
    add('user_properties', truncateMap(_props(event.userProperties)));
    add('groups', truncateMap(_props(event.groups)));
    add('group_properties', truncateMap(_props(event.groupProperties)));
    add('app_version', event.appVersion);
    add('platform', event.platform);
    add('os_name', event.osName);
    add('os_version', event.osVersion);
    add('device_brand', event.deviceBrand);
    add('device_manufacturer', event.deviceManufacturer);
    add('device_model', event.deviceModel);
    add('carrier', event.carrier);
    add('country', event.country);
    add('region', event.region);
    add('city', event.city);
    add('dma', event.dma);
    add('language', event.language);
    add('price', event.price);
    add('quantity', event.quantity);
    add('revenue', event.revenue);
    add('productId', event.productId);
    add('revenueType', event.revenueType);
    add('currency', event.currency);
    add('location_lat', event.locationLat);
    add('location_lng', event.locationLng);
    add('ip', event.ip);
    add('version_name', event.versionName);
    add('idfa', event.idfa);
    add('idfv', event.idfv);
    add('adid', event.adid);
    add('android_id', event.androidId);
    add('event_id', event.eventId);
    add('session_id', event.sessionId);
    add('insert_id', event.insertId);
    add('library', event.library);
    add('partner_id', event.partnerId);
    add('android_app_set_id', event.appSetId);
    if (event.plan != null) json['plan'] = event.plan!.toJson();
    if (event.ingestionMetadata != null) json['ingestion_metadata'] = event.ingestionMetadata!.toJson();
    return json;
  }

  static Map<String, Object?> _props(Map<String, Object?>? props) =>
      props == null ? <String, Object?>{} : toJsonValue(props) as Map<String, Object?>;

  static BaseEvent eventFromJson(Map<String, Object?> json) {
    String? s(String key) => json[key] as String?;
    int? i(String key) => (json[key] as num?)?.toInt();
    double? d(String key) => (json[key] as num?)?.toDouble();
    Map<String, Object?>? m(String key) {
      final value = json[key];
      return value is Map ? (deepCopyValue(value) as Map<String, Object?>) : null;
    }

    return BaseEvent(eventType: json['event_type'] as String)
      ..userId = s('user_id')
      ..deviceId = s('device_id')
      ..timestamp = i('time')
      ..eventProperties = m('event_properties')
      ..userProperties = m('user_properties')
      ..groups = m('groups')
      ..groupProperties = m('group_properties')
      ..appVersion = s('app_version')
      ..platform = s('platform')
      ..osName = s('os_name')
      ..osVersion = s('os_version')
      ..deviceBrand = s('device_brand')
      ..deviceManufacturer = s('device_manufacturer')
      ..deviceModel = s('device_model')
      ..carrier = s('carrier')
      ..country = s('country')
      ..region = s('region')
      ..city = s('city')
      ..dma = s('dma')
      ..language = s('language')
      ..price = d('price')
      ..quantity = i('quantity')
      ..revenue = d('revenue')
      ..productId = s('productId')
      ..revenueType = s('revenueType')
      ..currency = s('currency')
      ..locationLat = d('location_lat')
      ..locationLng = d('location_lng')
      ..ip = s('ip')
      ..versionName = s('version_name')
      ..idfa = s('idfa')
      ..idfv = s('idfv')
      ..adid = s('adid')
      ..androidId = s('android_id')
      ..appSetId = s('android_app_set_id')
      ..eventId = i('event_id')
      ..sessionId = i('session_id')
      ..insertId = s('insert_id')
      ..library = s('library')
      ..partnerId = s('partner_id')
      ..plan = m('plan') == null ? null : Plan.fromJson(m('plan')!)
      ..ingestionMetadata = m('ingestion_metadata') == null ? null : IngestionMetadata.fromJson(m('ingestion_metadata')!);
  }

  static String eventToString(BaseEvent event) => jsonEncode(eventToJson(event));

  /// Encodes [events] as a JSON array, or `""` when empty (same as Kotlin).
  static String eventsToString(List<BaseEvent> events) =>
      events.isEmpty ? '' : jsonEncode(events.map(eventToJson).toList());

  /// Parses a JSON array of events.
  static List<BaseEvent> eventsFromString(String value) => (jsonDecode(value) as List<Object?>)
      .map((e) => eventFromJson((e as Map).cast<String, Object?>()))
      .toList();

  /// Truncates strings to [Constants.maxStringLength] and throws if the map has too many keys.
  static Map<String, Object?> truncateMap(Map<String, Object?> map) {
    if (map.length > Constants.maxPropertyKeys) {
      throw ArgumentError('Too many properties (more than ${Constants.maxPropertyKeys}) in JSON');
    }
    return map.map((key, value) => MapEntry(key, _truncate(value)));
  }

  static Object? _truncate(Object? value) {
    if (value is String) {
      return value.length <= Constants.maxStringLength ? value : value.substring(0, Constants.maxStringLength);
    }
    if (value is Map<String, Object?>) return truncateMap(value);
    if (value is List) return value.map(_truncate).toList();
    return value;
  }
}
