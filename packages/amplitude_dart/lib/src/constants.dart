/// SDK-wide constants, ported from `com.amplitude.core.Constants`.
abstract final class Constants {
  /// Server-side default for `min_id_length`.
  static const defaultMinIdLength = 5;
  static const String sdkLibrary = 'amplitude-dart';
  static const String sdkVersion = '0.1.0';

  static const String defaultApiHost = 'https://api2.amplitude.com/2/httpapi';
  static const String euDefaultApiHost = 'https://api.eu.amplitude.com/2/httpapi';
  static const String batchApiHost = 'https://api2.amplitude.com/batch';
  static const String euBatchApiHost = 'https://api.eu.amplitude.com/batch';

  static const String identifyEvent = r'$identify';
  static const String groupIdentifyEvent = r'$groupidentify';
  static const String revenueEvent = 'revenue_amount';

  static const int maxPropertyKeys = 1024;
  static const int maxStringLength = 1024;

  static const String startSessionEvent = 'session_start';
  static const String endSessionEvent = 'session_end';
}

/// Names of events tracked automatically by the SDK.
abstract final class EventTypes {
  static const String applicationInstalled = '[Amplitude] Application Installed';
  static const String applicationUpdated = '[Amplitude] Application Updated';
  static const String applicationOpened = '[Amplitude] Application Opened';
  static const String applicationBackgrounded = '[Amplitude] Application Backgrounded';
  static const String deepLinkOpened = '[Amplitude] Deep Link Opened';
  static const String screenViewed = '[Amplitude] Screen Viewed';
  static const String elementInteracted = '[Amplitude] Element Interacted';
  static const String networkTracking = '[Amplitude] Network Request';
  static const String rageClick = '[Amplitude] Rage Click';
  static const String deadClick = '[Amplitude] Dead Click';
}

/// Property names attached to automatically tracked events.
abstract final class EventProperties {
  static const String version = '[Amplitude] Version';
  static const String build = '[Amplitude] Build';
  static const String previousVersion = '[Amplitude] Previous Version';
  static const String previousBuild = '[Amplitude] Previous Build';
  static const String fromBackground = '[Amplitude] From Background';
  static const String linkUrl = '[Amplitude] Link URL';
  static const String linkReferrer = '[Amplitude] Link Referrer';
  static const String screenName = '[Amplitude] Screen Name';
}
