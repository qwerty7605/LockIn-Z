/// [duration] as a clock shows it, such as "4:05", or "1:04:05" from an
/// hour on.
String clockText(Duration duration) {
  final seconds = duration.isNegative ? 0 : duration.inSeconds;
  final minutes = seconds ~/ 60 % 60;
  final secondsText = (seconds % 60).toString().padLeft(2, '0');
  if (seconds < 3600) return '$minutes:$secondsText';
  return '${seconds ~/ 3600}:${minutes.toString().padLeft(2, '0')}:$secondsText';
}
