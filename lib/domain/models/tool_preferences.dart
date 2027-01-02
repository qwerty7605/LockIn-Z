import 'favorite_pen.dart';
import 'quick_touches.dart';
import 'ruler_unit.dart';
import 'shape_kind.dart';
import 'stroke.dart';
import 'tape_pattern.dart';
import 'writing_sound_kind.dart';

export 'favorite_pen.dart';
export 'quick_touches.dart';
export 'shape_kind.dart';
export 'tape_pattern.dart';
export 'writing_sound_kind.dart';

/// The tools the user picks from in the editor. Sizes are in page points.
/// Stored by name, so values can be added but never renamed.
enum EditorTool {
  pen(
    StrokeTool.pen,
    defaultSize: 2,
    minSize: 0.5,
    maxSize: 10,
    defaultColor: 0xFF1B1B1F,
  ),
  pencil(
    StrokeTool.pencil,
    defaultSize: 1.5,
    minSize: 0.5,
    maxSize: 8,
    defaultColor: 0xFF4A4A4F,
  ),
  brush(
    StrokeTool.brush,
    defaultSize: 5,
    minSize: 1,
    maxSize: 24,
    defaultColor: 0xFF1B1B1F,
  ),
  highlighter(
    StrokeTool.highlighter,
    defaultSize: 14,
    minSize: 4,
    maxSize: 32,
    defaultColor: 0xFFFFE135,
  ),

  /// Its size is the diameter it erases.
  eraser(null, defaultSize: 16, minSize: 4, maxSize: 64),

  /// Covers things on the page, to show them again with a tap.
  tape(
    StrokeTool.tape,
    defaultSize: 24,
    minSize: 8,
    maxSize: 64,
    defaultColor: 0xFFFFCC80,
  ),

  /// Draws the picked [ShapeKind] with even lines.
  shapes(
    StrokeTool.line,
    defaultSize: 2,
    minSize: 0.5,
    maxSize: 10,
    defaultColor: 0xFF1B1B1F,
  ),

  /// Selects ink to move, resize, recolor or delete.
  lasso(null),

  /// Puts typed text where the page is tapped. Its size is the letters'.
  text(
    null,
    defaultSize: 16,
    minSize: 6,
    maxSize: 72,
    defaultColor: 0xFF1B1B1F,
  ),

  /// Points things out to someone: its lines fade by themselves, and aren't
  /// part of the page.
  laser(null, defaultColor: 0xFFE53935);

  const EditorTool(
    this.strokeTool, {
    this.defaultSize = 0,
    this.minSize = 0,
    this.maxSize = 0,
    this.defaultColor,
  });

  /// The kind of stroke the tool draws, or null if it doesn't draw.
  final StrokeTool? strokeTool;
  final double defaultSize;
  final double minSize;
  final double maxSize;

  /// 32-bit ARGB, or null if the tool has no color.
  final int? defaultColor;

  /// Whether it has a button on the tool bar until the user says otherwise.
  /// The laser is for showing others something, which most don't do daily.
  bool get startsOnBar => this != laser;

  /// Whether the tool has a size to pick.
  bool get hasSize => maxSize > 0;

  /// The sizes saved for one tap, until the user changes them: small,
  /// medium and large.
  List<double> get defaultPinnedSizes => switch (this) {
    pen || shapes => const [1, 2, 4],
    pencil => const [1, 1.5, 3],
    brush => const [3, 5, 10],
    highlighter => const [8, 14, 24],
    eraser => const [8, 16, 40],
    tape => const [16, 24, 40],
    text => const [12, 16, 24],
    lasso || laser => const [],
  };

  /// The kinds of ink it can draw with, the first being the default; empty
  /// if there's no choice.
  List<StrokeTool> get kinds => switch (this) {
    pen => StrokeTool.penKinds,
    brush => StrokeTool.brushKinds,
    tape => StrokeTool.tapeKinds,
    _ => const [],
  };

