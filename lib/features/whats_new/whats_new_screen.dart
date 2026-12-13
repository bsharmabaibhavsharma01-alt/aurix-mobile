import 'package:flutter/material.dart';

import '../../app/build_info.dart';
import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/widgets/aurix_background.dart';

/// One new thing in a version.
class WhatsNewItem {
  const WhatsNewItem(this.title, this.icon, this.text, this.where);

  final String title;
  final IconData icon;
  final String text;

  /// Where to find it in the app.
  final String where;
}

/// What V2 added, newest first.
const whatsNewV2 = <WhatsNewItem>[
  WhatsNewItem('Study status in one line', Icons.dashboard_outlined,
      'Ask "study status" for today\'s chapters, homework, next exam and '
          'streak together.',
      'Chat'),
  WhatsNewItem('Ask what is new', Icons.chat_outlined,
      'Ask "what\'s new?" in Chat for the latest features.', 'Chat'),
  WhatsNewItem('Add exams by chat', Icons.event_note_outlined,
      'Say "English exam on 4 January" and AURIX saves it with reminders.',
      'Chat'),
  WhatsNewItem('Exam reminders', Icons.alarm_outlined,
      'A reminder a week before and the evening before each exam, at 8 PM.',
      'Study → Exams'),
  WhatsNewItem('Study report', Icons.ios_share,
      'Share your week, marks, syllabus and exams with a parent or teacher.',
      'More → Weekly review'),
  WhatsNewItem('Revision and chapter quizzes', Icons.quiz_outlined,
      'Chapters come back for revision after 3 days; tap the quiz button '
          'to test yourself.',
      'Study → Today\'s plan'),
  WhatsNewItem('Daily goal and streak', Icons.local_fire_department_outlined,
      'Set minutes to study each day and keep your streak going.',
      'Study → Focus timer'),
  WhatsNewItem('Today\'s study plan', Icons.track_changes,
      'What to study today so every exam is covered in time.',
      'Study, Home, Chat: "aaj kya padhu?"'),
  WhatsNewItem('Syllabus', Icons.checklist_outlined,
      'Paste chapters and tick them as studied and revised.',
      'Study → Syllabus'),
  WhatsNewItem('Marks', Icons.grade_outlined,
      'Test marks, subject averages and your target.',
      'Study → Marks'),
  WhatsNewItem('Homework', Icons.menu_book_outlined,
      'Due at your next class of that subject.',
      'Study → Homework'),
  WhatsNewItem('Study time by subject', Icons.timer_outlined,
      'Pick the subject in the focus timer; see minutes per subject.',
      'Focus timer, Weekly review'),
  WhatsNewItem('School timetable', Icons.schedule,
      'Your classes, with now and next class on Home.',
      'Study → Timetable'),
  WhatsNewItem('Backup and restore', Icons.settings_backup_restore,
      'Save everything to a file and bring it back on a new phone.',
      'Settings → Lock and data'),
  WhatsNewItem('Weekly review', Icons.insights_outlined,
      'Your last 7 days in numbers, with AI tips.',
      'More → Weekly review'),
  WhatsNewItem('Exams and revision plan', Icons.event_outlined,
      'Countdowns and a day-by-day plan into Planner.',
      'Study → Exams'),
  WhatsNewItem('Money', Icons.account_balance_wallet_outlined,
      'What you spent and earned, with a monthly limit.',
      'More → Money'),
  WhatsNewItem('Home-screen widget', Icons.widgets_outlined,
      'Today\'s plan on your Android home screen.',
      'Long-press the home screen → Widgets'),
  WhatsNewItem('Phone calendar', Icons.calendar_month_outlined,
      'Your phone\'s events in Planner, Home and Chat.',
      'Planner'),
  WhatsNewItem('Call or message by name', Icons.contact_phone_outlined,
      'Say "call Papa" and AURIX finds the contact.',
      'Chat'),
];

/// More → What's new: what V2 added and where to find it.
class WhatsNewScreen extends StatelessWidget {
  const WhatsNewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final secondary =
        textTheme.bodySmall?.copyWith(color: AurixColors.textSecondary);
    return Scaffold(
      key: const Key('screen-whats-new'),
      appBar: AppBar(
        backgroundColor: AurixColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text('What\'s new'),
      ),
      body: AurixBackground(
        child: ListView(
          padding: const EdgeInsets.all(AurixSpacing.lg),
          children: [
            Text('V2 complete (Days 211–420) · build ${BuildInfo.version}',
                style: secondary),
            const SizedBox(height: AurixSpacing.md),
            for (final (i, item) in whatsNewV2.indexed)
              Card(
                key: Key('whats-new-$i'),
                color: AurixColors.surface,
                margin: const EdgeInsets.only(bottom: AurixSpacing.sm),
                child: ListTile(
                  leading: Icon(item.icon, color: AurixColors.cyan),
                  title: Text(item.title),
                  subtitle: Text('${item.text}\n${item.where}',
                      style: secondary),
                  isThreeLine: true,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
