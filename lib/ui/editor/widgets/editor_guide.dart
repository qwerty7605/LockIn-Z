import '../../core/guide.dart';

/// What the guide lights on a notebook's screen.
enum EditorSpot { tools, addTools, pageNumber, top }

/// What it says there. A planner has a page for every day already, so there
/// are none to add if [isPlanner]. On narrow phones [webIsInMenu], and
/// bookmarks can be.
List<GuideStep> editorGuide({
  required bool isPlanner,
  required bool webIsInMenu,
}) => [
  const GuideStep(
    EditorSpot.tools,
    'Pick a tool, then write or draw on the page. Tap the tool again for its '
    'color, size and more.',
  ),
  const GuideStep(
    EditorSpot.addTools,
    'More tools are here, such as the ruler, photos and the calculator. The '
    'ones you tap go on the toolbar.',
  ),
  GuideStep(
    EditorSpot.pageNumber,
    isPlanner
        ? 'This is the page you are on. Tap it to see all pages or to go to '
              'another one.'
        : 'This is the page you are on. Tap it to add a page, change the '
              'paper or see all pages.',
  ),
  GuideStep(
    EditorSpot.top,
    webIsInMenu
        ? 'Record your class, undo and more. The three dots have the rest, '
              'such as web search and sharing.'
        : 'Look something up on the web, record your class, mark a page or '
              'undo. The three dots have the rest, such as sharing.',
  ),
];
