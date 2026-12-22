/// [bytes] in words, like `4.5 MB`, counted as Android's settings do: 1000
/// to the next unit.
String sizeText(int bytes) {
  if (bytes < 1000 * 1000) {
    final kilobytes = (bytes / 1000).round();
    if (kilobytes < 1000) {
      return bytes > 0 && kilobytes == 0 ? '1 KB' : '$kilobytes KB';
    }
  }
  final (amount, unit) = bytes < 999.5 * 1000 * 1000
      ? (bytes / (1000 * 1000), 'MB')
      : (bytes / (1000 * 1000 * 1000), 'GB');
  // 9.96 would become 10.0.
  return '${amount.toStringAsFixed(amount < 9.95 ? 1 : 0)} $unit';
}
