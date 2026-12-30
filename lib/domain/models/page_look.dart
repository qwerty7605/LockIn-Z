/// How a photographed page looks in a notebook. Stored by name, so values
/// can be added but never renamed.
enum PageLook {
  /// As it is in the photo.
  photo('Photo'),

  /// On clean white paper, in its colors.
  whitePaper('White paper'),

  /// On clean white paper, without colors.
  blackAndWhite('Black and white');

  const PageLook(this.label);

  /// The name the user sees.
  final String label;

  /// The look called [name], or [otherwise] for anything else.
  static PageLook named(Object? name, {required PageLook otherwise}) =>
      values.asNameMap()[name] ?? otherwise;
}

/// The looks picked last, which the next photos start with.
class PageLooks {
  const PageLooks({
    this.photo = PageLook.photo,
    this.scan = PageLook.whitePaper,
  });

  /// Reads saved looks, keeping what's usable of damaged ones.
  factory PageLooks.fromJson(Object? json) {
    const start = PageLooks();
    if (json is! Map<String, Object?>) return start;
    return PageLooks(
      photo: PageLook.named(json['photo'], otherwise: start.photo),
      scan: PageLook.named(json['scan'], otherwise: start.scan),
    );
  }

  /// A photo's that goes on a page.
  final PageLook photo;

  /// Of pages photographed in one go, which become pages themselves.
  final PageLook scan;

  PageLooks copyWith({PageLook? photo, PageLook? scan}) =>
      PageLooks(photo: photo ?? this.photo, scan: scan ?? this.scan);

  Map<String, Object?> toJson() => {'photo': photo.name, 'scan': scan.name};

  @override
  bool operator ==(Object other) =>
      other is PageLooks && other.photo == photo && other.scan == scan;

  @override
  int get hashCode => Object.hash(photo, scan);
}
