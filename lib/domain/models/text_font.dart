/// A font for typed text. Text keeps the font's [key], which says where it
/// came from, so a font from Google Fonts can be downloaded again on
/// another phone.
class TextFont {
  const TextFont._(this.key, this.name);

  /// The font called [name] on Google Fonts, all of which are free to use.
  const TextFont.google(String name) : this._('$_google$name', name);

  /// A font from the user's own file, called [name] in it.
  const TextFont.imported(String name) : this._('$_imported$name', name);

  /// The app's own font, which text without a key has.
  static const appName = 'Noto Sans';

  static const _google = 'google:';
  static const _imported = 'file:';

  /// The font with [key], or null if it isn't a font's.
  static TextFont? fromKey(String key) {
    for (final prefix in const [_google, _imported]) {
      if (key.startsWith(prefix) && key.length > prefix.length) {
        return TextFont._(key, key.substring(prefix.length));
      }
    }
    return null;
  }

  final String key;
  final String name;

  bool get isGoogle => key.startsWith(_google);

  @override
  bool operator ==(Object other) => other is TextFont && other.key == key;

  @override
  int get hashCode => key.hashCode;

  @override
  String toString() => 'TextFont($key)';
}

/// Fonts from Google Fonts that the app offers, by kind.
const googleFontNames = <String, List<String>>{
  'Handwriting': [
    'Caveat',
    'Patrick Hand',
    'Kalam',
    'Indie Flower',
    'Shadows Into Light',
    'Dancing Script',
    'Architects Daughter',
    'Gloria Hallelujah',
    'Coming Soon',
    'Handlee',
    'Nanum Pen Script',
    'Sacramento',
    'Pacifico',
    'Satisfy',
    'Permanent Marker',
    'Homemade Apple',
    'Reenie Beanie',
    'Covered By Your Grace',
    'Gochi Hand',
    'Mali',
    'Delius',
    'Short Stack',
  ],
  'Plain': [
    'Roboto',
    'Open Sans',
    'Lato',
    'Montserrat',
    'Poppins',
    'Inter',
    'Nunito',
    'Quicksand',
    'Raleway',
    'Comic Neue',
    'Atkinson Hyperlegible',
    'Lexend',
  ],
  'Book': [
    'Merriweather',
    'Lora',
    'Playfair Display',
    'EB Garamond',
    'Libre Baskerville',
    'Crimson Text',
  ],
  'Typewriter': [
    'Courier Prime',
    'Special Elite',
    'JetBrains Mono',
    'Space Mono',
  ],
  'Fun': ['Bangers', 'Lobster', 'Fredoka', 'Righteous', 'Press Start 2P'],
};
