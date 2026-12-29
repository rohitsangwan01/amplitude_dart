import 'dart:async';

import '../amplitude.dart';
import '../events/base_event.dart';
import '../platform/event_pipeline.dart';
import '../platform/identify_interceptor.dart';
import '../platform/plugin.dart';

/// The destination that uploads events to Amplitude.
class AmplitudeDestination extends DestinationPlugin {
  late EventPipeline pipeline;
  late IdentifyInterceptor identifyInterceptor;

  @override
  String? get name => 'amplitude-destination';

  @override
  void setup(Amplitude amplitude) {
    super.setup(amplitude);
    pipeline = EventPipeline(amplitude)..start();
    identifyInterceptor = IdentifyInterceptor(amplitude.identifyInterceptStorage, amplitude, enqueuePipeline);
  }

  @override
  void teardown() => pipeline.stop();

  @override
  BaseEvent? track(BaseEvent payload) => _enqueue(payload);
  @override
  IdentifyEvent? identify(IdentifyEvent payload) => _enqueue(payload);
  @override
  GroupIdentifyEvent? groupIdentify(GroupIdentifyEvent payload) => _enqueue(payload);
  @override
  RevenueEvent? revenue(RevenueEvent payload) => _enqueue(payload);

  @override
  Future<void> flush() async {
    await identifyInterceptor.transferInterceptedIdentify();
    await pipeline.flush();
  }

  T _enqueue<T extends BaseEvent>(T event) {
    if (!event.isValid()) {
      amplitude.logger
          .warn('Event is invalid for missing information like userId and deviceId. Dropping event: ${event.eventType}');
      return event;
    }
    unawaited(identifyInterceptor.interceptAndEnqueue(event));
    return event;
  }

  void enqueuePipeline(BaseEvent event) => pipeline.put(event);
}
