import 'dart:math' as math;
import 'dart:typed_data';

import '../../domain/models/study_timer.dart';
import 'sound_making.dart';
import 'timer_sounds.dart';

/// How long each calm sound is before it starts again.
const calmLoopSeconds = 12;

/// [sound] as [calmLoopSeconds] of a mono 16-bit WAV file that loops with
/// no seam; null for none. Made here rather than recorded, so it's the
/// app's own, and the same every time: noise, shaped by filters and
/// loudness that comes and goes.
Uint8List? makeCalmSound(CalmSound sound) {
  if (sound == CalmSound.none) return null;
  const rate = timerSoundRate;
  const length = calmLoopSeconds * rate;
  // A second more, so the end can fade into the start.
  const overlap = rate;
  final made = Float64List(length + overlap);
  final random = SoundRandom(7 + sound.index);
  switch (sound) {
    case CalmSound.none:
      break;
    case CalmSound.rain:
      _rain(made, random);
    case CalmSound.waves:
      _waves(made, random, length);
    case CalmSound.fire:
      _fire(made, random);
    case CalmSound.fan:
      _fan(made, random);
    case CalmSound.hum:
      _hum(made, random);
  }
  final looped = Float64List(length);
  for (var i = 0; i < length; i++) {
    if (i < overlap) {
      final t = i / overlap;
      looped[i] = made[i] * math.sqrt(t) + made[length + i] * math.sqrt(1 - t);
    } else {
      looped[i] = made[i];
    }
  }
  return wavFile(evenlyLoud(looped, 0.1), rate);
}

/// A steady hiss of rain, a low rumble under it, and drops close by.
void _rain(Float64List into, SoundRandom random) {
  const rate = timerSoundRate;
  final hissLow = Biquad.highPass(400, rate);
  final hissHigh = Biquad.lowPass(3600, rate);
  final rumble = Biquad.lowPass(260, rate);
  final dropBand = Biquad.peak(2600, 9, 1.4, rate);
  final dropHigh = Biquad.lowPass(6000, rate);
  const dropsPerSecond = 90.0;
  var drop = 0.0;
  final dropFade = math.exp(-1 / (0.004 * rate));
  for (var i = 0; i < into.length; i++) {
    if (random.unit() < dropsPerSecond / rate) {
      drop += 0.4 + 1.6 * random.unit() * random.unit();
    }
    drop *= dropFade;
    final hiss = hissHigh.run(hissLow.run(random.signed()));
    final low = rumble.run(random.signed());
    final drops = dropHigh.run(dropBand.run(random.signed() * drop));
    into[i] = 0.55 * hiss + 1.2 * low + 0.45 * drops;
  }
}

/// Waves rolling in and drawing back, two in each loop.
void _waves(Float64List into, SoundRandom random, int loop) {
  const rate = timerSoundRate;
  final body = Biquad.lowPass(700, rate);
  final foamLow = Biquad.highPass(1200, rate);
  final foamHigh = Biquad.lowPass(5000, rate);
  for (var i = 0; i < into.length; i++) {
    // Two waves a loop, so its end meets its start.
    final phase = (i % loop) / loop * 2;
    final swell = math.pow(0.5 - 0.5 * math.cos(2 * math.pi * phase), 1.6);
    final noise = random.signed();
    final roar = body.run(noise);
    final foam = foamHigh.run(foamLow.run(random.signed()));
    into[i] = (0.25 + 0.75 * swell) * roar * 2.2 + 0.25 * swell * swell * foam;
  }
}

/// A fire's low roar, with crackles and pops.
void _fire(Float64List into, SoundRandom random) {
  const rate = timerSoundRate;
  final roar = Biquad.lowPass(420, rate);
  final roarLow = Biquad.highPass(40, rate);
  final crackleBand = Biquad.peak(3200, 12, 2, rate);
  final crackleHigh = Biquad.highPass(900, rate);
  var crackle = 0.0;
  var crackleFade = 0.0;
  var burst = 0;
  for (var i = 0; i < into.length; i++) {
    // Crackles come in little bursts.
    if (burst == 0 && random.unit() < 2.5 / rate) {
      burst = 1 + (random.unit() * 6).floor();
    }
    if (burst > 0 && random.unit() < 40 / rate) {
      burst--;
      crackle = 0.4 + random.unit();
      crackleFade = math.exp(-1 / ((0.0015 + 0.006 * random.unit()) * rate));
    }
    crackle *= crackleFade;
    final low = roarLow.run(roar.run(random.signed()));
    final pop = crackleHigh.run(crackleBand.run(random.signed() * crackle));
    into[i] = 1.4 * low + 0.7 * pop;
  }
}

/// A fan's even whoosh, with its motor's faint hum.
void _fan(Float64List into, SoundRandom random) {
  const rate = timerSoundRate;
  final low = Biquad.highPass(70, rate);
  final high = Biquad.lowPass(2300, rate);
  final soft = Biquad.lowPass(900, rate);
  for (var i = 0; i < into.length; i++) {
    final t = i / rate;
    final air = high.run(low.run(random.signed()));
    final body = soft.run(random.signed());
    // 120 hertz, a whole number of times in each loop.
    final motor = 0.02 * math.sin(2 * math.pi * 120 * t);
    into[i] = 0.6 * air + 0.8 * body + motor;
  }
}

/// A deep, soft rush, like brown noise: each sample a little away from the
/// one before. Its deepest part is taken out, as phone speakers can't play
/// it, which would leave it too quiet.
void _hum(Float64List into, SoundRandom random) {
  const rate = timerSoundRate;
  final smooth = Biquad.lowPass(1400, rate);
  final steady = Biquad.highPass(110, rate);
  final steadier = Biquad.highPass(110, rate);
  var walk = 0.0;
  for (var i = 0; i < into.length; i++) {
    walk = walk * 0.995 + random.signed() * 0.05;
    into[i] = steadier.run(steady.run(smooth.run(walk)));
  }
}
