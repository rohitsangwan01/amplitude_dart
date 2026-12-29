import 'analytics_response.dart';

/// Reacts to an upload response for one batch of events.
///
/// [events] is the batch handle from `Storage.readEventsContent`.
abstract class ResponseHandler {
  /// Returns `true` if the upload should be retried with backoff, `false` if
  /// it should not, and `null` on success.
  Future<bool?> handle(AnalyticsResponse response, Object events, String eventsString) async {
    switch (response) {
      case SuccessResponse():
        await handleSuccessResponse(response, events, eventsString);
        return null;
      case BadRequestResponse():
        return handleBadRequestResponse(response, events, eventsString);
      case PayloadTooLargeResponse():
        await handlePayloadTooLargeResponse(response, events, eventsString);
        return true;
      case TooManyRequestsResponse():
        await handleTooManyRequestsResponse(response, events, eventsString);
        return true;
      case TimeoutResponse():
        await handleTimeoutResponse(response, events, eventsString);
        return true;
      case FailedResponse():
        await handleFailedResponse(response, events, eventsString);
        return true;
    }
  }

  Future<void> handleSuccessResponse(SuccessResponse response, Object events, String eventsString);
  Future<bool> handleBadRequestResponse(BadRequestResponse response, Object events, String eventsString);
  Future<void> handlePayloadTooLargeResponse(PayloadTooLargeResponse response, Object events, String eventsString);
  Future<void> handleTooManyRequestsResponse(TooManyRequestsResponse response, Object events, String eventsString);
  Future<void> handleTimeoutResponse(TimeoutResponse response, Object events, String eventsString);
  Future<void> handleFailedResponse(FailedResponse response, Object events, String eventsString);
}
