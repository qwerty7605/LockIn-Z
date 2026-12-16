import 'package:material_ui/material_ui.dart';

/// One blank page with A4 proportions, as large as fits in the space given.
/// Step 2 draws ink on it; step 5 adds paper styles, zoom and scrolling.
class PageCanvas extends StatelessWidget {
  const PageCanvas({super.key, this.margin = 16});

  /// Space between the page and the edges of the screen.
  final double margin;

  /// Width divided by height of an A4 sheet (210 × 297 mm).
  static const aspectRatio = 210 / 297;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.all(margin),
      child: const Center(
        child: AspectRatio(
          aspectRatio: aspectRatio,
          // Paper stays white in dark mode, like a real page.
          child: Material(
            color: Colors.white,
            elevation: 2,
            child: SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}
