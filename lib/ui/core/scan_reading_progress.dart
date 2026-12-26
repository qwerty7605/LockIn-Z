import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Says how far reading the scanned pages has come.
class ScanReadingProgress extends StatelessWidget {
  const ScanReadingProgress(this.progress, {super.key});

  final ({int done, int total}) progress;

  @override
  Widget build(BuildContext context) {
    final (:done, :total) = progress;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Reading scanned pages: ${math.min(done + 1, total)} of $total',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: total == 0 ? null : done / total),
      ],
    );
  }
}
