import 'outside_text.dart';
import 'outside_values.dart' show safePageSize, safeTime;
import 'page_image.dart';
import 'page_paper.dart';
import 'page_text.dart';
import 'stroke.dart';

/// A page the user saved to use again, such as a study layout they drew:
/// its paper and size. What's on it is kept apart, as [PageDesignContent].
class PageDesign {
  const PageDesign({
    required this.id,
    required this.name,
    required this.width,
    required this.height,
    required this.savedAt,
    this.paper = const PagePaper(),
  });

  /// The most designs kept, and the longest name.
  static const most = 40;
  static const longestName = 40;

  final String id;
  final String name;

  /// Without a planner's printing.
  final PagePaper paper;

  /// The page's size, in points.
  final double width;
  final double height;
  final DateTime savedAt;

  PageDesign renamed(String name) => PageDesign(
    id: id,
    name: name,
    paper: paper,
    width: width,
    height: height,
    savedAt: savedAt,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'style': paper.style.name,
    'spacing': ?paper.spacing,
    if (paper.color != PagePaper.white) 'color': paper.color,
    'lineColor': ?paper.lineColor,
    'width': width,
    'height': height,
    'savedAt': savedAt.toUtc().toIso8601String(),
  };

  /// Reads a saved design; null if it can't be read.
  static PageDesign? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    if (json
        case {
          'id': final String id,
          'name': final String name,
          'width': final num width,
          'height': final num height,
          'savedAt': final String savedAt,
        }
        when id.isNotEmpty && width > 0 && height > 0) {
      final saved = DateTime.tryParse(savedAt);
      if (saved == null) return null;
      final size = safePageSize(width.toDouble(), height.toDouble());
      final spacing = json['spacing'];
      final color = json['color'];
      final lineColor = json['lineColor'];
      return PageDesign(
        id: id,
        name: firstPart(name, longestName),
        paper: PagePaper(
          style:
              PaperStyle.values.asNameMap()[json['style']] ?? PaperStyle.blank,
          spacing: spacing is num
              ? spacing.toDouble().clamp(
                  PagePaper.minSpacing,
                  PagePaper.maxSpacing,
                )
              : null,
          color: color is int ? 0xFF000000 | color : PagePaper.white,
          lineColor: lineColor is int ? 0xFF000000 | lineColor : null,
        ),
        width: size.width,
        height: size.height,
        savedAt: safeTime(saved.toUtc()),
      );
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is PageDesign &&
      other.id == id &&
      other.name == name &&
      other.paper == paper &&
      other.width == width &&
      other.height == height &&
      other.savedAt == savedAt;

  @override
  int get hashCode => Object.hash(id, name, paper, width, height, savedAt);
}

/// What's on a saved page: its strokes, text boxes and pictures, with the
/// pictures' files, so the design still works after the page is gone.
class PageDesignContent {
  const PageDesignContent({
    this.strokes = const [],
    this.texts = const [],
    this.images = const [],
    this.files = const {},
  });

  final List<Stroke> strokes;
  final List<PageText> texts;
  final List<PageImage> images;

  /// Each picture's file, by its file ID.
  final Map<String, DesignFile> files;
}

/// A picture file kept with a design.
typedef DesignFile = ({List<int> bytes, String name});
