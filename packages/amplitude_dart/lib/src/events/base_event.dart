import '../constants.dart';
import '../utilities/json_util.dart';
import 'plan.dart';

/// Callback invoked after an event upload attempt finishes.
///
/// [status] is the HTTP status code and [message] a human readable description.
typedef EventCallback = void Function(BaseEvent event, int status, String message);

/// Optional fields that can be attached to any event.
class EventOptions {
  EventOptions({
    this.userId,
    this.deviceId,
    this.timestamp,
    this.eventId,
    this.sessionId,
    this.insertId,
    this.locationLat,
    this.locationLng,
    this.appVersion,
    this.versionName,
    this.platform,
    this.osName,
    this.osVersion,
    this.deviceBrand,
    this.deviceManufacturer,
    this.deviceModel,
    this.carrier,
    this.country,
    this.region,
    this.city,
    this.dma,
    this.idfa,
    this.idfv,
    this.adid,
    this.appSetId,
    this.androidId,
    this.language,
    this.library,
    this.ip,
    this.plan,
    this.ingestionMetadata,
    this.revenue,
    this.price,
    this.quantity,
    this.productId,
    this.revenueType,
    this.currency,
    this.extra,
    this.callback,
    this.partnerId,
  });

  String? userId;
  String? deviceId;

  /// Event time in milliseconds since epoch.
  int? timestamp;
  int? eventId;
  int? sessionId;
  String? insertId;
  double? locationLat;
  double? locationLng;
  String? appVersion;
  String? versionName;
  String? platform;
  String? osName;
  String? osVersion;
  String? deviceBrand;
  String? deviceManufacturer;
  String? deviceModel;
  String? carrier;
  String? country;
  String? region;
  String? city;
  String? dma;
  String? idfa;
  String? idfv;
  String? adid;
  String? appSetId;
  String? androidId;
  String? language;
  String? library;
  String? ip;
  Plan? plan;
  IngestionMetadata? ingestionMetadata;
  double? revenue;
  double? price;
  int? quantity;
  String? productId;
  String? revenueType;
  String? currency;

  /// Extra data available to plugins. Not uploaded.
  Map<String, Object?>? extra;
  EventCallback? callback;
  String? partnerId;

  /// Number of times this event has been put on the upload pipeline.
  int attempts = 0;
}

/// An analytics event.
class BaseEvent extends EventOptions {
  BaseEvent({
    String? eventType,
    this.eventProperties,
    this.userProperties,
    this.groups,
    this.groupProperties,
  }) : eventType = eventType ?? '';

  String eventType;
  Map<String, Object?>? eventProperties;
  Map<String, Object?>? userProperties;
  Map<String, Object?>? groups;
  Map<String, Object?>? groupProperties;

  /// Copies every non-null field from [options] onto this event.
  void mergeEventOptions(EventOptions options) {
    if (options.userId != null) userId = options.userId;
    if (options.deviceId != null) deviceId = options.deviceId;
    if (options.timestamp != null) timestamp = options.timestamp;
    if (options.eventId != null) eventId = options.eventId;
    if (options.insertId != null) insertId = options.insertId;
    if (options.locationLat != null) locationLat = options.locationLat;
    if (options.locationLng != null) locationLng = options.locationLng;
    if (options.appVersion != null) appVersion = options.appVersion;
    if (options.versionName != null) versionName = options.versionName;
    if (options.platform != null) platform = options.platform;
    if (options.osName != null) osName = options.osName;
    if (options.osVersion != null) osVersion = options.osVersion;
    if (options.deviceBrand != null) deviceBrand = options.deviceBrand;
    if (options.deviceManufacturer != null) deviceManufacturer = options.deviceManufacturer;
    if (options.deviceModel != null) deviceModel = options.deviceModel;
    if (options.carrier != null) carrier = options.carrier;
    if (options.country != null) country = options.country;
    if (options.region != null) region = options.region;
    if (options.city != null) city = options.city;
    if (options.dma != null) dma = options.dma;
    if (options.idfa != null) idfa = options.idfa;
    if (options.idfv != null) idfv = options.idfv;
    if (options.adid != null) adid = options.adid;
    if (options.appSetId != null) appSetId = options.appSetId;
    if (options.androidId != null) androidId = options.androidId;
    if (options.language != null) language = options.language;
    if (options.library != null) library = options.library;
    if (options.ip != null) ip = options.ip;
    if (options.plan != null) plan = options.plan;
    if (options.ingestionMetadata != null) ingestionMetadata = options.ingestionMetadata;
    if (options.revenue != null) revenue = options.revenue;
    if (options.price != null) price = options.price;
    if (options.quantity != null) quantity = options.quantity;
    if (options.productId != null) productId = options.productId;
    if (options.revenueType != null) revenueType = options.revenueType;
    if (options.currency != null) currency = options.currency;
    if (options.extra != null) extra = options.extra;
    if (options.callback != null) callback = options.callback;
    if (options.partnerId != null) partnerId = options.partnerId;
    if (options.sessionId != null) sessionId = options.sessionId;
  }

  /// An event needs a user id or a device id to be uploaded.
  bool isValid() => userId != null || deviceId != null;

  /// Serializes the event to the HTTP API v2 JSON format.
  Map<String, Object?> toJson() => JsonUtil.eventToJson(this);

  /// Parses an event from the HTTP API v2 JSON format.
  static BaseEvent fromJson(Map<String, Object?> json) => JsonUtil.eventFromJson(json);

  @override
  String toString() => 'BaseEvent($eventType)';
}

/// An `$identify` event.
class IdentifyEvent extends BaseEvent {
  IdentifyEvent() : super(eventType: Constants.identifyEvent);
}

/// A `$groupidentify` event.
class GroupIdentifyEvent extends BaseEvent {
  GroupIdentifyEvent() : super(eventType: Constants.groupIdentifyEvent);

  @override
  bool isValid() => groups != null && groupProperties != null;
}

/// A `revenue_amount` event.
class RevenueEvent extends BaseEvent {
  RevenueEvent() : super(eventType: Constants.revenueEvent);
}
