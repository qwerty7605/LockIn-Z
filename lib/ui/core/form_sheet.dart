import 'package:material_ui/material_ui.dart';

import 'layout/window_size.dart';
import 'sheet.dart';

/// A form in a sheet: its [fields], from the title down, which scroll where
/// there's no room for all of them, and its [buttons] under those. The buttons
/// stay in sight, above the keyboard while something is typed.
///
/// Only where that leaves hardly any room for a field, as on a phone on its
/// side with the keyboard open, are they at the end of the fields instead.
class FormSheet extends StatefulWidget {
  const FormSheet({
    super.key,
    this.sides = const EdgeInsets.symmetric(horizontal: sheetMargin),
    required this.fields,
    required this.buttons,
  });

  /// The room at both sides of the fields: none for rows, which have their
  /// own.
  final EdgeInsetsGeometry sides;
  final List<Widget> fields;

  /// Mostly `FormButtons`. Null while there's nothing to do with the form.
  final Widget? buttons;

  @override
  State<FormSheet> createState() => _FormSheetState();
}

class _FormSheetState extends State<FormSheet> {
  /// How high the sheet can be at least for its buttons to stay in sight, with
  /// words of the usual size.
  static const _roomForBoth = 240.0;

  /// Whether there are fields out of sight under the buttons, which a line
  /// above those says.
  bool _goesOn = false;

  bool _note(ViewportNotificationMixin notification, ScrollMetrics metrics) {
    // Not what scrolls inside one of the fields.
    if (notification.depth != 0) return false;
    final goesOn = metrics.extentAfter > 1;
    if (goesOn != _goesOn) setState(() => _goesOn = goesOn);
    return false;
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: coveredBottom(context)),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final buttons = widget.buttons;
        final stay =
            constraints.maxHeight >=
            MediaQuery.textScalerOf(context).scale(_roomForBoth);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: NotificationListener<ScrollMetricsNotification>(
                onNotification: (it) => _note(it, it.metrics),
                child: NotificationListener<ScrollUpdateNotification>(
                  onNotification: (it) => _note(it, it.metrics),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: widget.sides,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: widget.fields,
                          ),
                        ),
                        if (buttons != null && !stay)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              sheetMargin,
                              16,
                              sheetMargin,
                              0,
                            ),
                            child: buttons,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (buttons != null && stay) ...[
              // It has its place without showing too, so nothing moves.
              Divider(height: 1, color: _goesOn ? null : Colors.transparent),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  sheetMargin,
                  8,
                  sheetMargin,
                  12,
                ),
                child: buttons,
              ),
            ],
          ],
        );
      },
    ),
  );
}
