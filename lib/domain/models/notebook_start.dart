import 'page_paper.dart';
import 'page_size.dart';

export 'page_paper.dart';
export 'page_size.dart';

/// How a new notebook's pages start: their paper, its size, and whether it
/// lies on its side.
class NotebookStart {
  const NotebookStart({
    this.paper = const PagePaper(),
    this.size = PageSize.a4,
    this.sideways = false,
  });

  /// Without a planner's printing.
  final PagePaper paper;
  final PageSize size;
  final bool sideways;

  /// The pages' width and height, in points.
  double get width => sideways ? size.height : size.width;
  double get height => sideways ? size.width : size.height;

  NotebookStart copyWith({PagePaper? paper, PageSize? size, bool? sideways}) =>
      NotebookStart(
        paper: (paper ?? this.paper).withoutTemplate,
        size: size ?? this.size,
        sideways: sideways ?? this.sideways,
      );

  Map<String, Object?> toJson() => {
    'style': paper.style.name,
    'spacing': ?paper.spacing,
    if (paper.color != PagePaper.white) 'color': paper.color,
    'lineColor': ?paper.lineColor,
    'size': size.name,
    if (sideways) 'sideways': true,
  };

  /// Reads a saved start, keeping what's usable of a damaged one.
  factory NotebookStart.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const NotebookStart();
    final spacing = json['spacing'];
    final color = json['color'];
    final lineColor = json['lineColor'];
    return NotebookStart(
      paper: PagePaper(
        style: PaperStyle.values.asNameMap()[json['style']] ?? PaperStyle.blank,
        spacing: spacing is num
            ? spacing.toDouble().clamp(
                PagePaper.minSpacing,
                PagePaper.maxSpacing,
              )
            : null,
        color: color is int ? 0xFF000000 | color : PagePaper.white,
        lineColor: lineColor is int ? 0xFF000000 | lineColor : null,
      ),
      size: PageSize.values.asNameMap()[json['size']] ?? PageSize.a4,
      sideways: json['sideways'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NotebookStart &&
      other.paper == paper &&
      other.size == size &&
      other.sideways == sideways;

  @override
  int get hashCode => Object.hash(paper, size, sideways);
}
