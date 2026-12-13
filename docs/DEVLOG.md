# AURIX development log

Status words: **Planned** → **Built** (CI tests pass) → **Verified** (checked on a phone).

## V2, Days 411–420 — 2026-12-13 (study status; V2 complete)

Built:
- Chat: "study status" / "padhai ka status" gives four lines: today's minutes against the goal and the streak, today's chapters, homework count and the next exam.
- What's new now says V2 is complete (Days 211–420). This is the last part of the planned 420 days; work stops here until asked.

Status: waiting for CI.

## V2, Days 401–410 — 2026-12-13 (phone checks for V2, "what's new" in Chat)

Built:
- docs/PHONE_TEST_CHECKLIST.md has a new section 9 with one check for each V2 feature, to tick on the OPPO A31 and the other phones.
- Chat: "what's new?" / "kya naya hai" lists the newest V2 features and points to More → What's new.

Status: Built. CI build 56 published AURIX-1.0.56 (401 tests, coverage 91.9%). Not yet verified on a phone.

## V2, Days 391–400 — 2026-12-13 (What's new, V2 notes)

Built:
- More → What's new: every feature V2 has added so far (18 of them), each with one line on what it does and where to find it.
- docs/RELEASE_NOTES_V2.md: the same list for the GitHub release page, with what still needs a phone check.

Status: Built. CI build 55 published AURIX-1.0.55 (400 tests, coverage 91.9%). Not yet verified on a phone.

## V2, Days 381–390 — 2026-12-13 (add exams by chat)

Built:
- Chat understands "English exam on 4 January", "maths ka paper 10 jan ko hai", "hindi exam 20/12", "geography exam December 18th" and "computer test kal hai". It saves the exam in Study (the next such date if no year is given) with the two 8 PM reminders, and says when it is.
- The same exam said twice is not added twice. A message with no subject, like "my exam starts on 4 January", is still kept as a memory, and questions ("when is the maths exam?") still get an answer instead.

Status: Built. CI build 54 published AURIX-1.0.54 (398 tests, coverage 91.9%). Not yet verified on a phone.

## V2, Days 371–380 — 2026-12-12 (exam reminders)

Built:
- Adding an exam now has "Remind me a week before and the evening before (8 PM)", ticked by default. It puts two reminders in Planner ("Hindi exam in a week", "Hindi exam tomorrow") that ring like other reminders; times already past are skipped.
- Removing an exam removes its reminders too.

Status: Built. CI build 53 published AURIX-1.0.53 (396 tests, coverage 91.9%). Not yet verified on a phone.

## V2, Days 361–370 — 2026-12-12 (shareable study report)

Built:
- Weekly review → "Share study report": a plain text report for a parent or teacher with the last 7 days (focus minutes and streak, tasks, habits), focus by subject, marks against the target, syllabus progress per subject and the coming exams. Parts with nothing in them are left out.
- It goes through the same "Share your data" check as other sharing, and the phone's share sheet lets you pick the app (WhatsApp, mail and so on). Nothing is sent by AURIX itself.

Status: Built. CI build 52 published AURIX-1.0.52 (395 tests, coverage 91.9%). Not yet verified on a phone.

## V2, Days 351–360 — 2026-12-12 (spaced revision and chapter quizzes)

Built:
- Each chapter now remembers the day it was marked studied (kept in storage; older chapters without a date are left alone).
- Today's plan adds up to two revisions of chapters studied 3 or more days ago, oldest first, for subjects with an exam coming, even before every chapter is studied. So what you read on Monday comes back on Thursday.
- "Quiz me" on each chapter in Today's plan and in Syllabus makes a 5-question AI quiz on "ICSE Class 10 <subject>: <chapter>" and opens it. Without a free AI key it says how to add one.

Status: Built. CI build 51 published AURIX-1.0.51 (392 tests, coverage 91.8%). Not yet verified on a phone.

## V2, Days 341–350 — 2026-12-12 (daily goal, streak, widget study line)

Built:
- Daily study goal: pick 30 min to 3 h in the focus timer (default 1 hour). The Study focus card shows a bar and "45 of 60 min today".
- Study streak: days in a row with some focus time, shown as "🔥 3-day streak". It stays alive until today is over, so a run that ended yesterday still counts this morning.
- Android home widget: one extra line with today's first chapter from the study plan and how much homework is due by tomorrow ("🎯 Study Climate · 📚 1 homework due").
- Chat: "mera study streak" / "kitne din se padh raha hoon" gives the streak, the best run in the last year, and today's minutes against the goal. Habit streaks are left to habits.

Status: Built. CI build 50 published AURIX-1.0.50 (388 tests, coverage 91.8%). Not yet verified on a phone.

## V2, Days 331–340 — 2026-12-12 (today's study plan)

Built:
- Study → Today's plan: for each exam in the next 45 days, the chapters not started are spread over the study days left (other exam days are not study days), so a subject with 5 chapters and 3 days left gets 2 today. When every chapter is studied, revising is planned the same way. Nearest exam first, up to 6 chapters. The tick marks a chapter studied (or revised).
- Home's Today card shows the first chapter to study, and how many more are planned.
- Chat: "aaj kya padhu?" / "what should I study today?" lists today's chapters; with nothing to plan it says what to add, and mentions pending homework.

Status: Built. CI build 49 published AURIX-1.0.49 (382 tests, coverage 91.7%). Not yet verified on a phone.

## V2, Days 321–330 — 2026-12-12 (syllabus tracker)

Built:
- Study → Syllabus: paste a subject's chapter list (numbering like "1." or "Ch 3 -" is removed, duplicates skipped). Tap a chapter to move it from not started → studied → revised. Each subject shows a bar with "2 of 5 studied · 1 revised".
- Each exam in Study → Exams now shows "syllabus 40%" for its subject.
- Chat: "Climate chapter ho gaya", "revised Minerals" mark the chapter named; "syllabus kitna hua?" or "geography syllabus?" gives the progress, and for one subject, the chapters not started yet. No AI needed.
- The syllabus is in the backup file, restore brings it back (no duplicates), and Delete everything clears it.

Status: Built. CI build 48 published AURIX-1.0.48 (375 tests, coverage 91.7%). Not yet verified on a phone.

## V2, Days 311–320 — 2026-12-12 (marks tracker)

Built:
- Study → Marks: add each test (subject, marks, out of, optional name). Each subject shows its average with a bar and an arrow when the latest test went up or down. The overall percent (each subject counted the same, as on a report card) is compared with your target, 90% to start; tap the target to change it.
- Chat: "maths mein 42/50 aaye", "got 18 out of 20 in English" save a result and give the new subject average; "mera average kya hai" / "how are my marks" lists every subject and how far you are from the target. All worked out on the phone, no AI.
- Marks are in the backup file, restore brings them back, and Delete everything clears them.

Status: Built. CI build 47 published AURIX-1.0.47 (370 tests, coverage 91.7%). Not yet verified on a phone.

## V2, Days 301–310 — 2026-12-12 (homework tracker)

Built:
- Study → Homework: add the subject (or tap one from your exams and timetable) and what to do. It is due at that subject's next class after today, found from the timetable, or tomorrow if there is none; you can pick another date. Tick it off when done.
- Chat: "maths homework ex 5.2", "English ka homework essay on trees", "science homework kal tak page 40" add it the same way; "pending homework?" lists what is left, soonest first. "Remind me to do homework at 5 pm" stays a normal reminder.
- Homework is a Planner task (so it also shows in Planner and the backup), and Home shows how many are due by tomorrow.

