import 'package:flutter/material.dart';

import '../../app/build_info.dart';
import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/widgets/aurix_background.dart';

/// One feature and how to use it.
class HelpTopic {
  const HelpTopic(this.title, this.icon, this.how, this.examples);

  final String title;
  final IconData icon;
  final String how;

  /// Things to type or say.
  final List<String> examples;

  bool matches(String q) {
    final t = q.toLowerCase().trim();
    if (t.isEmpty) return true;
    return title.toLowerCase().contains(t) ||
        how.toLowerCase().contains(t) ||
        examples.any((e) => e.toLowerCase().contains(t));
  }
}

const helpTopics = <HelpTopic>[
  HelpTopic('Chat', Icons.chat_bubble_outline,
      'Ask anything in English, Hinglish or Hindi. Add a free Gemini key in '
          'Settings for the best answers; Groq is the backup, and simple '
          'things work offline.',
      ['GST simple shabdon mein samjhao', 'Write a leave letter for school']),
  HelpTopic('Voice', Icons.mic_none,
      'Tap the mic in Chat to speak, or open Talk to AURIX for hands-free '
          'talk. Turn on Read aloud in Settings → Voice.',
      ['Talk to AURIX (Home quick action)']),
  HelpTopic('Memory', Icons.psychology_outlined,
      'AURIX remembers facts you tell it and uses them in answers. See and '
          'edit them in More → Memory.',
      ['Remember that my exam starts on 4 January', 'Forget my exam date']),
  HelpTopic('Reminders and alarms', Icons.alarm,
      'Say what and when. Notifications have Done and Snooze buttons. See '
          'everything in Planner, with a calendar. Tap Show in Planner to '
          'add your phone calendar\'s events too (read only).',
      [
        'Remind me tomorrow at 5 pm to revise physics',
        'Kal subah 6 baje alarm lagao',
        'Aaj ka plan kya hai?',
      ]),
  HelpTopic('Study', Icons.school_outlined,
      'Focus timer, flashcards with spaced review, and quizzes made by AI or '
          'from your cards. Add your exam dates in Study for a countdown and '
          'a day-by-day revision plan in Planner.',
      ['Make 10 flashcards on photosynthesis (in Study)', 'Next exam kab hai?']),
  HelpTopic('Files', Icons.description_outlined,
      'Add a PDF, Word, Excel, PowerPoint or text file in More → Files. Get '
          'a summary, key points, questions, flashcards or a quiz, or ask '
          'about it in Chat by its name.',
      ['Summarise Chapter 5.pdf', 'What does notes.docx say about soil?']),
  HelpTopic('Research and news', Icons.travel_explore,
      'Answers from today\'s web with the sites used, and news by topic with '
          'a short digest. More → Research.',
      ['Search the web: ICSE 2027 date sheet', 'Latest news on cricket']),
  HelpTopic('AI task agent', Icons.auto_awesome_outlined,
      'Write a goal; AURIX plans the steps, you untick what you do not '
          'want, then it adds the tasks, reminders and cards. It never sends, '
          'calls, pays, shares or deletes.',
      ['Plan my preboard revision for the next 2 weeks']),
  HelpTopic('Phone actions', Icons.call_outlined,
      'AURIX opens the phone, Messages, WhatsApp, email or Maps filled in. '
          'You press Call or Send yourself. Say a name and AURIX finds the '
          'number in your contacts, which never leave the phone.',
      [
        'Call 98765 43210',
        'Papa ko call karo',
        'sms Mummy: dinner ready',
        'sms 98765 43210 kal milte hain',
        'India Gate ka rasta batao',
      ]),
  HelpTopic('Goals and habits', Icons.flag_outlined,
      'Habits with days, streaks and a daily reminder; goals with progress. '
          'More → Goals and productivity.',
      ['Read 20 pages, Mon to Fri, 9 PM']),
  HelpTopic('Weekly review', Icons.insights_outlined,
      'More → Weekly review shows your last 7 days: tasks done, focus '
          'minutes, habits and spending, with a chart. "Tips for next week" '
          'asks the AI using only these numbers.',
      ['How was my week?']),
  HelpTopic('Money', Icons.account_balance_wallet_outlined,
      'Tell AURIX what you spent or earned and it sorts it by category and '
          'month. More → Money shows totals, where the money went and a '
          'monthly limit. It stays on your phone.',
      [
        'Spent 200 on books',
        '120 ka khana',
        '1500 mile editing se',
        'Is mahine kitna kharcha hua?',
      ]),
  HelpTopic('Routines', Icons.playlist_play,
      'A few steps that run together: Morning, Study session, Wind down or '
          'your own. Run them by a tap, from Chat, or from a daily '
          'notification.',
      ['Run my morning routine', 'Study session shuru karo']),
  HelpTopic('Home', Icons.dashboard_customize_outlined,
      'Tap Arrange Home at the bottom of Home to show, hide and move cards. '
          'On Android, long-press the phone\'s home screen, choose Widgets '
          'and add AURIX to see today\'s plan without opening the app.',
      []),
  HelpTopic('Safety and privacy', Icons.shield_outlined,
      'Settings → Safety decides what AURIX may do and keeps a log; the '
          'emergency stop pauses everything. Chats are encrypted on the '
          'phone. Settings → Lock and data has App lock, Copy out my data '
          'and Delete everything.',
      []),
  HelpTopic('Study report', Icons.ios_share,
      'More → Weekly review → Share study report makes a short text with '
          'your week, marks, syllabus and exams to send with any app.',
      []),
  HelpTopic('Study goal and streak', Icons.local_fire_department_outlined,
      'Set a daily goal in the focus timer. Each day with focus time adds '
          'to your streak; the home widget shows what to study next.',
      ['mera study streak']),
  HelpTopic('Today\'s study plan', Icons.track_changes,
      'With exam dates and chapters added, Study shows what to study today '
          'so every exam is covered in time, and brings chapters back for '
          'revision after 3 days. Tick each chapter when done, or tap the '
          'quiz button to test yourself.',
      ['aaj kya padhu?']),
  HelpTopic('Syllabus', Icons.checklist_outlined,
      'Study → Syllabus: paste each subject\'s chapters, then tap a chapter '
          'when you have studied it and again when revised.',
      ['Climate chapter ho gaya', 'syllabus kitna hua?']),
  HelpTopic('Marks', Icons.grade_outlined,
      'Study → Marks keeps your test results, the average per subject, and '
          'how close you are to your target. Tap the target to change it.',
      ['maths mein 42/50 aaye', 'mera average kya hai']),
  HelpTopic('Exams', Icons.event_note_outlined,
      'Add exams in Study or tell AURIX the subject and date. It counts down, '
          'reminds you a week before and the evening before, and can make a '
          'revision plan.',
      ['English exam on 4 January', 'next exam kab hai?']),
  HelpTopic('Homework', Icons.menu_book_outlined,
      'Study → Homework, or tell AURIX in Chat. It is due at your next '
          'class of that subject, from the timetable.',
      ['maths homework ex 5.2', 'pending homework?']),
  HelpTopic('Study time by subject', Icons.timer_outlined,
      'In the focus timer, pick what you are studying before you start. '
          'Weekly review shows minutes per subject and flags exams you have '
          'not studied for yet.',
      ['kitna padha is hafte?']),
  HelpTopic('Timetable', Icons.schedule,
      'Study → Timetable: pick a day, add each class with its times, and '
          'copy a day to others. Home shows the class now or next.',
      ['kal ka timetable?', 'next class kaunsi hai?']),
  HelpTopic('Backup and new phone', Icons.settings_backup_restore,
      'Settings → Lock and data → Copy out my data saves a backup file. '
          'On a new phone, install AURIX, open Restore from a copy and pick '
          'that file. Nothing is added twice. Add your AI key again.',
      []),
  HelpTopic('Something went wrong', Icons.bug_report_outlined,
      'Settings → About → Problem log shows errors AURIX noted. Send the '
          'report with any app.',
      []),
];

/// More → Help: how to use each part of AURIX, with things to try.
class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final topics = helpTopics.where((t) => t.matches(_query)).toList();
    return Scaffold(
      key: const Key('screen-help'),
      appBar: AppBar(
        backgroundColor: AurixColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text('Help'),
      ),
      body: AurixBackground(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'AURIX ${BuildInfo.version}: everything below works today. '
              'Things to try are in quotes.',
              style: textTheme.bodySmall
                  ?.copyWith(color: AurixColors.textSecondary),
            ),
            const SizedBox(height: AurixSpacing.md),
            TextField(
              key: const Key('help-search'),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search help',
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: AurixSpacing.md),
            if (topics.isEmpty)
              Text('Nothing found. Try another word, or just ask in Chat.',
                  key: const Key('help-empty'), style: textTheme.bodyMedium),
            for (final t in topics)
              Card(
                color: AurixColors.surface,
                margin: const EdgeInsets.only(bottom: AurixSpacing.sm),
                child: Theme(
                  data: Theme.of(context)
                      .copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    key: Key('help-${t.title}'),
                    leading: Icon(t.icon, color: AurixColors.cyan),
                    title: Text(t.title, style: textTheme.titleSmall),
                    childrenPadding:
                        const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.how, style: textTheme.bodyMedium),
                      for (final e in t.examples)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            '"$e"',
                            style: textTheme.bodySmall
                                ?.copyWith(color: AurixColors.cyan),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
