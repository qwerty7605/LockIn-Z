import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/color_preferences.dart';

void main() {
  test('recent colors come most recent first, once each', () {
    final colors = const ColorPreferences()
        .withRecent(1)
        .withRecent(2)
        .withRecent(1);

    expect(colors.recents, [1, 2]);
  });

  test('keeps only the latest recent colors', () {
    var colors = const ColorPreferences();
    for (var color = 0; color < ColorPreferences.maxRecents + 5; color++) {
      colors = colors.withRecent(color);
    }

    expect(colors.recents, hasLength(ColorPreferences.maxRecents));
    expect(colors.recents.first, ColorPreferences.maxRecents + 4);
  });

  test('favorites are added once and can be removed', () {
    final colors = const ColorPreferences()
        .withFavorite(1)
        .withFavorite(2)
        .withFavorite(1);
    expect(colors.favorites, [1, 2]);
    expect(colors.isFavorite(2), isTrue);

    expect(colors.withoutFavorite(1).favorites, [2]);
  });

  test('stops adding favorites when full', () {
    var colors = const ColorPreferences();
    for (var color = 0; color < ColorPreferences.maxFavorites + 1; color++) {
      colors = colors.withFavorite(color);
    }

    expect(colors.favorites, hasLength(ColorPreferences.maxFavorites));
    expect(colors.isFavorite(ColorPreferences.maxFavorites), isFalse);
  });

  test('survives a JSON round trip, and skips what is not a color', () {
    final colors = const ColorPreferences()
        .withRecent(0xFF112233)
        .withFavorite(0xFF445566);

    final read = ColorPreferences.fromJson(colors.toJson());
    expect(read.recents, [0xFF112233]);
    expect(read.favorites, [0xFF445566]);

    final odd = ColorPreferences.fromJson({
      'recents': [1, 'red', -1, 0x1FFFFFFFF, 1],
      'favorites': 'none',
    });
    expect(odd.recents, [1]);
    expect(odd.favorites, isEmpty);
    expect(ColorPreferences.fromJson(null).recents, isEmpty);
  });
}