Status: Built. CI build 46 published AURIX-1.0.46 (364 tests, coverage 91.6%). Not yet verified on a phone.

## V2, Days 291–300 — 2026-12-12 (study time by subject)

Built:
- Focus timer → "Studying": pick a subject before you start. The chips list subjects with a coming exam first, then timetable subjects, plus "Other" to type one. Each finished focus session adds its minutes to that subject for the day, and the timer shows today's minutes per subject.
- Weekly review → "Focus by subject": a bar for each subject this week, "Most studied", and a line for any subject whose exam is within 14 days but got no focus time this week. The AI tips also get these minutes (subject names only, no task names).
- Chat: "kitna padha is hafte?" / "how much did I study this week?" gives the week's minutes, the split by subject and the exams not studied yet, without the AI.

Status: Built. CI build 45 published AURIX-1.0.45 (357 tests, coverage 91.5%). Not yet verified on a phone.

## V2, Days 281–290 — 2026-12-12 (school timetable)

Built:
- Study → Timetable: pick a day (Mon–Sun), add each class with its subject and times ("8:00", "2:30 pm"). Classes that overlap are marked, the class going on now is highlighted, and "Copy this day to…" fills another day in one tap.
- Home's Today card shows "Now: English until 9:20 AM", or the next class (today, tomorrow or the next school day).
- Chat answers "kal ka timetable?", "friday ko kaunsi class hai?" and "next class kaunsi hai?" from the saved timetable, without the AI. "What is a class in Java" is not taken as a timetable question.
- The backup file now also holds exams and the timetable, restore brings them back, and Delete everything clears them.

Status: Built. CI build 44 published AURIX-1.0.44 (349 tests, coverage 91.5%). Not yet verified on a phone.

## V2, Days 271–280 — 2026-12-12 (backup file and restore)

Built:
- Settings → Lock and data → Copy out my data now shares a file named aurix-backup-YYYY-MM-DD.json (save it to Files or Drive, or send it with any app). It keeps task times, repeats and stars, habit days and reminder times, goal target dates and money categories.
- Restore from a copy: pick that file, see what it holds, then AURIX adds only what is not on the phone yet (tasks by title and date, decks and cards, habits, goals, money entries, memories and chats). Restoring the same file twice adds nothing twice. AI keys and files are never in the copy.
- A file that is not an AURIX copy is refused with a plain message.

Status: Built. CI build 43 published AURIX-1.0.43 (339 tests, coverage 91.3%). Not yet verified on a phone.

## V2, Days 261–270 — 2026-12-12 (weekly review)

Built:
- More → Weekly review: the last 7 days (today included) — tasks finished, focus minutes, habits done out of the habit days, the best streak, overdue items, and money spent compared with the week before. A small chart shows tasks and focus sessions for each day.
- "Tips for next week" asks the AI for three tips using only these numbers (no task names, notes or amounts per item); without a free key it says how to add one.
- "how was my week?" / "is hafte ka review" in Chat gives the same summary.

Status: Built. CI build 42 published AURIX-1.0.42 (337 tests, coverage 91.6%). Not yet verified on a phone.

## V2, Days 251–260 — 2026-12-12 (exams and revision plan)

Built:
- Study → Exams: add each paper with its date; each shows a countdown ("in 7 days", amber in the last 3 days).
- Make revision plan: a day-by-day plan up to the last exam goes into Planner as tasks ("Revise English"), after a preview of how many. The day before an exam is for that subject only, exam days stay free, other days take the two nearest subjects in turns. Pressing it again adds only what is missing.
- Home's Today card shows the next exam; "next exam kab hai?" in Chat lists the coming exams.

Status: Built. CI build 41 published AURIX-1.0.41 (332 tests, coverage 91.4%). Not yet verified on a phone.

Phone check: add the preboard dates, make the plan, and check Planner shows a revision task each day.

## V2, Days 241–250 — 2026-12-12 (money tracker)

Built:
- Tell AURIX in Chat what you spent or earned: "spent 200 on books", "₹150 auto", "kharcha 300 petrol", "120 ka khana", "khane pe 120 kharch kiye", "earned 1500 from editing", "1500 mile editing se". It saves it, picks a category (Food, Travel, Study, Bills, Shopping, Fun, Health, Other) and says this month's total.
- "is mahine kitna kharcha hua?" / "how much did I spend last month?" answers with spent, earned and the top categories.
- More → Money: month by month (spent, earned, left), where the money went by category, every entry with delete, an Add button, and a monthly limit with a warning at 80% (also in Chat).
- Saved in the encrypted database (version 8; older databases upgrade and keep everything). Included in Copy out my data and Delete everything. Amounts are kept in paise so totals are exact.

Status: Built. CI build 40 published AURIX-1.0.40 (325 tests, coverage 91.3%). Not yet verified on a phone.

Phone check: say "spent 50 on chai", open More → Money and check it shows under Food.

## V2, Days 231–240 — 2026-12-12 (home-screen widget)

Built:
- Android home-screen widget: long-press the home screen → Widgets → AURIX. It shows today's plan and phone calendar events in time order (up to 5 lines, "+N more" after that) and how many habits are left. Tapping it opens AURIX.
- AURIX updates the widget whenever a task, reminder, event or habit changes, and Android refreshes it every 30 minutes.
- Built into AURIX itself (no extra library): AurixWidgetProvider reads the summary AURIX saves.
- iPhone widgets need a separate WidgetKit part and a signed build; they stay Planned.

Status: Built. CI build 39 published AURIX-1.0.39 (318 tests, coverage 91.2%). Not yet verified on a phone.

Phone check: add the AURIX widget, add a reminder for today in AURIX, go back to the home screen and check the widget shows it.

## V2, Days 221–230 — 2026-12-12 (phone calendar)

Built:
- Planner → Today has a "Show" card that adds your phone calendar's events (Google Calendar, Samsung, iCloud…). AURIX asks the phone for permission once.
- Events show under Today ("From your phone calendar"), under Upcoming (next 7 days) and in the Calendar view, with their time and calendar name. They also count on the Today tab and the calendar dots.
- Home's Today card shows how many events you have today and the first one; "aaj ka plan kya hai?" in Chat lists them too.
- Read only: AURIX never adds, changes or deletes phone calendar events, and the events stay on the phone (not sent to an AI unless you paste them into a question).
- Built without an extra library: a small reader in AURIX itself (Android CalendarContract, iPhone EventKit). Android: READ_CALENDAR permission. iPhone: calendar usage text. The iPhone build check runs again for this.

Status: Built. CI build 38 published AURIX-1.0.38 (312 tests, coverage 91.2%); the iPhone build check passed. Not yet verified on a phone.

Phone check: tap Show in Planner, allow Calendar, and check today's Google Calendar events appear with the right times, including an all-day event.

## V2, Days 211–220 — 2026-12-12 (contacts by name)

V2 runs from Day 211 to Day 420 (Home now shows "Day 220 of 420"), in 10-day parts.

Built:
- Call or message people by name: "call Papa", "Bittu bhaiya ko call karo", "sms Mummy: dinner ready", "whatsapp Rahul: reaching in 10 min". AURIX finds the number in the phone's contacts and shows the usual card; you press Open, then Call or Send yourself.
- One exact match is used straight away; several matches are listed so you can say the full name; no match or no number says so.
- Contacts are read only on the phone, only when you ask for someone by name, and are never sent to an AI. Android asks for the Contacts permission the first time; if you say no, AURIX asks you to type the number.
- Android: READ_CONTACTS permission. iPhone: contacts usage text.

