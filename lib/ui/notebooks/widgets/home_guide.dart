import '../../core/guide.dart';

/// What the guide lights on the home screen.
enum HomeSpot { create, menu, notebook }

/// What it says there. [openNotebook] opens the notebook that is lit, which
/// is the one to try things in if [isPractice].
List<GuideStep> homeGuide({
  required bool isPractice,
  required void Function() openNotebook,
}) => [
  const GuideStep(
    HomeSpot.create,
    'Make a notebook or a folder here, or open a PDF to write on.',
  ),
  const GuideStep(
    HomeSpot.menu,
    'The menu has your calendar, class schedule, flashcards, settings and '
    'help.',
  ),
  GuideStep(
    HomeSpot.notebook,
    isPractice
        ? 'This notebook is for trying things out. Tap it to open it.'
        : 'Your notebooks are here. Tap one to open it.',
    onTap: openNotebook,
  ),
];
