import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../configuration.dart';
import '../logger.dart';
import 'analytics_response.dart';
import 'gzip_stub.dart' if (dart.library.io) 'gzip_io.dart';

/// Uploads a JSON array of events. Implement it to use a custom transport.
abstract class HttpClientInterface {
  Future<AnalyticsResponse> upload(String events, {String? diagnostics});
}

/// Builds the HTTP API v2 request body.
class AnalyticsRequest {
  AnalyticsRequest({
    required this.apiKey,
    required this.events,
    this.minIdLength,
    this.diagnostics,
    DateTime? clientUploadTime,
  }) : clientUploadTime = clientUploadTime ?? DateTime.now();

  final String apiKey;
  final String events;
  final int? minIdLength;
  final String? diagnostics;
  final DateTime clientUploadTime;

  /// Upload time as `yyyy-MM-ddTHH:mm:ss.SSSZ` in UTC.
  String get clientUploadTimeString {
    final iso = clientUploadTime.toUtc().toIso8601String();
    // toIso8601String may include microseconds; keep milliseconds only.
    final dot = iso.indexOf('.');
    return dot < 0 ? iso : '${iso.substring(0, dot + 4)}Z';
  }

  String getBodyStr() {
    final buffer = StringBuffer()
      ..write('{"api_key":${jsonEncode(apiKey)},"client_upload_time":"$clientUploadTimeString","events":')
      ..write(events);
    if (minIdLength != null) buffer.write(',"options":{"min_id_length":$minIdLength}');
    if (diagnostics != null) buffer.write(',"request_metadata":{"sdk":$diagnostics}');
    buffer.write('}');
    return buffer.toString();
  }
}

/// Default [HttpClientInterface] using `package:http`. Works on the VM and the web.
class HttpClient implements HttpClientInterface {
  HttpClient(this.configuration, this.logger, {http.Client? client}) : _client = client ?? http.Client();

  static const Duration timeout = Duration(seconds: 20);

  final Configuration configuration;
  final Logger logger;
  final http.Client _client;

  @override
  Future<AnalyticsResponse> upload(String events, {String? diagnostics}) async {
    final body = AnalyticsRequest(
      apiKey: configuration.apiKey,
      events: events,
      minIdLength: configuration.minIdLength,
      diagnostics: diagnostics,
    ).getBodyStr();
    final headers = <String, String>{
      'Content-Type': 'application/json; charset=utf-8',
      'Accept': 'application/json',
    };
    List<int> bytes = utf8.encode(body);
    if (configuration.shouldCompressUploadBody()) {
      try {
        final compressed = gzipCompress(bytes);
        if (compressed != null) {
          bytes = compressed;
          headers['Content-Encoding'] = 'gzip';
        }
      } catch (e) {
        logger.warn('Gzip compression failed, sending uncompressed: ${e.runtimeType}');
      }
    }
    final Uri url;
    try {
      url = Uri.parse(configuration.getApiHost());
    } on FormatException {
      logger.error('Attempted to use malformed URL');
      return AnalyticsResponse.create(400, null);
    }
    try {
      final response = await _client.post(url, headers: headers, body: bytes).timeout(timeout);
      return AnalyticsResponse.create(response.statusCode, response.body);
    } on TimeoutException {
      logger.error('Upload request timed out');
      return AnalyticsResponse.create(408, null);
    } catch (e) {
      logger.error('Request failed: ${e.runtimeType}');
      return AnalyticsResponse.create(500, null);
    }
  }
}
