/// The little pictures printed along washi tape. Stored by name, so values
/// can be added but never renamed.
enum TapePattern {
  cats,
  paws,
  bunnies,
  bears,
  fish,
  hearts,
  stars,
  flowers,
  strawberries,
  clouds,
  dots;

  /// What the user calls it.
  String get label => switch (this) {
    cats => 'Cats',
    paws => 'Paws',
    bunnies => 'Bunnies',
    bears => 'Bears',
    fish => 'Fish',
    hearts => 'Hearts',
    stars => 'Stars',
    flowers => 'Flowers',
    strawberries => 'Strawberries',
    clouds => 'Clouds',
    dots => 'Dots',
  };

  /// The pattern called [name], or null for plain tape or one this version
  /// doesn't know.
  static TapePattern? byName(String? name) =>
      name == null ? null : values.asNameMap()[name];
}
