import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/reading_preferences.dart';

void main() {
  test('sentences are read one at a time', () {
    expect(
      sentencesIn('Cells make ATP. It takes 3.5 hours! "Why?" Nobody knows'),
      ['Cells make ATP.', 'It takes 3.5 hours!', '"Why?"', 'Nobody knows'],
    );
  });

  test('lines cut to fit a page are one sentence again, lists are not', () {
    expect(
      sentencesIn(
        'The mitochondrion is the part of the cell that pro-\n'
        'duces most of the energy that the cell needs to\n'
        'live.\n'
        '\n'
        'Parts:\n'
        '• Matrix\n'
        '2) Membrane\n'
        '-----\n',
      ),
      [
        'The mitochondrion is the part of the cell that produces most of the '
            'energy that the cell needs to live.',
        'Parts:',
        'Matrix',
        'Membrane',
      ],
    );
  });

  test('nothing to say is nothing, and long texts are cut between words', () {
    expect(sentencesIn(' \n • \n — … !?\n'), isEmpty);
    final long = List.filled(500, 'word').join(' ');
    final pieces = sentencesIn(long);
    expect(pieces.every((piece) => piece.length <= 300), isTrue);
    expect(pieces.join(' '), long);
    // No spaces, and an emoji where it's cut.
    final solid = '${'a' * 299}😀${'b' * 50000}';
    expect(sentencesIn(solid).join(), solid);
  });

  test('a hostile text takes no time', () {
    final time = Stopwatch()..start();
    for (final text in [
      '. ' * 50000,
      ' ' * 100000,
      '-\n' * 50000,
      '1.' * 50000,
      '${'a' * 60}-\n' * 3000,
    ]) {
      sentencesIn(text);
    }
    expect(time.elapsed, lessThan(const Duration(seconds: 5)));
  });

  test('saved preferences come back, and damaged ones are the usual', () {
    const wanted = ReadingPreferences(
      speed: 1.25,
      language: 'fil-PH',
      readsCards: true,
    );
    final back = ReadingPreferences.fromJson(wanted.toJson());
    expect(back.toJson(), wanted.toJson());
    for (final json in [
      null,
      7,
      {'speed': 900, 'language': 'en; rm', 'readsCards': 'yes'},
      {'speed': double.nan, 'language': 'x' * 9000, 'readsCards': 1},
    ]) {
      expect(ReadingPreferences.fromJson(json).toJson(), {
        'speed': 1.0,
        'readsCards': false,
      });
    }
  });
}
