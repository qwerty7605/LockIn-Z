import 'package:flutter/widgets.dart';

import '../../../domain/models/class_schedule.dart';
import '../../core/time_text.dart';

/// "Mon, Thu · 7:30–9:00 AM · CON101A", or what's still missing.
String describeMeeting(BuildContext context, ClassMeeting meeting) {
  String time(int minute) => minuteText(context, minute);
  const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return [
    if (meeting.weekdays.isEmpty)
      'No day'
    else
      [for (final day in meeting.days) names[day - 1]].join(', '),
    if (meeting.end > meeting.start)
      '${time(meeting.start)}–${time(meeting.end)}'
    else
      'No time',
    if (meeting.room.isNotEmpty) meeting.room,
  ].join(' · ');
}
