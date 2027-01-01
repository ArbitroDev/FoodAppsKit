import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:protein_calculator/core/theme.dart';

/// Vertical slider with a few notches, each with its label facing it: the
/// first label at the bottom. Touching a label, or dragging along the
/// track, picks a notch; a drag on the labels scrolls the page instead.
///
/// Drawn like the graduations of the shaker it stands beside: a thin track
/// with short ticks, filled in the accent up to the thumb when [filled].
class NotchedSlider extends StatelessWidget {
  const NotchedSlider({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
    required this.semanticLabel,
    this.semanticValues,
    this.filled = false,
    this.labelsOnLeft = false,
  });

  /// Labels of the notches, from the bottom up.
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;
  final String semanticLabel;

  /// What a screen reader says for each notch, by default its label.
  final List<String>? semanticValues;

  /// Fills the track up to the thumb, for a scale that grows upwards.
  final bool filled;

  /// Puts the labels left of the track, for a slider on the left.
  final bool labelsOnLeft;

  /// Width of the track column, ticks and thumb included.
  static const trackWidth = 26.0;

  /// Space between the track and the labels.
  static const _gap = 6.0;

  /// Largest text size of the labels, so that they stay a few lines long in
  /// the narrow column beside the track.
  static const _maxTextScale = 1.2;

  /// Shortest notch, for a large enough touch target.
  static const _minNotchHeight = 52.0;

  static TextStyle _labelStyle(BuildContext context, {required bool bold}) =>
      Theme.of(context).textTheme.bodyMedium!.copyWith(
        height: 1.25,
        fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
      );

  /// Font size of [label] in a column of [width]: the one of the theme, or
  /// smaller when its longest word, in bold, would not fit on a line and be
  /// cut in the middle.
  static double _fontSizeFor(
    BuildContext context,
    String label,
    double width,
    TextScaler scaler,
  ) {
    final style = _labelStyle(context, bold: true);
    var widest = 0.0;
    for (final word in label.split(' ')) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    return widest <= width
        ? style.fontSize!
        : style.fontSize! * width / widest * 0.98;
  }

  /// Height a slider of [width] needs so that each of [labels] fits beside
  /// its notch, whatever the text size: every notch as tall as the tallest
  /// label, and at least 52 dp.
  static double heightFor(
    BuildContext context,
    List<String> labels,
    double width,
  ) {
    final scaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: _maxTextScale);
    final labelWidth = width - trackWidth - _gap;
    var notch = scaler.scale(_minNotchHeight);
    for (final label in labels) {
      final style = _labelStyle(
        context,
        bold: true,
      ).copyWith(fontSize: _fontSizeFor(context, label, labelWidth, scaler));
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout(maxWidth: labelWidth);
      if (painter.height + 12 > notch) notch = painter.height + 12;
      painter.dispose();
    }
    return notch * labels.length;
  }

  int _indexAt(double dy, double height) {
    final fromTop = (dy / (height / labels.length)).floor();
    return (labels.length - 1 - fromTop).clamp(0, labels.length - 1);
  }

  void _pick(int index) {
    if (index == selected) return;
    unawaited(HapticFeedback.selectionClick());
    onChanged(index);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final values = semanticValues ?? labels;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    Widget labelColumn(double width) {
      // The same text size as the labels, limited below.
      final scaler = MediaQuery.textScalerOf(context)
          .clamp(maxScaleFactor: _maxTextScale);
      return Expanded(
        child: Column(
          children: [
            for (final (index, label) in labels.indexed.toList().reversed)
              Expanded(
                child: Align(
                  alignment: labelsOnLeft
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Text(
                    label,
                    textAlign: labelsOnLeft ? TextAlign.right : TextAlign.left,
                    style: _labelStyle(context, bold: index == selected)
                        .copyWith(
                          fontSize: _fontSizeFor(context, label, width, scaler),
                          color: index == selected
                              ? colors.text
                              : colors.textSecondary,
                        ),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    final track = SizedBox(
      width: trackWidth,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: selected.toDouble()),
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        builder: (context, position, _) => CustomPaint(
          size: Size.infinite,
          painter: _TrackPainter(
            count: labels.length,
            position: position,
            filled: filled,
            ticksOnLeft: labelsOnLeft,
            colors: colors,
          ),
        ),
      ),
    );

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: Semantics(
        slider: true,
        label: semanticLabel,
        value: values[selected],
        increasedValue: selected < labels.length - 1
            ? values[selected + 1]
            : null,
        decreasedValue: selected > 0 ? values[selected - 1] : null,
        onIncrease: selected < labels.length - 1
            ? () => _pick(selected + 1)
            : null,
        onDecrease: selected > 0 ? () => _pick(selected - 1) : null,
        child: ExcludeSemantics(
          child: LayoutBuilder(
            builder: (context, constraints) {
              int indexAt(Offset position) =>
                  _indexAt(position.dy, constraints.maxHeight);
              // Only the track follows a drag, the labels leaving it to the
              // page so that it can still scroll.
              final draggableTrack = GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragStart: (details) =>
                    _pick(indexAt(details.localPosition)),
                onVerticalDragUpdate: (details) =>
                    _pick(indexAt(details.localPosition)),
                child: track,
              );
              final texts = labelColumn(
                constraints.maxWidth - trackWidth - _gap,
              );
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) => _pick(indexAt(details.localPosition)),
                child: Row(
                  children: labelsOnLeft
                      ? [texts, const SizedBox(width: _gap), draggableTrack]
                      : [draggableTrack, const SizedBox(width: _gap), texts],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TrackPainter extends CustomPainter {
  _TrackPainter({
    required this.count,
    required this.position,
    required this.filled,
    required this.ticksOnLeft,
    required this.colors,
  });

  final int count;

  /// Notch of the thumb, fractional while it moves.
  final double position;
  final bool filled;
  final bool ticksOnLeft;
  final AppColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final step = size.height / count;
    double yOf(double index) => size.height - (index + 0.5) * step;
    final x = size.width / 2;
    final bottom = yOf(0);
    final top = yOf(count - 1.0);

    final line = Paint()
      ..color = colors.structure
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(x, top), Offset(x, bottom), line);

    final tick = Paint()
      ..color = colors.structure
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final tickEnd = ticksOnLeft ? x - 11 : x + 11;
    for (var index = 0; index < count; index++) {
      final y = yOf(index.toDouble());
      canvas.drawLine(Offset(x, y), Offset(tickEnd, y), tick);
    }

    final thumbY = yOf(position);
    if (filled) {
      canvas.drawLine(
        Offset(x, bottom),
        Offset(x, thumbY),
        Paint()
          ..color = colors.accent
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas
      ..drawCircle(Offset(x, thumbY), 12, Paint()..color = colors.surface)
      ..drawCircle(Offset(x, thumbY), 9, Paint()..color = colors.accent);
  }

  @override
  bool shouldRepaint(_TrackPainter old) =>
      old.count != count ||
      old.position != position ||
      old.filled != filled ||
      old.ticksOnLeft != ticksOnLeft ||
      old.colors != colors;
}
