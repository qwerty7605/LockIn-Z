/// Colors the user used lately and colors they keep, as 32-bit ARGB.
class ColorPreferences {
  const ColorPreferences({this.recents = const [], this.favorites = const []});

  /// Reads what [toJson] wrote, skipping anything that isn't a color.
  factory ColorPreferences.fromJson(Object? json) {
    if (json is! Map) return const ColorPreferences();
    // A set keeps the first of any repeats, in order.
    List<int> colors(Object? list, int max) => {
      if (list is List)
        for (final color in list)
          if (color is int && color >= 0 && color <= 0xFFFFFFFF) color,
    }.take(max).toList();
    return ColorPreferences(
      recents: colors(json['recents'], maxRecents),
      favorites: colors(json['favorites'], maxFavorites),
    );
  }

  static const maxRecents = 10;
  static const maxFavorites = 30;

  /// Most recent first.
  final List<int> recents;

  /// In the order they were added.
  final List<int> favorites;

  Map<String, Object?> toJson() => {'recents': recents, 'favorites': favorites};

  bool isFavorite(int color) => favorites.contains(color);

  /// Puts [color] first among the recent colors.
  ColorPreferences withRecent(int color) => ColorPreferences(
    recents: [
      color,
      ...recents.where((recent) => recent != color),
    ].take(maxRecents).toList(),
    favorites: favorites,
  );

  /// Keeps [color], unless it's kept already or there's no room left.
  ColorPreferences withFavorite(int color) =>
      isFavorite(color) || favorites.length >= maxFavorites
      ? this
      : ColorPreferences(recents: recents, favorites: [...favorites, color]);

  ColorPreferences withoutFavorite(int color) => ColorPreferences(
    recents: recents,
    favorites: [
      for (final favorite in favorites)
        if (favorite != color) favorite,
    ],
  );
}
