import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/ruler_unit.dart';
import '../../core/choice_bar.dart';
import '../view_models/compass_view_model.dart';
import '../view_models/protractor_view_model.dart';
import '../view_models/ruler_view_model.dart';
import 'strip_dial.dart';

/// A card beside a tool that sets something of it exactly: with a dial, or a
/// mark at a time.
class _ToolCard extends StatelessWidget {
  const _ToolCard({
    required this.value,
    required this.dial,
    required this.step,
    required this.onStep,
    required this.choices,
  });

  /// What it's at, in words.
  final String value;
  final Widget dial;

  /// What a mark is, such as "degree".
  final String step;
  final ValueChanged<int> onStep;

  /// Under the dial.
  final List<Widget> choices;

  /// The room around it all.
  static const _margin = 16.0;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: _margin),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Text(value, style: Theme.of(context).textTheme.headlineSmall),
        ),
        Padding(
          // The buttons have 12 of their own around what's seen of them.
          padding: const EdgeInsets.symmetric(horizontal: _margin - 12),
          child: Row(
            children: [
              StepButton(
                icon: LucideIcons.minus,
                label: 'One $step less',
                onStep: () => onStep(-1),
              ),
              Expanded(child: dial),
              StepButton(
                icon: LucideIcons.plus,
                label: 'One $step more',
                onStep: () => onStep(1),
              ),
            ],
          ),
        ),
        for (final choice in choices)
          Padding(
            padding: const EdgeInsets.fromLTRB(_margin, 12, _margin, 0),
            child: choice,
          ),
      ],
    ),
  );
}

String _degrees(int degrees) => '$degrees°';

/// As a screen reader says it.
String spokenDegrees(int degrees) =>
    degrees == 1 ? '1 degree' : '$degrees degrees';

/// To pick what tools measure in.
class _UnitChoice extends StatelessWidget {
  const _UnitChoice({required this.unit, required this.onUnit});

  final RulerUnit unit;
  final ValueChanged<RulerUnit> onUnit;

  @override
  Widget build(BuildContext context) => ChoiceBar(
    choices: const {
      RulerUnit.centimeters: 'Centimeters',
      RulerUnit.inches: 'Inches',
    },
    picked: unit,
    onPicked: onUnit,
  );
}

/// Turns the ruler to any whole degree, or to one of the angles used most.
/// Also has what it measures in.
class RulerAngle extends StatelessWidget {
  const RulerAngle({
    super.key,
    required this.ruler,
    required this.unit,
    required this.onUnit,
  });

  final RulerViewModel ruler;
  final RulerUnit unit;
  final ValueChanged<RulerUnit> onUnit;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: ruler,
    builder: (context, _) => _ToolCard(
      value: _degrees(ruler.degrees),
      step: 'degree',
      onStep: (by) => ruler.turnTo(ruler.degrees + by),
      dial: StripDial.round(
        at: ruler.degrees,
        turnsIn: ruler.turnsIn,
        number: (degrees) => '$degrees',
        label: 'Angle',
        words: spokenDegrees,
        onMoved: ruler.turnTo,
      ),
      choices: [
        ChoiceBar(
          choices: {
            for (final degrees in const [0, 45, 90, 135])
              degrees: _degrees(degrees),
          },
          picked: ruler.degrees,
          onPicked: ruler.turnTo,
        ),
        _UnitChoice(unit: unit, onUnit: onUnit),
      ],
    ),
  );
}

/// Turns the whole protractor.
class ProtractorTurn extends StatelessWidget {
  const ProtractorTurn({super.key, required this.protractor});

  final ProtractorViewModel protractor;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: protractor,
    builder: (context, _) => _ToolCard(
      value: _degrees(protractor.degrees),
      step: 'degree',
      onStep: (by) => protractor.turnTo(protractor.degrees + by),
      dial: StripDial.round(
        at: protractor.degrees,
        turnsIn: protractor.turnsIn,
        number: (degrees) => '$degrees',
        label: 'Turned by',
        words: spokenDegrees,
        onMoved: protractor.turnTo,
      ),
      choices: [
        ChoiceBar(
          choices: {
            for (final degrees in const [0, 90, 180, 270])
              degrees: _degrees(degrees),
          },
          picked: protractor.degrees,
          onPicked: protractor.turnTo,
        ),
      ],
    ),
  );
}

/// Sets the angle that the protractor's arm is at.
class ProtractorArm extends StatelessWidget {
  const ProtractorArm({super.key, required this.protractor});

  final ProtractorViewModel protractor;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: protractor,
    builder: (context, _) => _ToolCard(
      value: _degrees(protractor.arm),
      step: 'degree',
      onStep: (by) => protractor.moveArm(protractor.arm + by),
      dial: StripDial(
        at: protractor.arm,
        least: 0,
        most: 180,
        number: (degrees) => '$degrees',
        label: 'Angle',
        words: spokenDegrees,
        onMoved: protractor.moveArm,
      ),
      choices: [
        ChoiceBar(
          choices: {
            for (final degrees in const [30, 45, 60, 90])
              degrees: _degrees(degrees),
          },
          picked: protractor.arm,
          onPicked: protractor.moveArm,
        ),
      ],
    ),
  );
}

/// Sets how far the compass is open, and what that's measured in.
class CompassOpening extends StatelessWidget {
  const CompassOpening({
    super.key,
    required this.compass,
    required this.onUnit,
  });

  final CompassViewModel compass;
  final ValueChanged<RulerUnit> onUnit;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: compass,
    builder: (context, _) {
      final unit = compass.unit;
      String words(int marks) => unit.lengthOf(marks * unit.part);
      return _ToolCard(
        value: words(compass.opening),
        step: unit == RulerUnit.inches ? 'sixteenth of an inch' : 'millimeter',
        onStep: (by) => compass.open(compass.opening + by),
        dial: StripDial(
          at: compass.opening,
          least: CompassViewModel.leastIn(unit),
          most: CompassViewModel.mostIn(unit),
          whole: unit.parts,
          number: (marks) => '${marks ~/ unit.parts}',
          label: 'Radius',
          words: words,
          onMoved: compass.open,
        ),
        choices: [_UnitChoice(unit: unit, onUnit: onUnit)],
      );
    },
  );
}
