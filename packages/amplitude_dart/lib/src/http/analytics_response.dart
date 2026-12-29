import 'dart:convert';

import '../events/base_event.dart';

/// HTTP status groups the SDK reacts to.
enum HttpStatus {
  success(200, 299),
  badRequest(400, 400),
  timeout(408, 408),
  payloadTooLarge(413, 413),
  tooManyRequests(429, 429),
  failed(500, 599);

  const HttpStatus(this.statusCode, this.upper);
  final int statusCode;
  final int upper;

  bool contains(int code) => code >= statusCode && code <= upper;
}

/// Parsed upload response. Port of `AnalyticsResponse.kt`.
sealed class AnalyticsResponse {
  const AnalyticsResponse(this.status);
  final HttpStatus status;

  static AnalyticsResponse create(int responseCode, String? responseBody) {
    final body = _parse(responseBody);
    if (HttpStatus.success.contains(responseCode)) return SuccessResponse();
    if (HttpStatus.badRequest.contains(responseCode)) return BadRequestResponse(body);
    if (HttpStatus.payloadTooLarge.contains(responseCode)) return PayloadTooLargeResponse(body);
    if (HttpStatus.tooManyRequests.contains(responseCode)) return TooManyRequestsResponse(body);
    if (HttpStatus.timeout.contains(responseCode)) return TimeoutResponse();
    return FailedResponse(body);
  }

  static Map<String, Object?> _parse(String? body) {
    if (body == null || body.isEmpty) return {};
    try {
      final decoded = jsonDecode(body);
      return decoded is Map ? decoded.cast<String, Object?>() : {};
    } catch (_) {
      return {};
    }
  }
}

String _error(Map<String, Object?> json) => json['error']?.toString() ?? '';

Set<int> _indices(Object? value) => value is List ? value.whereType<num>().map((e) => e.toInt()).toSet() : {};

Set<String> _keys(Object? value) => value is Map ? value.keys.map((e) => e.toString()).toSet() : {};

/// Collects every index in a `{field: [indices]}` map.
Set<int> _collectIndices(Object? value) =>
    value is Map ? value.values.expand((v) => _indices(v)).toSet() : {};

class SuccessResponse extends AnalyticsResponse {
  SuccessResponse() : super(HttpStatus.success);
}

class BadRequestResponse extends AnalyticsResponse {
  BadRequestResponse(Map<String, Object?> json)
      : error = _error(json),
        _invalid = _collectIndices(json['events_with_invalid_fields']),
        _missing = _collectIndices(json['events_with_missing_fields']),
        _invalidIdLengths = _collectIndices(json['events_with_invalid_id_lengths']),
        _silencedEvents = _indices(json['silenced_events']),
        _silencedDevices = (json['silenced_devices'] is List)
            ? (json['silenced_devices'] as List).map((e) => e.toString()).toSet()
            : {},
        super(HttpStatus.badRequest);

  final String error;
  final Set<int> _invalid;
  final Set<int> _missing;

  /// Events whose `user_id` / `device_id` is shorter than `min_id_length`
  /// (default 5). Not read by Amplitude-Kotlin; Amplitude-TypeScript drops them.
  final Set<int> _invalidIdLengths;
  final Set<int> _silencedEvents;
  final Set<String> _silencedDevices;

  Set<int> getEventIndicesToDrop() => {..._invalid, ..._missing, ..._invalidIdLengths, ..._silencedEvents};

  bool isEventSilenced(BaseEvent event) => event.deviceId != null && _silencedDevices.contains(event.deviceId);

  bool isInvalidApiKeyResponse() => error.toLowerCase().contains('invalid api key');
}

class PayloadTooLargeResponse extends AnalyticsResponse {
  PayloadTooLargeResponse(Map<String, Object?> json)
      : error = _error(json),
        super(HttpStatus.payloadTooLarge);
  final String error;
}

class TooManyRequestsResponse extends AnalyticsResponse {
  TooManyRequestsResponse(Map<String, Object?> json)
      : error = _error(json),
        _quotaUsers = _keys(json['exceeded_daily_quota_users']),
        _quotaDevices = _keys(json['exceeded_daily_quota_devices']),
        throttledEvents = _indices(json['throttled_events']),
        throttledUsers = _keys(json['throttled_users']),
        throttledDevices = _keys(json['throttled_devices']),
        super(HttpStatus.tooManyRequests);

  final String error;
  final Set<String> _quotaUsers;
  final Set<String> _quotaDevices;
  final Set<int> throttledEvents;
  final Set<String> throttledUsers;
  final Set<String> throttledDevices;

  bool isEventExceedDailyQuota(BaseEvent event) =>
      (event.userId != null && _quotaUsers.contains(event.userId)) ||
      (event.deviceId != null && _quotaDevices.contains(event.deviceId));
}

class TimeoutResponse extends AnalyticsResponse {
  TimeoutResponse() : super(HttpStatus.timeout);
}

class FailedResponse extends AnalyticsResponse {
  FailedResponse(Map<String, Object?> json)
      : error = _error(json),
        super(HttpStatus.failed);
  final String error;
}
