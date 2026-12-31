import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import 'notebook_card.dart';

/// Lays out cards side by side, each with its picture in the shape of a cover
/// and room for its words under that.
class CardGrid extends SliverGridDelegate {
  const CardGrid({
    required this.columns,
    required this.spacing,
    required this.wordsHeight,
  });

  /// How many are side by side; null for as many as it takes for none to be
  /// very wide.
  final int? columns;
  final double spacing;

  /// What `CardWords.heightIn` says.
  final double wordsHeight;

  static const _maxWidth = 212.0;

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) {
    final across = constraints.crossAxisExtent;
    final columns =
        this.columns ?? math.max(1, (across / (_maxWidth + spacing)).ceil());
    final width = math.max(0.0, across - spacing * (columns - 1)) / columns;
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      mainAxisSpacing: spacing,
      crossAxisSpacing: spacing,
      mainAxisExtent: width / NotebookCover.shape.aspectRatio + wordsHeight,
    ).getLayout(constraints);
  }

  @override
  bool shouldRelayout(CardGrid oldDelegate) =>
      oldDelegate.columns != columns ||
      oldDelegate.spacing != spacing ||
      oldDelegate.wordsHeight != wordsHeight;
}
