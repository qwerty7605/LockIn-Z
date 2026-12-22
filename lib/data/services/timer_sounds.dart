import 'dart:math' as math;
import 'dart:typed_data';

import '../../domain/models/study_timer.dart';
import 'sound_making.dart';

/// How often the study timer's sounds are sampled: plenty for their
/// highest notes, at half the size of CD quality.
const timerSoundRate = 22050;

/// The name of [alarm]'s sound file among the Android app's raw resources,
/// without ".wav"; null for the phone's sound and for none.
String? alarmFileName(TimerAlarm alarm) => switch (alarm) {
  TimerAlarm.phone || TimerAlarm.silent => null,
  _ => 'timer_${alarm.name}',
};

/// The sound [alarm] plays as a mono 16-bit WAV file; null for the phone's
/// sound and for none. Made here rather than recorded, so it's the app's
/// own, and the same every time: the Android app keeps a copy of each as a
/// raw resource, for its notifications, made by `tool/make_timer_sounds.dart`.
Uint8List? makeTimerAlarm(TimerAlarm alarm) {
  final samples = switch (alarm) {
    TimerAlarm.phone || TimerAlarm.silent => null,
    TimerAlarm.chime => _chime(),
    TimerAlarm.bell => _bell(),
    TimerAlarm.wood => _wood(),
    TimerAlarm.beeps => _beeps(),
  };
  if (samples == null) return null;
  // The last notes fade out, so the sound doesn't end with a click.
  final fade = (0.3 * timerSoundRate).round();
  for (var i = 0; i < fade; i++) {
    samples[samples.length - 1 - i] *= 0.5 - 0.5 * math.cos(math.pi * i / fade);
  }
  return wavFile(normalized(samples, 0.8), timerSoundRate);
}

/// [samples] made as loud as [peak] at their loudest.
List<double> normalized(List<double> samples, double peak) {
  var loudest = 0.0;
  for (final sample in samples) {
    loudest = math.max(loudest, sample.abs());
  }
  final gain = loudest == 0 ? 0.0 : peak / loudest;
  return [for (final sample in samples) sample * gain];
}

/// [samples] made [level] loud on average, so sounds with sharp peaks,
/// like raindrops, aren't quieter than smooth ones. Peaks above 0.7 are
/// softened to stay under 1, as a WAV file can't hold more.
List<double> evenlyLoud(List<double> samples, double level) {
  var sum = 0.0;
  for (final sample in samples) {
    sum += sample * sample;
  }
  if (sum == 0) return samples;
  final gain = level / math.sqrt(sum / samples.length);
  const knee = 0.7;
  double soften(double x) {
    final size = x.abs();
    if (size <= knee) return x;
    final over = (size - knee) / (1 - knee);
    // tanh, which gently levels off at 1.
    final e = math.exp(-2 * over);
    return x.sign * (knee + (1 - knee) * (1 - e) / (1 + e));
  }

  return [for (final sample in samples) soften(sample * gain)];
}

/// A struck note at [at] seconds into [into]: partials at [ratios] of
/// [pitch] in hertz, each as loud as in [levels] and fading in the seconds
/// of [fades].
void _strike(
  Float64List into, {
  required double at,
  required double pitch,
  required List<double> ratios,
  required List<double> levels,
  required List<double> fades,
  double attack = 0.004,
}) {
  final start = (at * timerSoundRate).round();
  for (var i = start; i < into.length; i++) {
    final t = (i - start) / timerSoundRate;
    // A soft start, so it doesn't click.
    final rise = t < attack ? t / attack : 1.0;
    var sample = 0.0;
    for (var p = 0; p < ratios.length; p++) {
      final level = levels[p] * math.exp(-t / fades[p]);
      if (level < 1e-5) continue;
      sample += level * math.sin(2 * math.pi * pitch * ratios[p] * t);
    }
    into[i] += sample * rise;
  }
}

Float64List _silence(double seconds) =>
    Float64List((seconds * timerSoundRate).round());

/// Three soft notes going up, ringing like a glass.
Float64List _chime() {
  final sound = _silence(2.4);
  for (final (i, pitch) in [1046.5, 1318.5, 1568.0].indexed) {
    _strike(
      sound,
      at: i * 0.24,
      pitch: pitch,
      ratios: const [1, 2, 3],
      levels: const [1, 0.22, 0.06],
      fades: const [0.8, 0.35, 0.2],
    );
  }
  return sound;
}

/// A small bell struck twice, with the out-of-tune overtones bells have.
Float64List _bell() {
  final sound = _silence(3.4);
  for (final at in const [0.0, 1.3]) {
    _strike(
      sound,
      at: at,
      pitch: 587.3,
      ratios: const [0.5, 1, 1.183, 1.506, 2, 2.514, 2.662, 3.011],
      levels: const [0.35, 1, 0.45, 0.3, 0.28, 0.14, 0.1, 0.07],
      fades: const [1.6, 1.1, 0.8, 0.6, 0.5, 0.35, 0.3, 0.25],
      attack: 0.002,
    );
  }
  return sound;
}

/// Four quick notes on a wooden xylophone, played twice.
Float64List _wood() {
  final sound = _silence(2.2);
  const notes = [784.0, 987.8, 1174.7, 1568.0];
  for (final start in const [0.0, 0.95]) {
    for (final (i, pitch) in notes.indexed) {
      _strike(
        sound,
        at: start + i * 0.14,
        pitch: pitch,
        // A wooden bar's overtones: four and ten times the note.
        ratios: const [1, 3.93, 9.94],
        levels: const [1, 0.16, 0.035],
        fades: const [0.22, 0.06, 0.025],
        attack: 0.0015,
      );
    }
  }
  return sound;
}

/// Two sets of three short beeps, like a kitchen timer's.
Float64List _beeps() {
  final sound = _silence(1.45);
  const length = 0.09;
  const ramp = 0.006;
  for (final group in const [0.0, 0.75]) {
    for (var b = 0; b < 3; b++) {
      final start = ((group + b * 0.16) * timerSoundRate).round();
      final count = (length * timerSoundRate).round();
      for (var i = 0; i < count; i++) {
        final t = i / timerSoundRate;
        final edge = math.min(t, length - t);
        final level = edge < ramp ? edge / ramp : 1.0;
        sound[start + i] +=
            level *
            (math.sin(2 * math.pi * 988 * t) +
                0.15 * math.sin(2 * math.pi * 1976 * t));
      }
    }
  }
  return sound;
}
