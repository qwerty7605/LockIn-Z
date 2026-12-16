import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Lets recording go on while the app is in the background.
///
/// Android silences the microphone of apps in the background unless they
/// run a foreground service, which shows a notification while it runs: the
/// app's own `RecordingService`. iOS keeps recording through the `audio`
/// background mode in `Info.plist`, so needs nothing here.
class BackgroundRecording {
  const BackgroundRecording();

  static const _channel = MethodChannel('lockin_z/background_recording');

  /// Starts the service. Recording still works while the app is open if it
  /// can't start, so errors are only reported.
  Future<void> start() => _call('start');

  /// Says in the notification that recording is paused, or recording
  /// again.
  Future<void> pause() => _call('pause');
  Future<void> resume() => _call('resume');

  Future<void> stop() => _call('stop');

  Future<void> _call(String method) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>(method);
    } on Exception catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'recording',
          context: ErrorDescription('running the recording service'),
        ),
      );
    }
  }
}
