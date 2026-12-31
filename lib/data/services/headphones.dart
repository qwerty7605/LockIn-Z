import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The phone's headphones, with a wire or without.
class Headphones {
  const Headphones();

  /// Says when they come off, run out or lose their connection, just before
  /// what plays would go on from the loudspeaker.
  ///
  /// On Android it comes from our own `Headphones.kt`: audio_session only
  /// hears of it while it has the phone's sound to itself, and that would
  /// pause what other apps play.
  Stream<void> get cameOff => defaultTargetPlatform == TargetPlatform.android
      ? const EventChannel('lockin_z/headphones').receiveBroadcastStream()
      : Stream.fromFuture(AudioSession.instance)
            .asyncExpand((session) => session.becomingNoisyEventStream);
}
