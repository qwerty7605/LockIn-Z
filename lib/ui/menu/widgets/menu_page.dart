import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/guide.dart';
import '../../core/layout/beside_menu.dart';
import '../../core/layout/window_size.dart';
import '../../notebooks/widgets/home_guide.dart';
import '../app_part.dart';
import 'side_menu.dart';

/// A page that the app's menu leads to, or one of Settings. Tablets show the
/// menu at its side.
GoRoute menuRoute({
  required String path,
  required GoRouterWidgetBuilder builder,
  GoRouterRedirect? redirect,
  List<RouteBase> routes = const [],
}) => GoRoute(
  path: path,
  redirect: redirect,
  routes: routes,
  pageBuilder: (context, state) {
    final location = state.matchedLocation;
    final under = GoRouter.of(context)
        .routerDelegate
        .currentConfiguration
        .matches
        .takeWhile((match) => match.pageKey != state.pageKey);
    // The list of notebooks is under every page.
    final isFirst = under.length < 2;
    return MenuPage(
      key: state.pageKey,
      name: state.name ?? state.path,
      arguments: {...state.pathParameters, ...state.uri.queryParameters},
      restorationId: state.pageKey.value,
      location: location,
      // Not over a notebook, which the menu would close, nor beside a page of
      // Settings that opened by itself, as to ask something.
      hasMenu:
          under.every((match) => AppPart.at(match.matchedLocation) != null) &&
          (!isFirst || AppPart.at(location)!.path == location),
      goesBack: !isFirst,
      child: Builder(builder: (context) => builder(context, state)),
    );
  },
);

/// The page of a [menuRoute].
///
/// While the menu is at its side, that stays where it is when another page
/// opens, and only what's beside it changes. On phones, and over a notebook, it
/// moves in as a whole, like any other page.
class MenuPage extends MaterialPage<void> {
  const MenuPage({
    super.key,
    super.name,
    super.arguments,
    super.restorationId,
    required this.location,
    required this.hasMenu,
    required this.goesBack,
    required super.child,
  });

  final String location;

  /// Whether the menu is at its side, if the screen is a tablet's.
  final bool hasMenu;

  /// Whether it has a button for going back beside the menu, as the menu
  /// doesn't lead to the page it was opened from.
  final bool goesBack;

  /// The part of the app it belongs to.
  AppPart get part => AppPart.at(location)!;

  @override
  Route<void> createRoute(BuildContext context) => _MenuPageRoute(this);
}

class _MenuPageRoute extends PageRoute<void>
    with MaterialRouteTransitionMixin<void> {
  _MenuPageRoute(MenuPage page) : super(settings: page);

  MenuPage get _page => settings as MenuPage;

  static const _pace = Duration(milliseconds: 200);

  bool get _isBesideMenu {
    final navigator = this.navigator;
    return navigator != null && _page.hasMenu && isTablet(navigator.context);
  }

  @override
  bool get maintainState => true;

  @override
  bool get impliesAppBarDismissal =>
      super.impliesAppBarDismissal && (_page.goesBack || !_isBesideMenu);

  @override
  Duration get transitionDuration =>
      _isBesideMenu ? _pace : super.transitionDuration;

  @override
  Duration get reverseTransitionDuration =>
      _isBesideMenu ? _pace : super.reverseTransitionDuration;

  /// The page under it, with a menu in the same place, stays still.
  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) =>
      !_isBesideMenu && super.canTransitionFrom(previousRoute);

  @override
  Widget buildContent(BuildContext context) => _WithMenu(_page);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // It follows the finger as a whole when that's swiped to go back.
    final fades = _isBesideMenu && !popGestureInProgress;
    return super.buildTransitions(
      context,
      fades ? kAlwaysCompleteAnimation : animation,
      secondaryAnimation,
      _Fade(fades ? animation : kAlwaysCompleteAnimation, child: child),
    );
  }
}

/// How far a page beside the menu has faded in.
class _Fade extends InheritedWidget {
  const _Fade(this.animation, {required super.child});

  final Animation<double> animation;

  static Animation<double> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Fade>()!.animation;

  @override
  bool updateShouldNotify(_Fade oldWidget) => animation != oldWidget.animation;
}

/// A page with the menu at its side, if there's room.
class _WithMenu extends StatefulWidget {
  const _WithMenu(this.page);

  final MenuPage page;

  @override
  State<_WithMenu> createState() => _WithMenuState();
}

class _WithMenuState extends State<_WithMenu> {
  final _tappedAgain = _Taps();

  /// The guide on the home screen lights the menu too.
  final _spots = GuideSpots();

  /// The user tapped the part that they're in: goes to its first page, or
  /// tells that page if it's this one.
  void _goToTop() {
    final MenuPage(:part, :location) = widget.page;
    if (location == part.path) {
      _tappedAgain.tell();
    } else {
      part.open(context);
    }
  }

  @override
  void dispose() {
    _tappedAgain.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final isShown = widget.page.hasMenu && isTablet(context);
    final width = isShown
        ? SideMenu.widthIn(context) + media.padding.left
        : 0.0;
    return GuideScope(
      spots: _spots,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isShown)
            SizedBox(
              width: width,
              child: GuideSpot(
                HomeSpot.menu,
                child: SideMenu(here: widget.page.part, onHere: _goToTop),
              ),
            ),
          // The key keeps what's on it when the menu comes or goes, as when a
          // folding phone is opened.
          Expanded(
            key: const ValueKey('page'),
            child: FadeTransition(
              opacity: _Fade.of(context),
              child: MediaQuery(
                data: isShown
                    ? media
                          .removePadding(removeLeft: true)
                          .copyWith(
                            size: Size(
                              media.size.width - width,
                              media.size.height,
                            ),
                          )
                    : media,
                child: BesideMenu(
                  isShown: isShown,
                  tappedAgain: _tappedAgain,
                  child: _TitleInLine(
                    isFirst: isShown && !widget.page.goesBack,
                    child: widget.page.child,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Puts the title of a page that has no ← right over what's on the page.
class _TitleInLine extends StatelessWidget {
  const _TitleInLine({required this.isFirst, required this.child});

  final bool isFirst;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: isFirst
          ? theme.copyWith(
              appBarTheme: theme.appBarTheme.copyWith(
                titleSpacing: sideMargin(context),
              ),
            )
          : theme,
      child: child,
    );
  }
}

class _Taps extends ChangeNotifier {
  void tell() => notifyListeners();
}