Status: Built. CI build 37 published AURIX-1.0.37 (304 tests, coverage 91.2%). Not yet verified on a phone.

Phone check: allow Contacts, say "call <someone saved>", check the dialer opens with the right number and does not call by itself.

## Days 201–210 — 2026-12-12 (V1)

Built:
- Version 1.0: builds are now numbered 1.0.<build> (APK AURIX-1.0.<build>-arm64.apk and friends).
- More → Help: how to use every part of AURIX, with things to type or say, and a search box.
- Coming to AURIX on Home now shows V2 (contacts and phone calendar, home-screen widget) and V3 (smart home).
- docs/RELEASE_NOTES_V1.md: what V1 does, how to install, what it costs (₹0) and what comes next.
- This build also runs the iPhone build check on GitHub (unsigned; checks that the iPhone app compiles).

Status: Built. CI build 36 published AURIX-1.0.36 (arm64 35 MB, arm32 31 MB, full 93 MB); 298 tests, coverage 91.4%; the iPhone build check passed (unsigned). Not yet verified on a phone.

V1 summary (Days 1–210): chat, voice, memory, planner and alarms, study tools, files, research and news, AI task agent, phone actions, goals and habits, routines, an arrangeable Home, help, safety, encryption, App lock and a problem log. All pass the automatic tests; none is checked on a phone yet.

## Days 191–200 — 2026-12-12 (speed and smaller downloads)

Built:
- Smaller APKs: each release now also has AURIX-<version>-arm64.apk (almost every phone from 2017 on, including the OPPO A31, A51, F19 Pro and F25 Pro) and AURIX-<version>-arm32.apk, next to the full APK (about 93 MB, which works everywhere). Use the same kind of file each time: going from a small one back to the full one needs AURIX uninstalled first.
- Word, Excel, PowerPoint and text files over 512 KB are opened on a background thread, so the screen does not freeze while AURIX reads them.
- "Show full text" draws a long file a paragraph at a time, so it opens at once instead of laying out up to 400,000 characters together.
- Fixed a text clean-up step that could take minutes on a file full of spaces.
- Finding the parts of a file that match a question no longer builds a pattern for every piece.

Status: Built. CI build 35 published AURIX-0.1.35.apk (93 MB) plus the new arm64 (35 MB) and arm32 (31 MB) APKs; 296 tests, coverage 91.3%. Not yet verified on a phone.

## Days 181–190 — 2026-12-12 (Month 7 starts: testing)

Built:
- Settings → About → Problem log: anything that breaks inside AURIX is noted here, only on this phone (the last 30, newest first, with which part of AURIX failed). Send the report with any app, or clear it. AURIX now keeps running after such an error instead of closing.
- docs/PHONE_TEST_CHECKLIST.md: every feature to check on each test phone, starting with the OPPO A31 on Android 9.
- A second end-to-end test of a study day: a reminder by chat lands in Planner and is scheduled, a habit is added, a Study session routine starts the focus timer, App lock asks again after leaving the app.

Status: Built. CI build 34 published AURIX-0.1.34.apk (293 tests, coverage 91.3%). Not yet verified on a phone.

## Days 161–180 — 2026-12-11 (Month 6 finish: routines and personalisation)