  /// Whether it draws freely, so it can be set to draw only straight lines.
  bool get drawsFreely => strokeTool != null && this != shapes;

  /// Whether it writes, so its lines can be steadied.
  bool get canSteady => switch (this) {
    pen || pencil || brush || highlighter => true,
    _ => false,
  };
}

/// The picked tool and each tool's size and color, remembered between
/// sessions. Only what the user changed is stored; the rest are defaults.
class ToolPreferences {
  const ToolPreferences({
    this.tool = EditorTool.pen,
    this.sizes = const {},
    this.colors = const {},
    this.pinnedSizes = const {},
    this.kinds = const {},
    this.eraseWholeStrokes = false,
    this.shape = ShapeKind.line,
    this.straight = defaultStraight,
    this.holdForShapes = true,
    this.holdTime = defaultHoldTime,
    this.penButton = EditorTool.eraser,
    this.snapHighlights = true,
    this.tapePattern,
    this.tapeRoundEnds = 0,
    this.steadiness = const {},
    this.writingSound = false,
    this.writingSoundVolume = defaultWritingSoundVolume,
    this.writingSounds = const {},
    this.favorites = const [],
    this.quickTouches = const QuickTouches(),
    this.rulerUnit,
    this.iconNames = true,
  });

  static const defaultWritingSoundVolume = 0.7;

  /// Tape goes on in straight strips, as it does in real life.
  static const defaultStraight = {EditorTool.tape};
  static const defaultHoldTime = Duration(milliseconds: 600);

  /// The most sizes a tool can have saved.
  static const maxPinnedSizes = 6;
  static const minHoldTime = Duration(milliseconds: 200);
  static const maxHoldTime = Duration(milliseconds: 2000);

  /// Reads saved preferences. Anything missing or unknown, such as a tool
  /// from a newer version of the app, falls back to the default.
  factory ToolPreferences.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const ToolPreferences();
    final tools = EditorTool.values.asNameMap();
    return ToolPreferences(
      tool: switch (tools[json['tool']]) {
        // What's written next time would be gone.
        null || EditorTool.laser => EditorTool.pen,
        final tool => tool,
      },
      sizes: {
        if (json['sizes'] case final Map<String, Object?> sizes)
          for (final MapEntry(:key, :value) in sizes.entries)
            if ((tools[key], value) case (
              final EditorTool tool,
              final num size,
            ))
              tool: size.toDouble(),
      },
      colors: {
        if (json['colors'] case final Map<String, Object?> colors)
          for (final MapEntry(:key, :value) in colors.entries)
            if ((tools[key], value) case (
              final EditorTool tool,
              final int color,
            ))
              tool: color,
      },
      eraseWholeStrokes: json['eraseWholeStrokes'] == true,
      pinnedSizes: {
        if (json['pinnedSizes'] case final Map<String, Object?> pinned)
          for (final MapEntry(:key, :value) in pinned.entries)
            if ((tools[key], value)
                case (final EditorTool tool, final List<Object?> sizes)
                when tool.hasSize)
              tool: _cleanPins(tool, [
                for (final size in sizes)
                  if (size is num) size.toDouble(),
              ]),
      },
      kinds: {
        if (json['kinds'] case final Map<String, Object?> kinds)
          for (final MapEntry(:key, :value) in kinds.entries)
            if ((tools[key], StrokeTool.values.asNameMap()[value])
                case (final EditorTool tool, final StrokeTool kind)
                when tool.kinds.contains(kind))
              tool: kind,
      },
      shape: ShapeKind.values.asNameMap()[json['shape']] ?? ShapeKind.line,
      straight: switch (json['straight']) {
        final List<Object?> names => {
          for (final name in names)
            if (tools[name] case final tool? when tool.drawsFreely) tool,
        },
        _ => defaultStraight,
      },
      holdForShapes: json['holdForShapes'] != false,
      snapHighlights: json['snapHighlights'] != false,
      iconNames: json['iconNames'] != false,
      penButton: switch (json['penButton']) {
        'none' => null,
        final String name =>
          EditorTool.values.asNameMap()[name] ?? EditorTool.eraser,
        _ => EditorTool.eraser,
      },
      holdTime: switch (json['holdTime']) {
        final int ms => _clampHold(Duration(milliseconds: ms)),
        _ => defaultHoldTime,
      },
      tapePattern: TapePattern.byName(json['tapePattern'] as String?),
      tapeRoundEnds: switch (json['tapeRoundEnds']) {
        final num round => round.toDouble().clamp(0, 1),
        _ => 0,
      },
      writingSound: json['writingSound'] == true,
      writingSoundVolume: switch (json['writingSoundVolume']) {
        final num volume => volume.toDouble().clamp(0, 1),
        _ => defaultWritingSoundVolume,
      },
      writingSounds: {
        if (json['writingSounds'] case final Map<String, Object?> sounds)
          for (final MapEntry(:key, :value) in sounds.entries)
            if (SoundingTool.values.asNameMap()[key] case final tool?)
              if (WritingSoundKind.values.asNameMap()[value] case final sound?)
                tool: sound
              else if (value == _noSound)
                tool: null,
      },
      steadiness: {
        if (json['steadiness'] case final Map<String, Object?> steadiness)
          for (final MapEntry(:key, :value) in steadiness.entries)
            if ((tools[key], value)
                case (final EditorTool tool, final num amount)
                when tool.canSteady && amount > 0)
              tool: amount.toDouble().clamp(0, 1),
      },
      favorites: _favoritesFrom(json['favorites']),
      quickTouches: QuickTouches.fromJson(json['quickTouches']),
      rulerUnit: RulerUnit.values.asNameMap()[json['rulerUnit']],
    );
  }

  /// What the ruler measures in, once the user picked it; before that it's
  /// what's usual where they are.
  final RulerUnit? rulerUnit;

  ToolPreferences withRulerUnit(RulerUnit unit) => _copy(rulerUnit: unit);

  /// What touches with several fingers, or a held finger, do.
  final QuickTouches quickTouches;

  ToolPreferences withQuickTouch(QuickTouch touch, QuickTouchAction action) =>
      _copy(quickTouches: quickTouches.withAction(touch, action));

  static List<FavoritePen> _favoritesFrom(Object? saved) {
    if (saved is! List<Object?>) return const [];
    final favorites = <FavoritePen>[];
    for (final json in saved) {
      final pen = FavoritePen.fromJson(json);
      if (pen != null && !favorites.any((other) => other.id == pen.id)) {
        favorites.add(pen);
      }
    }
    return favorites.take(FavoritePen.most).toList();
  }

  /// The pens the user saved, in the order they were saved.
  final List<FavoritePen> favorites;

  /// [pen] saved after the others, unless the same pen is saved already
  /// or there's no room.
  ToolPreferences withFavorite(FavoritePen pen) =>
      !FavoritePen.canBeFavorite(pen.tool) ||
          favorites.length >= FavoritePen.most ||
          favorites.any((other) => other.sameAs(pen))
      ? this
      : _copy(favorites: [...favorites, pen]);

  ToolPreferences withoutFavorite(String id) => _copy(
    favorites: [
      for (final pen in favorites)
        if (pen.id != id) pen,
    ],
  );

  /// [tool] as it is now, as a favorite with [id].
  FavoritePen favoriteOf(EditorTool tool, String id) => FavoritePen(
    id: id,
    tool: tool,
    kind: tool.kinds.isEmpty ? null : strokeToolOf(tool),
    color: colorOf(tool) ?? 0xFF1B1B1F,
    size: sizeOf(tool),
    steadiness: steadinessOf(tool),
  );

  /// [pen]'s tool picked, set just as [pen] is.
  ToolPreferences withFavoriteUsed(FavoritePen pen) {
    var next = _copy(tool: pen.tool)
        .withColor(pen.tool, pen.color)
        .withSize(pen.tool, pen.size)
        .withSteadiness(pen.tool, pen.steadiness);
    if (pen.kind case final kind?) next = next.withKind(pen.tool, kind);
    return next;
  }

  /// Whether [pen]'s tool is picked and set just as [pen] is.
  bool isUsing(FavoritePen pen) =>
      tool == pen.tool && favoriteOf(pen.tool, pen.id).sameAs(pen);

  /// Whether a notebook's icons have their names under them.
  final bool iconNames;

  ToolPreferences withIconNames(bool shown) => _copy(iconNames: shown);

  /// Whether writing makes the sound of its tool on paper, and how loud,
  /// from 0 to 1.
  final bool writingSound;
  final double writingSoundVolume;

  ToolPreferences withWritingSound(bool on) => _copy(writingSound: on);

  ToolPreferences withWritingSoundVolume(double volume) =>
      _copy(writingSoundVolume: volume.clamp(0.0, 1.0));

  /// The sounds the user picked for tools, null for none; only those that
  /// aren't the tool's own.
  final Map<SoundingTool, WritingSoundKind?> writingSounds;

  /// How no sound is stored.
  static const _noSound = 'none';

  /// The sound [tool] makes, or null for none.
  WritingSoundKind? writingSoundOf(SoundingTool tool) =>
      writingSounds.containsKey(tool) ? writingSounds[tool] : tool.ownSound;

  ToolPreferences withWritingSoundOf(
    SoundingTool tool,
    WritingSoundKind? sound,
  ) => _copy(
    writingSounds: {
      for (final MapEntry(:key, :value) in writingSounds.entries)
        if (key != tool) key: value,
      if (sound != tool.ownSound) tool: sound,
    },
  );

  /// What makes the sound of [tool] as it's set, or null if it makes none.
  SoundingTool? soundingToolOf(EditorTool tool) => tool == EditorTool.eraser
      ? SoundingTool.eraser
      : SoundingTool.of(strokeToolOf(tool));

  /// How much each writing tool steadies its lines, from 0 (not at all,
  /// the default) to 1; only those the user set.
  final Map<EditorTool, double> steadiness;

  double steadinessOf(EditorTool tool) => steadiness[tool] ?? 0;

  ToolPreferences withSteadiness(EditorTool tool, double amount) =>
      tool.canSteady
      ? _copy(
          steadiness: {
            for (final MapEntry(:key, :value) in steadiness.entries)
              if (key != tool) key: value,
            if (amount > 0) tool: amount.clamp(0.0, 1.0),
          },
        )
      : this;

  /// How round new tape's ends are: 0 cut square, 1 a half circle.
  final double tapeRoundEnds;

  ToolPreferences withTapeRoundEnds(double round) =>
      _copy(tapeRoundEnds: round.clamp(0, 1));

  /// What's printed on the tape tool's tape; null for plain.
  final TapePattern? tapePattern;

  /// Prints [pattern] on new tape, or none. A pattern makes the tape
  /// decorate rather than hide, which can be switched back.
  ToolPreferences withTapePattern(TapePattern? pattern) {
    final copy = _copy(tapePattern: () => pattern);
    return pattern == null
        ? copy
        : copy.withKind(EditorTool.tape, StrokeTool.washi);
  }

  final EditorTool tool;
  final Map<EditorTool, double> sizes;
  final Map<EditorTool, int> colors;

  /// The sizes saved for each tool the user changed them for.
  final Map<EditorTool, List<double>> pinnedSizes;

  /// The kind of ink picked for each tool that offers [EditorTool.kinds].
  final Map<EditorTool, StrokeTool> kinds;

  /// What [tool] draws with: the kind picked, or its own.
  StrokeTool? strokeToolOf(EditorTool tool) => kinds[tool] ?? tool.strokeTool;

  ToolPreferences withKind(EditorTool tool, StrokeTool kind) =>
      tool.kinds.contains(kind) ? _copy(kinds: {...kinds, tool: kind}) : this;

  /// Whether the eraser removes every stroke it touches, rather than only
  /// the parts it passes over.
  final bool eraseWholeStrokes;

  /// The shape the shapes tool draws.
  final ShapeKind shape;

  /// The tools that draw only straight lines.
  final Set<EditorTool> straight;

  /// Whether holding still at the end of a stroke turns it into the line,
  /// circle or other shape it looks like, and for how long to hold.
  final bool holdForShapes;
  final Duration holdTime;

  static Duration _clampHold(Duration time) => time < minHoldTime
      ? minHoldTime
      : time > maxHoldTime
      ? maxHoldTime
      : time;

  double sizeOf(EditorTool tool) =>
      (sizes[tool] ?? tool.defaultSize).clamp(tool.minSize, tool.maxSize);

  /// 32-bit ARGB, or null if the tool has no color.
  int? colorOf(EditorTool tool) => colors[tool] ?? tool.defaultColor;

  ToolPreferences withTool(EditorTool tool) => _copy(tool: tool);

  ToolPreferences withSize(EditorTool tool, double size) =>
      _copy(sizes: {...sizes, tool: size.clamp(tool.minSize, tool.maxSize)});

  ToolPreferences withColor(EditorTool tool, int color) =>
      _copy(colors: {...colors, tool: color});

  /// [tool]'s saved sizes, smallest first.
  List<double> pinnedSizesOf(EditorTool tool) =>
      pinnedSizes[tool] ?? tool.defaultPinnedSizes;

  /// Saves [size] for [tool], if there's room and it isn't saved already.
  ToolPreferences withPinnedSize(EditorTool tool, double size) {
    final pinned = pinnedSizesOf(tool);
    if (!tool.hasSize || pinned.length >= maxPinnedSizes) return this;
    return _copy(
      pinnedSizes: {
        ...pinnedSizes,
        tool: _cleanPins(tool, [...pinned, size]),
      },
    );
  }

  /// Takes [size] out of [tool]'s saved sizes.
  ToolPreferences withoutPinnedSize(EditorTool tool, double size) => _copy(
    pinnedSizes: {
      ...pinnedSizes,
      tool: [
        for (final pinned in pinnedSizesOf(tool))
          if (pinned != size) pinned,
      ],
    },
  );

  /// [sizes] within [tool]'s range, each once, smallest first, and no more
  /// than [maxPinnedSizes].
  static List<double> _cleanPins(EditorTool tool, List<double> sizes) {
    final clean = {
      for (final size in sizes)
        if (size.isFinite) size.clamp(tool.minSize, tool.maxSize).toDouble(),
    }.toList()..sort();
    return clean.length > maxPinnedSizes
        ? clean.sublist(0, maxPinnedSizes)
        : clean;
  }

  ToolPreferences withEraseWholeStrokes(bool value) =>
      _copy(eraseWholeStrokes: value);

  ToolPreferences withShape(ShapeKind shape) => _copy(shape: shape);

  ToolPreferences withStraight(EditorTool tool, bool value) => _copy(
    straight: value
        ? {...straight, tool}
        : {
            for (final other in straight)
              if (other != tool) other,
          },
  );

  ToolPreferences withHoldForShapes(bool value) => _copy(holdForShapes: value);

  /// The tool a pen uses while the button on its side is held; null to
  /// keep the picked tool.
  final EditorTool? penButton;

  /// Whether highlighting on a PDF page snaps to its text, in neat boxes
  /// over the words.
  final bool snapHighlights;

  ToolPreferences withSnapHighlights(bool snap) => _copy(snapHighlights: snap);

  ToolPreferences withPenButton(EditorTool? tool) =>
      _copy(penButton: () => tool);

  ToolPreferences withHoldTime(Duration time) =>
      _copy(holdTime: _clampHold(time));

  ToolPreferences _copy({
    EditorTool? tool,
    Map<EditorTool, double>? sizes,
    Map<EditorTool, int>? colors,
    Map<EditorTool, List<double>>? pinnedSizes,
    Map<EditorTool, StrokeTool>? kinds,
    bool? eraseWholeStrokes,
    ShapeKind? shape,
    Set<EditorTool>? straight,
    bool? holdForShapes,
    EditorTool? Function()? penButton,
    bool? snapHighlights,
    Duration? holdTime,
    TapePattern? Function()? tapePattern,
    double? tapeRoundEnds,
    Map<EditorTool, double>? steadiness,
    bool? writingSound,
    double? writingSoundVolume,
    Map<SoundingTool, WritingSoundKind?>? writingSounds,
    List<FavoritePen>? favorites,
    QuickTouches? quickTouches,
    RulerUnit? rulerUnit,
    bool? iconNames,
  }) => ToolPreferences(
    tool: tool ?? this.tool,
    sizes: sizes ?? this.sizes,
    colors: colors ?? this.colors,
    pinnedSizes: pinnedSizes ?? this.pinnedSizes,
    kinds: kinds ?? this.kinds,
    eraseWholeStrokes: eraseWholeStrokes ?? this.eraseWholeStrokes,
    shape: shape ?? this.shape,
    straight: straight ?? this.straight,
    holdForShapes: holdForShapes ?? this.holdForShapes,
    holdTime: holdTime ?? this.holdTime,
    penButton: penButton == null ? this.penButton : penButton(),
    snapHighlights: snapHighlights ?? this.snapHighlights,
    tapePattern: tapePattern == null ? this.tapePattern : tapePattern(),
    tapeRoundEnds: tapeRoundEnds ?? this.tapeRoundEnds,
    steadiness: steadiness ?? this.steadiness,
    writingSound: writingSound ?? this.writingSound,
    writingSoundVolume: writingSoundVolume ?? this.writingSoundVolume,
    writingSounds: writingSounds ?? this.writingSounds,
    favorites: favorites ?? this.favorites,
    quickTouches: quickTouches ?? this.quickTouches,
    rulerUnit: rulerUnit ?? this.rulerUnit,
    iconNames: iconNames ?? this.iconNames,
  );

  Map<String, Object> toJson() => {
    'tool': tool.name,
    'sizes': {
      for (final MapEntry(:key, :value) in sizes.entries) key.name: value,
    },
    'colors': {
      for (final MapEntry(:key, :value) in colors.entries) key.name: value,
    },
    'pinnedSizes': {
      for (final MapEntry(:key, :value) in pinnedSizes.entries) key.name: value,
    },
    'kinds': {
      for (final MapEntry(:key, :value) in kinds.entries) key.name: value.name,
    },
    'eraseWholeStrokes': eraseWholeStrokes,
    'shape': shape.name,
    'straight': [for (final tool in straight) tool.name],
    'holdForShapes': holdForShapes,
    'holdTime': holdTime.inMilliseconds,
    'penButton': penButton?.name ?? 'none',
    'snapHighlights': snapHighlights,
    'tapePattern': ?tapePattern?.name,
    if (tapeRoundEnds > 0) 'tapeRoundEnds': tapeRoundEnds,
    if (writingSound) 'writingSound': true,
    if (writingSoundVolume != defaultWritingSoundVolume)
      'writingSoundVolume': writingSoundVolume,
    if (writingSounds.isNotEmpty)
      'writingSounds': {
        for (final MapEntry(:key, :value) in writingSounds.entries)
          key.name: value?.name ?? _noSound,
      },
    if (steadiness.isNotEmpty)
      'steadiness': {
        for (final MapEntry(:key, :value) in steadiness.entries)
          key.name: value,
      },
    if (favorites.isNotEmpty)
      'favorites': [for (final pen in favorites) pen.toJson()],
    if (!quickTouches.isDefault) 'quickTouches': quickTouches.toJson(),
    'rulerUnit': ?rulerUnit?.name,
    if (!iconNames) 'iconNames': false,
  };
}
