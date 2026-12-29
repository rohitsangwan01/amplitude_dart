import 'package:amplitude_dart/amplitude_dart.dart' as core;
import 'package:flutter/widgets.dart';

import 'amplitude.dart';
import 'configuration.dart';

/// Returns the screen name for [route], or `null` to skip it.
typedef ScreenNameExtractor = String? Function(Route<dynamic> route);

/// Tracks `[Amplitude] Screen Viewed` when routes change. The Flutter
/// equivalent of Android's activity screen views.
///
/// Requires [AutocaptureOption.screenViews].
///
/// ```dart
/// MaterialApp(navigatorObservers: [AmplitudeNavigatorObserver(amplitude)]);
/// ```
class AmplitudeNavigatorObserver extends NavigatorObserver {
  AmplitudeNavigatorObserver(
    this.amplitude, {
    this.nameExtractor = defaultNameExtractor,
    this.routeFilter = defaultRouteFilter,
  });

  final Amplitude amplitude;
  final ScreenNameExtractor nameExtractor;

  /// Which routes count as screens. Defaults to [PageRoute]s.
  final bool Function(Route<dynamic> route) routeFilter;

  static String? defaultNameExtractor(Route<dynamic> route) => route.settings.name;

  static bool defaultRouteFilter(Route<dynamic> route) => route is PageRoute;

  void _track(Route<dynamic>? route) {
    if (route == null || !routeFilter(route)) return;
    if (!amplitude.configuration.autocapture.contains(AutocaptureOption.screenViews)) return;
    final name = nameExtractor(route);
    if (name == null || name.isEmpty) return;
    amplitude.track(core.EventTypes.screenViewed, eventProperties: {core.EventProperties.screenName: name});
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _track(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) => _track(newRoute);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _track(previousRoute);
}
