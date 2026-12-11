import 'package:flutter/material.dart';

import '../../core/widgets/coming_soon_view.dart';

/// Planner tab: tasks, reminders, alarms and calendar (Month 3).
class PlannerScreen extends StatelessWidget {
  const PlannerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ComingSoonView(
      key: Key('screen-planner'),
      title: 'Your day, planned',
      icon: Icons.calendar_today_outlined,
      description: 'Tasks, reminders, alarms, routines and your calendar, '
          'all in one place.',
      arrives: 'Month 3',
    );
  }
}