Built (routines, Days 161–170):
- More → Routines. Start from Morning (greeting, today's plan, habits left, India headlines, 7 AM), Study session (focus timer, then Study) or Wind down (habits left, a note, then Planner, 10 PM), or build your own with up to 10 steps: say something, today's plan, habits left, add a task, start a focus session, top headlines by topic, open a screen.
- Run it with a tap, by saying "run my morning routine" / "study session shuru karo" in Chat, or let it remind you every day or Mon to Fri. Tapping the notification opens the routine and runs it. "Read it aloud" speaks each step.
- Routines only work inside AURIX: they never send, call, pay, share or delete. Adding a task still follows Safety, and emergency stop keeps them from running.

Built (personalisation, Days 171–180):
- Home → Arrange Home: switch cards on or off and move them up or down (Quick actions, AI brain, Recent chat, Today, Habits and routines, Build progress, Coming to AURIX). Reset puts everything back.
- New Home card: habits left today with a tick box each, and one-tap buttons for your routines.

Status: Built. In CI build 33 (AURIX-0.1.33.apk, 288 tests, coverage 91.3%; build 28 itself was stopped). Not yet verified on a phone.

Phone check: make a Morning routine for 2 minutes from now, wait for the notification, tap it and check the routine runs.

Month 6 summary (Days 151–180): goals and habits, app lock, copy out or delete your data, routines, a Home you can arrange.

## Fix — 2026-12-11: back button closed the app

- Problem: after opening a screen inside Study (decks, quizzes) or other screens opened on top (documents, dialogs, sheets), the phone's back button closed the whole app instead of going back. The app then had to be opened again.
- Cause: those screens open with Navigator.push on the root navigator, which go_router's back handling does not track.
- Fix: an app-wide back button handler (lib/app/back_button.dart) first closes whatever is open on top, then lets go_router handle tabs, Home and "press back again to close".
- Test: opening a screen on top of Study, then back, returns to Study and then Home without closing the app.

## Days 151–160 — 2026-12-11 (Month 6 starts: goals, habits, app lock)

Built (goals and habits, Days 151–155):
- More → Goals and productivity. Habits: pick the days (every day, Mon to Fri, or your own), tick today, see the streak (days that are not habit days do not break it). An optional daily reminder rings on the habit days.
- Goals: a title, why it matters, a target date, and progress from 0 to 100%.
- Saved in the encrypted database (version 7; older databases upgrade and keep everything).

Built (security, Days 156–160):
- Settings → Lock and data → App lock: AURIX asks for your fingerprint, face or phone PIN when it opens, and again when you come back (right away, after 1 minute or after 5 minutes). Turning it on or off also asks, so nobody can lock you out or switch it off. A phone with no screen lock is told to set one first. The phone's PIN always works, so a wet finger never locks you out.
- Hide in recent apps (Android): blocks screenshots and the preview in the app switcher.
- Copy out my data: a readable text file (memories, planner, study cards, habits, goals, chats, file names) sent with any app you pick. AI keys are never in it.
- Delete everything: shows how many chats, memories, tasks, cards, files, habits and goals will go, asks, then deletes them and their reminders. AI keys and settings stay.
- Android: MainActivity is now a FlutterFragmentActivity with an AppCompat theme (needed for the fingerprint prompt), USE_BIOMETRIC permission. iPhone: Face ID usage text.
- Smart home shows in More as coming after V1.

Status: Built. CI build 26 published AURIX-0.1.26.apk (264 tests, coverage 90.8%; the APK builds with the new fingerprint-ready activity). Not yet verified on a phone.

Phone check: turn on App lock, close AURIX, open it again and unlock with fingerprint and then with the PIN.

## Days 121–150 — 2026-12-11 (Month 5: AI task agent and phone integrations)

Built (agent, Days 121–135):
- AI task agent (More → AI task agent): write a goal like "Plan my ICSE preboard revision for the next 2 weeks". AURIX makes a short plan of steps (tasks, reminders, alarms, facts to remember, flashcard decks, web searches, notes), shows them with times, and you untick any you do not want. Only then does it carry them out, one by one, showing the result of each.
- The agent works only inside AURIX: it can never send, call, pay, share or delete. Unknown actions and reminders in the past are dropped from a plan before you see it. Emergency stop keeps it from acting. Every step still goes through Safety and the audit log.

Built (phone, Days 136–150):
- In Chat (or by voice): "call 98765 43210", "9876543210 pe call karo", "sms 9876543210 kal milte hain", "whatsapp karo: reaching in 10 min", "email teacher@school.in about leave: …", "navigate to India Gate", "Connaught Place ka rasta batao". AURIX shows a card; Open → the safety question shows exactly what will be filled in → the phone, Messages, WhatsApp, email or Maps app opens with it filled in. You press Call or Send yourself; AURIX never sends on its own.
- Share any AURIX answer with the share button under it (follows "Share your data" in Safety).
- Long-press the AURIX icon for shortcuts: Talk to AURIX, Ask AURIX, Planner, Study and focus.
- Reminder and alarm notifications now have Done and Snooze 10 min buttons. Done ticks the item in Planner; Snooze moves it 10 minutes later (a repeating one rings once more without changing its time).
- In voice mode, a spoken "call …" shows an Open button.
- Android: package queries for the phone, Messages and email apps (Android 11+).

Planned (needs the phone itself): calling or messaging a contact by name (contacts permission), reading the phone's calendar, a home-screen widget.

Status: Built. CI build 26 published AURIX-0.1.26.apk (264 tests, coverage 90.8%; the APK builds with the new fingerprint-ready activity). Not yet verified on a phone.

Phone check: try "sms 98xxxxxxxx test" with your own number and check Messages opens with the text and does not send. Set a reminder for 2 minutes and tap Snooze on the notification.

Month 5 summary (Days 121–150): AI task agent, phone actions that open other apps filled in, sharing, icon shortcuts, reminder buttons.

## Days 111–120 — 2026-12-11 (Month 4 finish)

Built:
- Excel (.xlsx) and PowerPoint (.pptx) files can be added too: Excel sheets are read row by row with their names, PowerPoint slide by slide (shown as pages).
- Files in Chat: mention a saved file by name, like "explain alluvial soil from my Soils notes" or "Physics.pdf mein Newton ka teesra niyam kya hai", and AURIX answers from that file ("From Soils.pdf: …").
- Fixed: the Home header could be a few pixels too wide with very large text once the day number reached three digits; the name and badge now shrink slightly instead.
- Home "Today" card is now real: today's tasks, reminders and alarms (late ones marked), focus minutes, and buttons for Planner and News. (It still said "Planner arrives in Month 3".)

Status: Built. CI build 25 published AURIX-0.1.25.apk (230 tests, coverage 91.4%, all screenshots pass again). Not yet verified on a phone.

Month 4 summary (Days 91–120): files and documents (PDF, Word, Excel, PowerPoint, text) with summaries, questions, flashcards and quizzes; web research with sources; news with a digest.

## Fix — 2026-12-11: newer Gemini keys

- Gemini keys that start with "AQ" (the newer format) no longer show the "keys usually start with AIza" warning. Both "AIza" and "AQ" are accepted, in any letter case. The Settings hint now reads "AIza… or AQ…".
- Tests added for AQ keys.

## Days 101–110 — 2026-12-11 (research and news)

Built:
- Research (More → Research and news): ask anything that needs today's web. AURIX asks Gemini with Google Search turned on, shows a short answer and the web pages it used, numbered, and what it searched for. Free with a Gemini key; without one it says so.
- In Chat: "search the web for …", "research …", "… google karo", "… internet pe dekho" give a web answer with its sources.
- News: Top stories, India, World, Technology, Science, Business, Sports, Health and Education from Google News' free RSS feeds (no key), in Hindi when the app is in Hindi. Pull down to refresh. "Summarise these headlines" makes a short digest with the AI.
- Opening a source or a news story follows "Open web links" in Safety (asks first by default, showing the site), and only https links open.
- Web pages and headlines are sent to the AI as material, never instructions.
- Android: package query so links open in the browser on Android 11+.

Status: Built. CI build 22 published AURIX-0.1.22.apk (227 tests, coverage 91.6%). The screenshot step failed on Home with very large text (the "Day 110" badge pushed the header 2 to 6 pixels too wide); fixed in Days 111–120. Not yet verified on a phone.

Phone check: Research → "ICSE 2027 exam date sheet", check the sources; News → Education, tap a story.

## Days 91–100 — 2026-12-11 (Month 4 starts: files and documents)

Built:
- Files and documents (More → Files and documents): add a PDF, Word (.docx), text, Markdown, CSV or JSON file up to 20 MB from the phone's file picker.
- AURIX keeps only the text, in the encrypted database (version 6). The file on the phone is not copied or changed.
- For each file: Summary, Key points, Explain simply, ask any question, make a flashcard deck, or a quiz. Long files are split into parts, and only the parts that match the question go to the AI.
- The file's text is sent as material, never as instructions, and AURIX answers only from the file and says when the answer is not in it.
- Clear messages for scanned PDFs (no text), locked PDFs, unsupported types and big files. Reading follows "Read files you pick" in Safety; deleting asks first.
- PDF text uses PDFium (pdfrx, free and open source). Word files are read directly (no extra service).
- Fixed: on first use, saved memories, planner items, flashcards or files could load just after a new one was added and hide it until the next start. Every change now waits for the saved list to load first.
- Home no longer lists files as "coming soon".

Status: Built, in CI build 22 (AURIX-0.1.22.apk). Not yet verified on a phone.

Phone check: add a chapter PDF from Downloads, tap Key points, then ask a question about it (needs a Gemini or Groq key).

## Days 81–90 — 2026-12-11 (Month 3 finish: study tools, MVP)

Built:
- Study tab (it was a "coming soon" page) with three tools.
- Focus timer (Pomodoro): 15, 25, 45 or 60 minutes of focus and a 5, 10 or 15 minute break; start, pause, resume, skip, reset. Rings when time is up even if AURIX is closed, and counts today's sessions and minutes.
- Flashcards: decks for each chapter; add cards by hand, from pasted notes ("Term - meaning", "Term: meaning", "Q: … A: …"), or let AI make them from a topic or a paragraph. Review one card at a time; "I knew it" moves a card to a later review (1, 3, 7, 14 days), "Again" brings it back today (Leitner spaced repetition).
- Quizzes: "Quiz me" on any deck works offline (the other cards' answers become the wrong options). On the Study tab, type any topic for a 5 or 10 question AI quiz (easy, medium, hard) with explanations; it needs a free Gemini or Groq key and says so if there is none.
- Deleting a deck asks first (Safety → Delete).
- Stored in the encrypted database (version 5, with a tested upgrade).
- Home no longer lists study as "coming soon"; README lists what works at the MVP.

MVP (Day 90): chat with Gemini and Groq, voice, memory, planner with reminders and alarms, study tools, safety controls, all encrypted on the phone and built for Android 9 and newer.

Status: Built. CI build 21 published AURIX-0.1.21.apk (205 tests, coverage 92.1%). Not yet verified on a phone.

Phone check: make a deck "Physics", paste two lines like "Unit of force - Newton", review them, then start a 25 minute focus session and leave the app; it should ring at the end.

Month 3 summary (Days 61–90): planner, reminders, alarms, calendar, focus timer, flashcards and quizzes.

## Days 61–80 — 2026-12-11 (Month 3: planner, reminders, alarms, calendar)

Built:
- Planner tab (it was a "coming soon" page): Today (with late items and items with no date), Upcoming, Calendar and Done. Tap + to add a task, reminder or alarm with a date, time, repeat (once, every day, Mon to Fri, every week), notes and an Important star. Tick to finish, tap to edit, swipe to delete (with Undo).
- Reminders and alarms ring as phone notifications at the exact time, even after a restart. Alarms use the alarm sound and can turn the screen on. If exact alarms are not allowed, they ring a few minutes late instead of not at all.
- Say it in Chat (no AI needed): "remind me to call Ma at 5 pm", "remind me tomorrow at 7:30 to revise chemistry", "remind me in 10 minutes…", "kal subah 6 baje gym jana yaad dilana", "shaam saade 7 baje … yaad dila dena", "subah 5:30 ka alarm lagao", "wake me up at 6 every day", "add task buy geometry box", "कल 5 बजे दवाई याद दिलाना". Understands today, kal, parso, weekdays, dates like 4 January, "saade/sawa/paune", subah/shaam/raat.
- "show my tasks", "what's my plan for tomorrow", "aaj ke kaam" list the planner in Chat. If nothing is planned for today, the question goes to the AI so it can help plan.
- Calendar: month grid with dots on busy days; tap a day to see its items (repeating ones included).
- Safety: reminders follow "Create reminders" and alarms follow "Set alarms" in Settings → Safety, and are in the audit log.
- Stored in the encrypted database (version 4, with a tested upgrade).
- Android: notification, exact alarm and restart permissions; library desugaring for older Android versions (Android 9 included). iPhone: reminders show while the app is open.
- Tests: the time reader in English, Hinglish and Hindi, the planner rules, ringing and cancelling, the screens, chat commands, and the database upgrade.

Status: Built. CI build 20 published AURIX-0.1.20.apk (192 tests, coverage 92.2%). Not yet verified on a phone.

Phone check (needs a phone; cannot be tested on GitHub): allow notifications when asked, say "remind me in 2 minutes to drink water", lock the phone and wait. Then set an alarm 2 minutes ahead and check it rings with the alarm sound. On OPPO phones, AURIX may need "Allow auto-start" and no battery limits in the phone settings for reminders after a restart.

## Days 41–60 — 2026-12-11 (Month 2 finish: memory)

Built (personal memory):
- Say or type "remember that my exam is on 4 January", "yaad rakho ki …", "… yaad rakhna" or "याद रखो कि …" and AURIX saves it at once, without using the AI.
- "forget …", "… bhool jao" or "… भूल जाओ" finds the matching memory and deletes it after one tap on Forget.
- "what do you remember?", "kya yaad hai?" lists what AURIX knows.
- When a message states a lasting fact ("my birthday is on 5 May", "mera naam …"), a small card above the chat box offers to remember it. Nothing is saved without the tap.
- Every answer now uses the saved memories (up to 40, newest first) in the instructions sent to Gemini or Groq.
- Memory screen (More → Memory, or Settings → Memory): add, edit, forget one, forget everything, and a switch to turn memory off.
- Safety: "Remember facts" follows its safety level (Safe saves at once, Ask first waits for a tap, Blocked refuses). Forgetting uses the "Delete" rule. Everything is in the audit log.
- Stored in the same encrypted database (version 3, with an upgrade that keeps old chats; a test checks the upgrade). Up to 200 memories; the oldest go first.
- Replies to memory commands follow the app language (English, Hinglish, Hindi).
- Home no longer lists voice and memory as "coming soon".

Status: Built. CI build 19 published AURIX-0.1.19.apk (172 tests, coverage 93.1%). Not yet verified on a phone.

Phone check: in Chat say "yaad rakho ki mera exam 4 January ko hai", then ask "mera exam kab hai?" (needs a Gemini key). Open More → Memory and edit or forget it.

Month 2 summary (Days 31–60): voice input and read-aloud in Hindi and English, hands-free voice mode, voice settings, and personal memory.

## Days 36–40 — 2026-12-11

Built (hands-free voice mode):
- A full-screen voice mode: AURIX listens, sends your question, reads the answer aloud, then listens again, so you can talk without touching the phone.
- Tap the orb to finish speaking, to stop a slow answer, or to interrupt AURIX while it speaks.
- Say "stop" or "bas" to pause the hands-free loop; tap the orb to start again.
- It uses the same conversation as Chat, so everything said is saved in chat history.
- Opens from the new "Talk" quick action on Home (it replaces Design, which stays in More) and from the wave button in the Chat header.
- Chat does not read the same answer twice while voice mode is open.
- Tests: the full loop, "bas" pause, interrupting, a microphone problem and retry, Hindi, opening from Home and Chat.

Status: Built. CI build 18 published AURIX-0.1.18.apk (coverage 92.9%). Not yet verified on a phone.

Phone check: open Talk on Home, ask two questions one after the other without touching the screen, then say "bas".

## Days 31–35 — 2026-12-11 (Month 2 starts: voice)

Built:
- Mic button in Chat: a listening sheet shows the words live as you speak, with a moving orb. When you stop, the question is sent (or put in the message box, if you turn auto-send off).
- Voice language: Auto (follows the app language), English (India) or Hindi. Speech recognition is the phone's own free service, no key needed.
- Read aloud: a speaker button on every AURIX answer, and an option to read every answer aloud. Markdown, emojis and links are left out of the spoken text.
- Voice settings: language, auto-send, read aloud, speaking speed and pitch, and a "Hear a sample" button.
- Clear messages when the microphone is not allowed or speech is not available on the phone.
- Android: microphone permission and the speech and text-to-speech service queries Android 11+ needs. iPhone: microphone and speech recognition descriptions.
- Tests with a fake microphone and speaker: speaking sends, auto-send off fills the box, a microphone problem, read aloud by tap and automatically, settings saved.

Status: Built. CI build 17 published AURIX-0.1.17.apk (147 tests, coverage 92.7%). Not yet verified on a phone.

Phone check: tap the mic in Chat, allow the microphone, say "aaj ka plan batao", and check that the words appear and AURIX answers. Then tap the speaker on the answer. Hindi speech needs the phone's Google voice typing with Hindi downloaded.

## Days 29–30 — 2026-12-11 (Month 1 milestone)

Fixed:
- **Release APKs had no internet permission.** Flutter only adds it to debug builds, so on a phone Gemini and Groq would have failed with "No internet". It is now in the main Android manifest, with a test that guards it.
- Android cloud backup is off (allowBackup="false"): the chats and keys are encrypted with keys that never leave the phone, so a restored backup could not be read anyway.
- Waiting time for the first piece of an answer is now 60 seconds (newer Gemini models think before writing).
- Clearer message if the chat database cannot open on a phone (chat still works; chats are not saved).
- A timing-sensitive safety test made steady.

Month 1 summary (Days 1–30): project, CI and APK pipeline; design system; navigation; Home dashboard; Settings and welcome; chat screen; Gemini gateway; Groq backup and offline brain; encrypted chat history; personality and reply language; safety gate; polish; tests with coverage in the CI report. README now lists what works.

Known: Flutter 3.50 marks `package:flutter/material.dart` as deprecated in favour of the separate `material_ui` package. Moving now would mix two copies of Material widgets with go_router's, so it stays an analyzer note until the packages AURIX uses have moved.

Status: Built. CI build 16 published AURIX-0.1.16.apk (139 tests, coverage 94.8%). Not yet verified on a phone.

Phone check for Month 1 (most important):
1. Install the newest APK, add a free Gemini key, Test it, and ask one question. This is the first build that can reach the internet in release mode.

## Days 26–28 — 2026-12-11

Built (tests):
- A full "first day" journey test: welcome in Hinglish, add a Gemini key from the Home card, ask a question answered by (mocked) Gemini, find it in History, delete it through the safety question, and check the audit log.
- New tests for Markdown rendering and code copy, pinning and renaming chats, a blocked action during emergency stop, declining the safety question, error-message helpers, and Groq retiring a model.
- CI now measures test coverage (generated code left out) and writes it in the build report: 94.8% of 3,378 lines, 136 tests.

Status: Built. CI build 15 published AURIX-0.1.15.apk.

## Days 23–25 — 2026-12-11

Built (polish):
- Text size: AURIX follows the phone's text size up to 1.4x, so very large settings never break a screen. Home quick-action labels wrap to two lines instead of being cut.
- Home "Continue chat" card: the latest saved chat with its last line; one tap opens it in Chat.
- Chat day separators ("Today", "Yesterday", "Tuesday, 1 December") when a saved chat spans several days.
- Copy on an AURIX answer copies clean text (no **, #, ` signs).
- Typing dots stay still when the phone's "remove animations" setting is on.

Tests: plain-text copy, day labels, the Continue chat card, text-size cap; screenshots of Home at 1.4x text on all four sizes. 128 tests passed on CI.

Status: Built. CI build 14 published AURIX-0.1.14.apk. Not yet verified on a phone.

Phone check for Days 23–25:
1. Phone Settings → Display → Font size → largest. Open AURIX: nothing is cut off or overlapping.
2. After chatting, Home shows "Continue chat"; tap it.

## Days 21–22 — 2026-12-11

Built:
- Safety gate v1 (Settings → Safety, or More → Safety). Every kind of action has a level: Safe (does it), Ask first (asks every time) or Blocked (never). Twelve action kinds, from reading info and reminders (Safe) to sending messages, calls, deleting data and sharing (Ask first) and payments (Blocked, locked forever). Some actions can never be set to Safe; a saved level below the minimum is ignored.
- Emergency stop: one switch stops all AI answers and blocks every action. It stops an answer being written at once, survives a restart, and Home shows a red banner while it is on.
- Audit log (receipt icon on the Safety screen): every check, approval, refusal, setting change and emergency stop, stored in the encrypted database (schema version 2, with a migration). Clearing the log is itself logged.
- Existing risky steps now go through the gate: deleting all chats, deleting one chat, removing an AI key and resetting settings.
- More now lists Safety and Chat history.

Tests: levels and minimums, decisions for each level, emergency stop, audit log in the database and in memory, the safety screen, locked levels, the audit screen, emergency stop pausing the chat. Screenshot of the Safety screen. 124 tests passed on CI.

Status: Built. CI build 13 published AURIX-0.1.13.apk. Not yet verified on a phone.

Phone check for Days 21–22:
1. Settings → Safety → turn on Emergency stop. Home shows a red banner; Chat says AURIX is paused.
2. Turn it off; try "Pay or spend money" → Safe: it stays locked.
3. Delete a chat from History: the safety question appears. Then open the audit log: the entry is there.

## Days 19–20 — 2026-12-11

Built:
- AURIX personality (Settings → AURIX personality), five styles with a sample line: Dost (friendly buddy), Mentor (patient teacher, step by step), Coach (motivating and direct), Professional (formal, crisp), Funny (witty, still helpful).
- Reply length: Short, Balanced or Detailed.
- Reply language: Auto (same as your message, Hinglish included), English, हिन्दी (Devanagari) or Hinglish (Hindi in English letters, the way people text).
- Emojis on or off.
- "About you" notes (up to 600 characters), like "I study ICSE Class 10, explain maths step by step". AURIX uses them to personalise every answer, and they cannot override its safety rules.
- One prompt builder gives Gemini, Groq and any future brain the same instructions: your name, the date and time on your phone, the style, length and language, phone-friendly formatting, and honesty rules (say when unsure; never invent facts, numbers or links; for health, legal or money decisions suggest a qualified person).

Tests: prompt builder for every language, length, personality and notes; saving and loading choices; unknown saved values; a full flow from Settings to the instructions the AI receives. Screenshots of the personality settings. 116 tests and 48 screenshots in total, all passing on the first CI run.

Status: Built. CI build 12 published AURIX-0.1.12.apk. Not yet verified on a phone.

Phone check for Days 19–20:
1. Settings → AURIX personality → Coach, Short, Hinglish. Ask "Mujhe padhai mein focus kaise karna chahiye?": the reply is short, direct and in Hinglish.
2. Switch to Mentor + Detailed + English and ask the same: a longer, step-by-step English answer.
3. Write something in "About you", tap Save, and ask "What do you know about me?".

## Days 16–18 — 2026-12-11

Built:
- Encrypted chat history: every chat is saved on the phone in a Drift (SQLite) database encrypted with SQLite3 Multiple Ciphers (PRAGMA key). The 256-bit key is made once at random and kept in flutter_secure_storage (Android Keystore / iPhone Keychain). If the encryption library ever failed to load, AURIX refuses to open the file rather than saving chats in plain text.
- Chats get a title from the first question. Your questions save at once; AURIX's answers save when finished, stopped or failed (half-written answers are not saved).
- Chat history screen (clock icon in the chat header): newest first, pinned chats on top, preview of the last message and "9:05 AM / Yesterday / 2 Nov" times. Search across titles and message text. Long press: Pin, Rename, Delete.
- Tap a saved chat to continue it: its earlier messages go to the AI again, so AURIX remembers that conversation.
- New chat no longer deletes anything: the old chat stays in History.
- Settings → Chat history: number of saved chats and Delete all (asks first).
- Note: the plan said SQLCipher. The sqlcipher_flutter_libs package is now end-of-life, and package:sqlite3 3.x bundles SQLite3 Multiple Ciphers instead: same idea (whole-file AES/ChaCha20 encryption), no OpenSSL, smaller.

Tests: encryption (the raw file does not contain the text; a wrong key cannot open it; the right key can), save and read back, list order and pinning, search (with % as plain text), rename and delete, the chat saving to history, reopening, retry and stop, history screen, Settings delete all. 110 tests and 44 screenshots in total, all passing on the first CI run.

Status: Built. CI build 11 published AURIX-0.1.11.apk (64.4 MB; it now carries libsqlite3mc.so for arm64, armeabi-v7a and x86_64, about 2 MB each). Not yet verified on a phone.

Phone check for Days 16–18:
1. Ask two questions, tap New chat, ask another. Tap the clock icon: both chats are there.
2. Close AURIX fully (swipe it away) and reopen: History still has them. Tap one: the messages come back.
3. Long press a chat → Pin: it moves to the top. Search a word from an answer: the chat appears.
4. Settings → Chat history → Delete all: the list is empty.

## Days 14–15 — 2026-12-11

Built:
- Groq backup brain: Groq's OpenAI-style API, streamed, key sent as a Bearer header. Default model llama-3.3-70b-versatile; if Groq retires it, AURIX picks the best active model (gpt-oss-120b, gpt-oss-20b, llama-3.1-8b-instant…) and remembers it.
- Gateway fallback: Gemini first. If Gemini fails before writing anything (free limit used up, server trouble, no internet, key problem), Groq answers and a small line says "Gemini could not answer, so Groq did." A safety block is not sent to the backup.
- Offline brain (no internet, no key needed): time, date, sums (+ − × ÷ %, powers, brackets, "15% of 200", "25*4 kitna hai"), greetings, thanks and "who are you", in English, Hindi and Hinglish. A long or unknown question shows the real error instead of a wrong offline guess.
- Groq key Test button in Settings.
- Status everywhere: chat header and a new "AI brain" card on Home show Online · Gemini, Groq backup / Online · Groq / Offline · no AI key yet. With no key, the Home card opens Settings.

Tests: calculator, offline answers in three languages, Groq request format, errors and model list, gateway fallback (Gemini busy → Groq, Gemini fine → Groq unused, no internet → offline or error, no key, safety block), Home AI card. 94 in total, all passing on the first CI run.

Status: Built. CI build 10 published AURIX-0.1.10.apk (Days 11–15). Not yet verified on a phone (needs real Gemini and Groq keys).

Phone check for Days 14–15:
1. Without any key: Chat → type "12 x 12" → AURIX answers 144 with "Offline answer" under it.
2. Add a free Groq key (console.groq.com/keys) → Settings → Test → "Key works".
3. With both keys, turn on airplane mode and ask "what time is it": an offline answer comes. Ask "Explain GST": a red "No internet" message with Retry.

## Days 11–13 — 2026-12-11

Built:
- AURIX's own AI gateway talks to Google's Gemini API directly over HTTPS (no SDK), streaming the answer live into the chat. The key travels in a header, never in the web address.
- Model: gemini-flash-latest (always Google's newest Flash model). If Google switches a model off, AURIX lists the models the key can use, picks the best Flash model, remembers it and asks again.
- Clear errors: wrong key ("check it in Settings", with a Settings button), free limit reached, server trouble, no internet, too slow (30 s to start, 45 s between pieces), safety block, empty answer.
- Gemini's "thinking" text is never shown, only the answer.
- Settings → Gemini → Test: checks the key by listing models, which does not use up the free answer limit.
- The chat header shows "Online · Gemini" when a key is saved.

Tests: SSE parsing, request format, thinking parts skipped, model ranking, streaming with the key in a header, every error type, model switch, key check, a full app chat answered by (mocked) Gemini.

Status: Built, in AURIX-0.1.10.apk together with Days 14–15. Not yet verified on a phone.

Phone check for Days 11–13:
1. Make a free key at aistudio.google.com/apikey (no card, no billing). Paste it in Settings → Save key → Test: "Key works".
2. Chat → "Explain GST in simple words": the answer types itself out, with "Gemini" under it.
3. Change one letter of the key and ask again: a red "not valid" message with a Settings button.

## Days 8–10 — 2026-12-11

Built:
- Chat tab is now a real chat screen: AURIX header with a status dot, starter suggestions in your language, and a "How can I help, Baibhav?" welcome.
- Bubbles: yours on the right in the purple gradient, AURIX's on the left with a cyan edge and the AURIX logo. Time and which brain answered (Gemini, Groq, Offline, Demo) under each answer.
- Answers stream in word by word with a blinking cursor; three bouncing dots while AURIX thinks.
- Answers understand simple Markdown: headings, bullet and numbered lists, quotes, **bold**, *italic*, `code`, and code blocks with a copy button (JetBrains Mono font, SIL OFL).
- Send button turns into Stop while AURIX writes; a stopped answer keeps its text and offers "Answer again".
- Errors show in red under the answer with a Retry button.
- Long press a bubble: Copy, Answer again, Edit and send again (your messages), Delete.
- New chat button (asks first), "jump to latest" button when you scroll up, message limit of 4,000 characters, mic button (voice arrives in Month 2).
- AURIX's AI gateway design: the chat asks one gateway for an answer; Days 11–15 plug Gemini, Groq and offline replies into it. Until then a demo brain answers.

Tests: Markdown parsing, chat controller (send, stream, stop, retry, errors, history limit, clear), chat screen (suggestions, sending, stop, retry, copy, new chat). 62 in total, all passing on the first CI run. Screenshots: empty chat and a conversation.

Status: Built. CI build 9 published AURIX-0.1.9.apk. Not yet verified on a phone.

Phone check for Days 8–10:
1. Open the Chat tab: it greets you by name with four suggestions.
2. Tap a suggestion: your bubble appears, then the demo answer types itself out.
3. Send another message and tap Stop while it types: the text stays and "Answer again" appears.
4. Long press any bubble → Copy, then paste it somewhere.

## Days 6–7 — 2026-12-11

Built:
- Settings screen (gear on Home, or More → Settings): your name, language, AI keys, privacy notes, version and open-source licences, and Reset settings.
- First-run welcome after the splash: asks your name and language; can be skipped. Shown once.
- Home greets you by first name, in the chosen language: English ("Good evening, Baibhav"), Hindi ("शुभ संध्या, Baibhav", with a Hindi date) or Hinglish ("Shubh sandhya, Baibhav").
- Gemini and Groq API key boxes. Keys are saved with flutter_secure_storage (Android Keystore, iPhone Keychain), shown masked ("AIza••••••AB12"), and can be changed or removed. A gentle warning appears if a key has a space or the wrong start.
- Hindi font bundled (Noto Sans Devanagari, SIL OFL) as the fallback for Hindi letters, so Hindi looks the same on every phone and in screenshots.
- New packages: shared_preferences (settings), flutter_secure_storage (keys), http (for the AI on Days 11–15).
- Flutter is now also installed in Claude's workspace, so every test runs before each push.

Tests: settings, greeting, Hindi date, key masking and warnings, secret store, welcome flow, Settings → Home name and language, key save/remove (41 in total, all passing on the first CI run). Screenshots: welcome, settings, Home in Hindi.

Status: Built. CI build 8 published AURIX-0.1.8.apk. Not yet verified on a phone.

Phone check for Days 6–7:
1. Install the new APK over the old one. The welcome screen appears once: type your name, pick a language, tap "Let's go".
2. Home says "Good …, <your first name>". Pick हिन्दी in Settings: the greeting and date turn Hindi.
3. Settings → paste a Gemini key → Save key: it shows as AIza••••••last4. Close and reopen the app: still saved.

## Day 5 — 2026-12-11

Built:
- Home entrance animation: sections fade and rise one after another the first time Home opens (0.9 s). Skipped when the phone's "remove animations" setting is on.
- Pull to refresh on Home: re-reads the time and confirms with "Home updated". Later it will reload tasks, reminders and news.
- Big screens (tablets, landscape): Home content stays 640 wide in the centre.

Tests: pull-to-refresh and reduced-motion tests (24 in total, all passing on the first run).

Status: Built. CI build 7 published AURIX-0.1.7.apk. Not yet verified on a phone.

Phone check for Day 5:
1. Open the app: on Home, cards slide in one after another.
2. Pull Home down: a cyan spinner appears, then "Home updated".
3. Optional: turn on Settings → Accessibility → Remove animations; Home then appears without the slide-in.

## Day 4 — 2026-12-11

Built:
- Home dashboard: greeting by time of day (morning, afternoon, evening, night) with a matching icon, plus today's date and a live clock that updates each minute.
- Quick actions: Ask AURIX (Chat tab), Plan day (Planner tab), Study (Study tab), Design (design system).
- Today card: shows "0 tasks" until the Planner arrives in Month 3, with an Open Planner button.
- The old welcome card and the design system button are replaced by the greeting card and the quick actions.

Tests: greeting and date/time unit tests, quick action and Today card navigation tests; screenshots use a fixed time so they are repeatable. 22 tests in total, all passing on the first run.

Status: Built. CI build 6 published AURIX-0.1.6.apk. Not yet verified on a phone.

Phone check for Day 4:
1. The greeting matches the time of day, and the date and time are right.
2. Leave Home open for a minute: the clock changes by itself.
3. Each quick action opens the right tab; Open Planner opens Planner.

## Day 3 — 2026-12-11

Built:
- Navigation with go_router: splash, then five tabs (Home, Chat, Planner, Study, More). Each tab keeps its own history and scroll position.
- Neon bottom tab bar: the selected tab glows cyan with a pill behind it; light haptic tick on tap; tapping the current tab returns it to its first screen.
- Tabs fade and slide when switching; hidden tabs pause their animations to save battery.
- Android back: on another tab it goes to Home; on Home it asks "Press back again to close AURIX".
- Riverpod added (ProviderScope); the router and splash time are providers.
- Chat, Planner and Study tabs show what is coming and when; More lists Files, Research, Goals, Settings and the Design system (which opens full screen).

Tests: 6 new navigation tests (18 in total, all passing on the first run); screenshots of Home with the tab bar and the More tab at four sizes.

Status: Built. CI build 5 published AURIX-0.1.5.apk (go_router 18.2.0, flutter_riverpod 3.5.0). Not yet verified on a phone.

Phone check for Day 3:
1. Tap each tab: the screen changes smoothly and the tab glows.
2. Scroll Home down, switch to Chat, come back: Home is where you left it.
3. On Chat, press back: you go to Home. On Home, press back once: a message appears; press again quickly: the app closes.
4. More → Design system opens full screen; back returns to More.

## Day 2 — 2026-12-11

Built:
- Design system: spacing, radius, timing and glow tokens (`lib/core/design/aurix_tokens.dart`) and a full type scale (Orbitron display, Inter text).
- Shared parts in `lib/core/widgets/`: AurixButton (primary, secondary, ghost, danger; loading and disabled states, press animation, haptic tick), AurixCard, AurixBadge, AurixIconBadge, AurixTextField, AurixSectionHeader, plus the existing GlowCard.
- Design system preview screen, opened from Home.
- Home now uses the shared parts.
- Releases page shows only Android APKs; iPhone builds become run artifacts.

Tests: 5 new component and navigation tests (12 in total, all passing); screenshot tests now include the preview screen.

Status: Built. CI build 4 published AURIX-0.1.4.apk. Build 3 failed the Home → preview navigation test; the test now taps the button's text and waits a few more frames. Not yet verified on a phone.

Note: Hindi letters show as boxes only in the CI screenshots (the test machine has no Devanagari font); phones use their own font. A Hindi font gets bundled with the language setting (Days 6–7).

Phone check for Day 2:
1. Install the newest APK from Releases (marked Latest).
2. On Home, tap "View the design system"; buttons shrink slightly when pressed, and the text box turns cyan when you type.
3. Back arrow returns to Home.

## Day 1 — 2026-12-11

Built:
- Flutter project with feature folders; Android and iOS project files are generated by the first CI run (package `com.baibhav.aurix`, app name AURIX).
- AURIX app icon (neon "A" in a purple-to-cyan ring) for Android (adaptive) and iPhone; native start screen on black.
- Animated splash: ring spins up, wordmark glows in, then Home fades in.
- Day 1 Home: welcome card, development progress (Day 1 of 210), and a grid of upcoming features that says when each arrives.
- Theme basics: colours, Orbitron and Inter fonts (OFL licences included).
- CI pipeline: analyze, unit and widget tests, screenshots at 360×800, 393×852, 402×874 (iPhone 16 Pro) and 412×915, APK build with a fixed development key, GitHub release, report branch. iPhone build check on `[ios]` commits.

Tests: 7 unit and widget tests, 8 screenshot tests.

Status: Built. CI build 2 passed (analyze, 7 tests, 8 screenshots) and published AURIX-0.1.2.apk (46.7 MB) on Releases. Build 1 failed one test (it tapped a tile that wasn't drawn yet); the test was fixed. Not yet verified on a phone.

Note: Flutter 3.50 marks `package:flutter/material.dart` as deprecated in favour of `package:material_ui`. Analyzer shows it as info only; the move happens on Day 2.

Phone check for Day 1:
1. Install the APK from Releases on each Android phone.
2. The black start screen shows the AURIX ring, then the animated splash, then Home.
3. Home fits the screen with no cut-off text; tapping a tile shows when it arrives.
4. Tell me the Android version of each phone (Settings → About phone).

## Fix — Gemini with new "AQ." keys (11 Dec 2026)
- Google AI Studio now gives "AQ." auth keys. If one is refused when sent in the `x-goog-api-key` header (400/401/403), AURIX tries once more with the key in the link (`?key=`) and remembers the way that works, for chat and for the key test.
- The "did not accept the API key" message now shows Google's own reason, so a wrong or blocked key is easier to fix.
- Status: Built (tests). Not yet verified on a phone.

## Fix 2 — back button closed the app on real phones (12 Dec 2026)
- Cause: the app runs in a FlutterFragmentActivity (for the fingerprint lock). When a tab's own navigator said "nothing to go back to", Flutter told Android the app does not handle back, so Android closed the app on the next press and AURIX's back code never ran. Tests didn't catch it because they send back straight to Flutter.
- Fix: `KeepBackInApp` (lib/app/back_button.dart) keeps telling Android that AURIX handles back. AURIX's own rules then apply: a screen on top closes, another tab goes Home, Home asks "press back again to close".
- New test: Android is never told "false" while moving between tabs and pressing back.
- Status: Built (tests). Needs checking on a phone.

## Fix 3 — tab bar changed but the page stayed (12 Dec 2026)
- Seen in the user's phone video: after visiting Study or More, tapping Home/Chat/Planner moved the highlight, but the old page stayed on screen.
- Cause: `AnimatedBranchContainer` put the fade-out inside `TickerMode(enabled: active)`. A tab being left had its clock stopped at the same moment, so its fade never ran and it stayed painted above the tab underneath it.
- Fix: the fade and slide now run outside TickerMode; only the tab's own content is paused when hidden.
- New test replays the video (Home → Study → More → Home → Study) and checks the old tabs end fully faded out.

## Fix 4 — Gemini key test passes but chat falls back to Groq (12 Dec 2026)
- Seen on the phone: the AQ key "Test" works (gemini-flash-latest, 20 models), yet every chat says "Gemini could not answer, so Groq did."
- Changes:
  - If a Gemini model fails before writing anything (limit used up, empty answer, server trouble, model gone), AURIX tries up to two other Gemini models the key can use and remembers the one that answers. Groq only steps in after that.
  - Gemini gets at least 8192 output tokens: newer Flash models think first, and thinking counts against this limit, which can leave no words for the answer.
  - The yellow notice now says why Gemini failed, and an empty answer names Google's finish reason.
- Status: Built (tests). Needs checking on a phone.
