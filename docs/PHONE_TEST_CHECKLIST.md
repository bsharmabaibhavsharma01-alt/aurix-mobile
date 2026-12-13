# Phone test checklist (V1)

Nothing in AURIX has been checked on a real phone yet. GitHub only runs the
automatic tests. Use this list on each phone in DEVICES.md (start with the
OPPO A31 on Android 9, the oldest). Tick a line only when it worked on that
phone. When something breaks, open Settings → Problem log and send the
report.

Install: open the newest release on GitHub, tap the APK, allow "Install
unknown apps" for the browser the first time.

## 1. First start
- [ ] AURIX opens, shows the splash, then the welcome screen.
- [ ] Name and language (English, Hinglish, Hindi) are saved; Home greets you.
- [ ] Settings → AI keys: a free Gemini key saves and shows "Online · Gemini".
- [ ] Settings → AI keys: a free Groq key saves as the backup.

## 2. Chat and voice
- [ ] A question gets a streamed answer; Stop works.
- [ ] Turn off Wi-Fi and data: AURIX answers simple things offline.
- [ ] Mic button: Hindi and English are heard and typed in.
- [ ] Read aloud speaks the answer.
- [ ] Voice mode (Talk to AURIX) keeps listening and answering.

## 3. Memory, planner and alarms
- [ ] "Remember that my exam starts on 4 January" shows in Memory.
- [ ] "Remind me in 2 minutes to drink water" rings on time with the screen off.
- [ ] Done and Snooze 10 min on the notification work.
- [ ] "Kal subah 6 baje alarm lagao" rings loudly and wakes the screen.
- [ ] A reminder still rings after the phone restarts.

## 4. Study, files and research
- [ ] Focus timer rings when time is up, even with AURIX closed.
- [ ] Flashcards review and a quiz work.
- [ ] A PDF, a Word file, an Excel file and a PowerPoint file open in Files.
- [ ] "Summarise <file name>" in chat answers from that file.
- [ ] Research answers with sources; News loads for India.

## 5. Agent, phone and routines
- [ ] AI task agent makes a plan; unticked steps are not done.
- [ ] "sms <your own number> test" opens Messages filled in and does not send.
- [ ] "Call <your own number>" opens the dialer and does not call by itself.
- [ ] Long-press the AURIX icon: the four shortcuts open the right screens.
- [ ] A Morning routine set 2 minutes ahead sends a notification; tapping it runs the routine.

## 6. Goals, Home and security
- [ ] A habit reminder rings on a habit day only.
- [ ] Arrange Home hides and moves cards, and the change stays after restart.
- [ ] App lock: fingerprint unlocks; the phone PIN also unlocks.
- [ ] App lock asks again after leaving AURIX (right away / 1 min / 5 min).
- [ ] Hide in recent apps: the app switcher shows a blank card; screenshots are blocked.
- [ ] Copy out my data opens the share sheet with a file named aurix-backup-<date>.json.
- [ ] Delete everything removes chats, memories, tasks, cards, files, habits and goals.

## 7. Phone sizes and text
- [ ] Phone font size set to the largest: no screen is cut off.
- [ ] Rotating the phone (where allowed) does not break any screen.
- [ ] Android back button closes screens and dialogs before leaving the app.

## 8. Battery and storage
- [ ] AURIX does not stay at the top of Settings → Battery after a day.
- [ ] Settings → Apps → AURIX → Storage stays under 150 MB after a week of use.

## 9. V2 (Days 211–410)
- [ ] "Call <a contact's name>" finds the contact after allowing Contacts, and opens the dialer.
- [ ] Planner shows phone calendar events after allowing Calendar (OPPO A31 on Android 9 too).
- [ ] The AURIX widget can be added to the home screen and shows today's plan and the study line.
- [ ] "spent 200 on books" adds a money entry; Money shows the month total and the limit.
- [ ] Restore from a copy on a second phone brings back tasks, decks, habits, money, exams, timetable, marks and syllabus.
- [ ] Study → Timetable: Home shows "Now" during a class and "Next class" after school.
- [ ] Focus timer with a subject picked: Weekly review shows minutes for that subject.
- [ ] "maths homework ex 5.2" adds homework due at the next Maths class.
- [ ] "maths mein 42/50 aaye" saves the mark; Study → Marks shows the average.
- [ ] Syllabus: pasting a list of chapters adds each one; tapping cycles studied and revised.
- [ ] Today's plan shows chapters; the quiz button opens a quiz (with an AI key).
- [ ] "English exam on 4 January" adds the exam; the 8 PM reminder rings the evening before.
- [ ] Share study report opens the share sheet with the report text.
- [ ] More → What's new opens and lists the V2 features.

Who checked, phone, date:
