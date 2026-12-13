import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ai/ai_gateway.dart';
import '../../core/ai/ai_types.dart';
import '../../core/ai/persona.dart';
import '../../core/ai/prompt_builder.dart';
import '../../core/memory/memory.dart';
import '../../core/memory/memory_commands.dart';
import '../../core/planner/planner.dart';
import '../../core/planner/when_parser.dart';
import '../../core/research/research.dart';
import '../../core/routines/routines.dart';
import '../../core/money/money.dart';
import '../../core/study/exams.dart';
import '../../core/study/homework.dart';
import '../../core/study/marks.dart';
import '../../core/study/subject_time.dart';
import '../../core/study/study_streak.dart';
import '../../core/study/syllabus.dart';
import '../../core/study/today_plan.dart';
import '../../core/study/timetable.dart';
import '../../core/review/weekly_review.dart';
import '../../core/phone/contacts.dart';
import '../../core/planner/phone_calendar.dart';
import '../../core/phone/phone_actions.dart';
import '../../core/docs/doc_ai.dart';
import '../../core/docs/documents.dart';
import '../../core/study/ai_study.dart';
import '../planner/plan_format.dart';
import '../whats_new/whats_new_screen.dart';
import '../../core/safety/safety.dart';
import '../../core/settings/app_language.dart';
import '../../core/settings/settings_controller.dart';
import 'chat_message.dart';
import 'chat_repository.dart';

/// Current time; tests replace it with a fixed clock.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

@immutable
class ChatState {
  const ChatState({this.conversationId, this.messages = const []});

  /// The saved conversation shown; null for a new chat not yet saved.
  final String? conversationId;

  /// Oldest first.
  final List<ChatMessage> messages;

  bool get isReplying => messages.isNotEmpty && messages.last.isStreaming;
  bool get isEmpty => messages.isEmpty;
}

/// Longest message the user can send, in characters.
const int maxMessageLength = 4000;

/// How many earlier messages go to the AI with each question.
const int historyLimit = 20;

final chatProvider =
    NotifierProvider<ChatController, ChatState>(ChatController.new);

class ChatController extends Notifier<ChatState> {
  StreamSubscription<AiEvent>? _reply;
  int _counter = 0;

  /// Saves run one after another, in order.
  Future<void> _saving = Future.value();

  ChatRepository get _repo => ref.read(chatRepositoryProvider);

  void _queue(Future<void> Function() save) {
    _saving = _saving.then((_) => save()).catchError((Object e) {
      debugPrint('Chat save failed: $e');
    });
  }

  /// Waits for pending saves (tests, and before opening another chat).
  Future<void> flush() => _saving;

  ChatState _with(List<ChatMessage> messages) =>
      ChatState(conversationId: state.conversationId, messages: messages);

  @override
  ChatState build() {
    ref.onDispose(() => _reply?.cancel());
    ref.listen(safetyProvider, (previous, next) {
      if (next.emergencyStop) stop();
    });
    // Load saved memories now, so the first question already uses them.
    ref.listen(memoriesProvider, (_, __) {});
    ref.listen(plannerProvider, (_, __) {});
    ref.listen(documentsProvider, (_, __) {});
    ref.listen(phoneEventsProvider, (_, __) {});
    ref.listen(moneyProvider, (_, __) {});
    return const ChatState();
  }

  DateTime _now() => ref.read(clockProvider)();

  String _newId() {
    _counter++;
    return '${_now().microsecondsSinceEpoch}-$_counter';
  }

  /// The instructions sent with every question: personality, reply
  /// language and length, the user's name and notes, and the date.
  String systemPrompt() => buildSystemPrompt(
        settings: ref.read(settingsProvider),
        persona: ref.read(personaProvider),
        now: _now(),
        memories: ref.read(memoryEnabledProvider)
            ? [
                for (final m in ref.read(memoriesProvider).take(promptMemories))
                  m.text,
              ]
            : const [],
      );

  /// Sends the user's message and starts AURIX's answer.
  void send(String text) {
    final clean = text.trim();
    if (clean.isEmpty || state.isReplying) return;
    final limited = clean.length > maxMessageLength
        ? clean.substring(0, maxMessageLength)
        : clean;
    final user = ChatMessage(
      id: _newId(),
      author: ChatAuthor.user,
      text: limited,
      createdAt: _now(),
    );
    var id = state.conversationId;
    if (id == null) {
      id = 'c-${_newId()}';
      final newId = id;
      final title = titleFrom(limited);
      final at = user.createdAt;
      _queue(() => _repo.createConversation(newId, title, at));
    }
    final conversation = id;
    state = ChatState(conversationId: id, messages: [...state.messages, user]);
    _queue(() => _repo.saveMessage(conversation, user));
    if (ref.read(safetyProvider).emergencyStop) {
      final blocked = ChatMessage(
        id: _newId(),
        author: ChatAuthor.aurix,
        text: '',
        createdAt: _now(),
        state: MessageState.failed,
        error: 'Emergency stop is on, so AURIX is not answering. Turn it off '
            'in Settings → Safety.',
        errorKind: AiErrorKind.blocked,
      );
      state = _with([...state.messages, blocked]);
      return;
    }
    final routine = parseRoutineCommand(limited, ref.read(routinesProvider));
    if (routine != null) {
      _runRoutine(routine);
      return;
    }
    final mark = parseMarks(
      limited,
      studySubjects(
          ref.read(examsProvider), ref.read(timetableProvider), _now()),
    );
    if (mark != null) {
      _answerMarkAdded(mark);
      return;
    }
    final examAdd = parseExamAdd(
      limited,
      studySubjects(
          ref.read(examsProvider), ref.read(timetableProvider), _now()),
      _now(),
    );
    if (examAdd != null) {
      _answerExamAdded(examAdd);
      return;
    }
    if (asksMarks(limited) && ref.read(marksProvider).isNotEmpty) {
      _answerMarks();
      return;
    }
    if (RegExp(r'\b(study status|padhai ka status|study summary|mera status)\b',
            caseSensitive: false)
        .hasMatch(limited)) {
      final now = _now();
      final prefs = ref.read(sharedPreferencesProvider);
      final plan =
          todayPlan(ref.read(examsProvider), ref.read(syllabusProvider), now);
      final hw = openHomework(ref.read(plannerProvider));
      final exam = upcomingExams(ref.read(examsProvider), now).firstOrNull;
      final streak = studyStreak(prefs, now);
      final goal = ref.read(dailyStudyGoalProvider);
      final today = focusMinutesOn(prefs, now);
      _localAnswer([
        '- ${_say('Today', 'Aaj', 'आज')}: $today/$goal min${streak > 0 ? ' · 🔥 $streak' : ''}',
        '- ${_say('To study', 'Padhna hai', 'पढ़ना है')}: ${plan.isEmpty ? '–' : plan.map((p) => p.chapter.name).take(3).join(', ')}',
        '- ${_say('Homework', 'Homework', 'होमवर्क')}: ${hw.length}',
        '- ${_say('Next exam', 'Agla exam', 'अगली परीक्षा')}: ${exam == null ? '–' : '${exam.subject} ${whenExam(exam, now)}'}',
      ].join('\n'));
      return;
    }
    if (RegExp(r"\b(what'?s new|kya naya|naya kya|new features?)\b",
            caseSensitive: false)
        .hasMatch(limited)) {
      final lines = whatsNewV2
          .take(6)
          .map((i) => '- **${i.title}**: ${i.text} (${i.where})')
          .join('\n');
      _localAnswer(
          '${_say('New in AURIX V2:', 'AURIX V2 mein naya:', 'AURIX V2 में नया:')}\n$lines\n${_say('The full list is in More → What\'s new.', 'Poori list More → What\'s new mein hai.', 'पूरी सूची More → What\'s new में है।')}');
      return;
    }
    if (asksTodayPlan(limited)) {
      _answerTodayPlan();
      return;
    }
    if (asksSyllabus(limited) && ref.read(syllabusProvider).isNotEmpty) {
      _answerSyllabus(limited);
      return;
    }
    final chapterState = chapterUpdateWanted(limited);
    if (chapterState != null && ref.read(syllabusProvider).isNotEmpty) {
      final found = ref.read(syllabusProvider.notifier).findByName(limited);
      if (found != null) {
        final c = found.copyWith(state: chapterState);
        ref.read(syllabusProvider.notifier).setState(c.id, chapterState);
        final p = progressOf(ref.read(syllabusProvider), c.subject);
        _localAnswer(_say(
            'Marked **${c.name}** (${c.subject}) as ${c.state.label.toLowerCase()}. ${c.subject}: ${p.studied} of ${p.total} chapters studied, ${p.revised} revised.',
            '**${c.name}** (${c.subject}) ${c.state == ChapterState.revised ? 'revised' : 'studied'} mark kiya. ${c.subject}: ${p.total} mein se ${p.studied} chapter padhe, ${p.revised} revise.',
            '**${c.name}** (${c.subject}) ${c.state == ChapterState.revised ? 'दोहराया' : 'पढ़ा'} मार्क किया। ${c.subject}: ${p.total} में से ${p.studied} अध्याय पढ़े, ${p.revised} दोहराए।'));
        return;
      }
    }
    if (isHomeworkQuestion(limited)) {
      _answerHomeworkList();
      return;
    }
    final homework = parseHomework(
      limited,
      studySubjects(
          ref.read(examsProvider), ref.read(timetableProvider), _now()),
      ref.read(timetableProvider),
      _now(),
    );
    if (homework != null) {
      _answerHomework(homework);
      return;
    }
    final plan = parsePlanRequest(limited, _now());
    if (plan != null) {
      _answerPlan(plan);
      return;
    }
    final scope = parsePlanList(limited);
    if (scope != null && _answerPlanList(scope)) return;
    final phone = parsePhoneAction(limited);
    if (phone != null) {
      ref.read(phoneOfferProvider.notifier).offer(phone);
      _localAnswer(
        '${phone.label}${phone.text.isEmpty ? '' : ': "${phone.text}"'}\n'
        '${_say('Tap **Open** below. AURIX fills it in; you press Call or Send yourself.', 'Neeche **Open** dabao. AURIX sab bhar dega; Call ya Send aap khud dabana.', 'नीचे **Open** दबाइए। AURIX सब भर देगा; Call या Send आप खुद दबाइए।')}',
      );
      return;
    }
    if (RegExp(r'weekly review|week (?:kaisa|kaisi)|how was my week|is hafte ka (?:review|hisab)|hafte ka review|meri week',
            caseSensitive: false)
        .hasMatch(limited)) {
      final lines = weekHighlights(ref.read(weekStatsProvider));
      _localAnswer(
        '${_say('Your last 7 days:', 'Pichhle 7 din:', 'पिछले 7 दिन:')}\n'
        '${lines.map((l) => '- $l').join('\n')}\n'
        '${_say('More → Weekly review has a chart and tips for next week.', 'More → Weekly review mein chart aur agle hafte ke tips hain.', 'More → Weekly review में चार्ट और अगले हफ़्ते के सुझाव हैं।')}',
      );
      return;
    }
    if (isExamQuestion(limited) && ref.read(examsProvider).isNotEmpty) {
      _answerExams();
      return;
    }
    if (asksStreak(limited)) {
      final prefs = ref.read(sharedPreferencesProvider);
      final n = studyStreak(prefs, _now());
      final best = bestStreak(prefs, _now());
      final goal = ref.read(dailyStudyGoalProvider);
      final today = focusMinutesOn(prefs, _now());
      _localAnswer(n == 0
          ? _say('No study streak yet. One focus session today starts it.',
              'Abhi koi streak nahi. Aaj ek focus session se shuru hogi.',
              'अभी कोई स्ट्रीक नहीं। आज एक फ़ोकस सेशन से शुरू होगी।')
          : _say(
              '🔥 **$n-day** study streak (best $best). Today: $today of $goal minutes.',
              '🔥 **$n din** ki study streak (best $best). Aaj: $goal mein se $today minute.',
              '🔥 **$n दिन** की पढ़ाई स्ट्रीक (सबसे अच्छी $best)। आज: $goal में से $today मिनट।'));
      return;
    }
    if (asksStudyTime(limited)) {
      _answerStudyTime();
      return;
    }
    final classDay = timetableQuestionDay(limited, _now());
    if (classDay != null && ref.read(timetableProvider).isNotEmpty) {
      _answerTimetable(classDay, next: asksNextClass(limited));
      return;
    }
    final money = parseMoneyCommand(limited);
    if (money != null) {
      _answerMoney(money);
      return;
    }
    final person = parseContactRequest(limited);
    if (person != null) {
      _answerContact(person);
      return;
    }
    final doc = _docMentioned(limited);
    if (doc != null) {
      _answerDoc(doc, limited);
      return;
    }
    final research = parseResearch(limited);
    if (research != null) {
      _answerResearch(research);
      return;
    }
    final command = parseMemoryCommand(limited);
    if (command != null) {
      _answerMemory(command);
      return;
    }
    _offerToRemember(limited);
    _startReply();
  }

  /// Picks the line for the app language: English, Hinglish or Hindi.
  String _say(String english, String hinglish, String hindi) =>
      switch (ref.read(settingsProvider).language) {
        AppLanguage.english => english,
        AppLanguage.hinglish => hinglish,
        AppLanguage.hindi => hindi,
      };

  /// Adds a finished AURIX message written on the phone (no AI needed).
  void _localAnswer(String text) {
    final answer = ChatMessage(
      id: _newId(),
      author: ChatAuthor.aurix,
      text: text,
      createdAt: _now(),
      engine: AiEngine.offline,
    );
    state = _with([...state.messages, answer]);
    _saveAnswer(answer.id);
  }

  void _answerMemory(MemoryCommand command) {
    final memories = ref.read(memoriesProvider.notifier);
    final offers = ref.read(memoryOfferProvider.notifier);
    if (!ref.read(memoryEnabledProvider)) {
      _localAnswer(_say(
        'Memory is off, so I am not keeping anything. You can turn it on in '
            'Settings → Memory.',
        'Memory abhi off hai, isliye main kuch yaad nahi rakh raha. '
            'Settings → Memory mein on kar sakte ho.',
        'मेमोरी अभी बंद है, इसलिए मैं कुछ याद नहीं रख रहा। '
            'Settings → Memory में चालू कर सकते हैं।',
      ));
      return;
    }
    switch (command) {
      case RememberCommand(:final fact):
        final clean = cleanMemory(fact);
        if (memories.contains(clean)) {
          _localAnswer(_say(
            'I already remember that: **$clean**',
            'Ye mujhe pehle se yaad hai: **$clean**',
            'यह मुझे पहले से याद है: **$clean**',
          ));
          return;
        }
        final level =
            ref.read(safetyProvider).levelOf(ActionKind.rememberFacts);
        if (level == SafetyLevel.blocked) {
          _localAnswer(_say(
            'Remembering facts is blocked in Settings → Safety, so I did not '
                'save it.',
            'Settings → Safety mein yaad rakhna blocked hai, isliye save nahi '
                'kiya.',
            'Settings → Safety में याद रखना बंद है, इसलिए सेव नहीं किया।',
          ));
        } else if (level == SafetyLevel.askFirst) {
          offers.offer(MemoryOffer.save(clean));
          _localAnswer(_say(
            'Should I remember this? **$clean**\nTap **Remember** below to '
                'save it.',
            'Kya main ye yaad rakhun? **$clean**\nSave karne ke liye neeche '
                '**Remember** dabao.',
            'क्या मैं यह याद रखूँ? **$clean**\nसेव करने के लिए नीचे '
                '**Remember** दबाएँ।',
          ));
        } else {
          memories.add(clean);
          ref
              .read(safetyProvider.notifier)
              .check(ActionKind.rememberFacts, detail: clean);
          _localAnswer(_say(
            'Got it, I will remember: **$clean**',
            'Theek hai, yaad rakh liya: **$clean**',
            'ठीक है, याद रख लिया: **$clean**',
          ));
        }
      case ForgetCommand(:final what):
        final found = memories.find(what);
        if (found.isEmpty) {
          _localAnswer(_say(
            'I could not find a memory about "$what". Open Settings → Memory '
                'to see everything I remember.',
            '"$what" ke baare mein koi memory nahi mili. Sab dekhne ke liye '
                'Settings → Memory kholo.',
            '"$what" के बारे में कोई मेमोरी नहीं मिली। सब देखने के लिए '
                'Settings → Memory खोलें।',
          ));
          return;
        }
        offers.offer(MemoryOffer.forget(found));
        final list = found.map((m) => '- ${m.text}').join('\n');
        _localAnswer(_say(
          'I found this:\n$list\nTap **Forget** below to delete it.',
          'Ye mila:\n$list\nDelete karne ke liye neeche **Forget** dabao.',
          'यह मिला:\n$list\nमिटाने के लिए नीचे **Forget** दबाएँ।',
        ));
      case ListMemoriesCommand():
        final all = ref.read(memoriesProvider);
        if (all.isEmpty) {
          _localAnswer(_say(
            'I do not remember anything about you yet. Say "remember that …" '
                'and I will keep it.',
            'Abhi mujhe tumhare baare mein kuch yaad nahi hai. "yaad rakho '
                'ki …" bolo, main yaad rakh lunga.',
            'अभी मुझे आपके बारे में कुछ याद नहीं है। "याद रखो कि …" '
                'बोलिए, मैं याद रख लूँगा।',
          ));
          return;
        }
        final shown = all.take(20).map((m) => '- ${m.text}').join('\n');
        final more = all.length > 20 ? '\n…and ${all.length - 20} more.' : '';
        _localAnswer(_say(
          'Here is what I remember:\n$shown$more\n\nYou can edit these in '
              'Settings → Memory.',
          'Mujhe ye yaad hai:\n$shown$more\n\nSettings → Memory mein '
              'badal sakte ho.',
          'मुझे यह याद है:\n$shown$more\n\nSettings → Memory में '
              'बदल सकते हैं।',
        ));
    }
  }

  Future<void> _answerPlan(PlanRequest plan) async {
    final planner = ref.read(plannerProvider.notifier);
    final item = planner.draft(
      plan.title,
      kind: plan.kind,
      due: plan.due,
      hasTime: plan.hasTime,
      repeat: plan.repeat,
    );
    final result = await planner.add(item);
    if (!ref.mounted) return;
    _localAnswer(
      '${plannedLine(item, _now(), result)}\n'
      '${_say('You can change it in Planner.', 'Planner mein badal sakte ho.', 'प्लानर में बदल सकते हैं।')}',
    );
  }

  static final _docWords = RegExp(
    r'\b(?:file|pdf|doc|docx|document|notes|sheet|slides?|ppt|summar\w*|'
    r'explain|key points|according to|in my|mein|se)\b',
    caseSensitive: false,
  );

  /// A saved file the message asks about, by its name ("summarise my
  /// Biology notes", "Soils.pdf mein alluvial kya hai").
  DocItem? _docMentioned(String text) {
    final lower = text.toLowerCase();
    if (!_docWords.hasMatch(lower)) return null;
    for (final d in ref.read(documentsProvider)) {
      final name = d.name.toLowerCase();
      final dot = name.lastIndexOf('.');
      final base = dot > 0 ? name.substring(0, dot) : name;
      if (base.length >= 3 &&
          (lower.contains(name) ||
              RegExp('(^|[^a-z0-9])${RegExp.escape(base)}(\$|[^a-z0-9])')
                  .hasMatch(lower))) {
        return d;
      }
    }
    return null;
  }

  Future<void> _answerDoc(DocItem doc, String question) async {
    final answer = ChatMessage(
      id: _newId(),
      author: ChatAuthor.aurix,
      text: '',
      createdAt: _now(),
      state: MessageState.streaming,
    );
    state = _with([...state.messages, answer]);
    try {
      final text = await askDoc(ref.read(aiGatewayProvider), doc, question);
      if (!ref.mounted) return;
      _update(
        answer.id,
        (m) => m.copyWith(
          text: '${_say('From', 'From', 'फ़ाइल')} **${doc.name}**:\n\n$text',
          state: MessageState.done,
        ),
      );
    } on StudyAiException catch (e) {
      if (!ref.mounted) return;
      _update(
        answer.id,
        (m) => m.copyWith(
          state: MessageState.failed,
          error: e.message,
          errorKind: AiErrorKind.noKey,
        ),
      );
    } catch (_) {
      if (!ref.mounted) return;
      _update(
        answer.id,
        (m) => m.copyWith(
          state: MessageState.failed,
          error: 'Could not read "${doc.name}". Please try again.',
          errorKind: AiErrorKind.unknown,
        ),
      );
    }
    _saveAnswer(answer.id);
  }

  /// Answers from today's web (Gemini with Google Search) and lists the
  /// sites it used.
  Future<void> _answerResearch(String question) async {
    final answer = ChatMessage(
      id: _newId(),
      author: ChatAuthor.aurix,
      text: '',
      createdAt: _now(),
      state: MessageState.streaming,
      engine: AiEngine.gemini,
    );
    state = _with([...state.messages, answer]);
    try {
      final language = switch (ref.read(settingsProvider).language) {
        AppLanguage.hindi => 'Reply in Hindi (Devanagari).',
        AppLanguage.hinglish => 'Reply in Hinglish (Roman letters).',
        AppLanguage.english => 'Reply in simple English.',
      };
      final result = await ref
          .read(webResearcherProvider)
          .ask(question, language: language);
      if (!ref.mounted) return;
      final sites = {for (final s in result.sources) s.site}.take(5).toList();
      final text = sites.isEmpty
          ? result.text
          : '${result.text}\n\n${_say('Sources', 'Sources', 'स्रोत')}: '
              '${sites.join(', ')}';
      _update(
        answer.id,
        (m) => m.copyWith(text: text, state: MessageState.done),
      );
    } on AiException catch (e) {
      if (!ref.mounted) return;
      _update(
        answer.id,
        (m) => m.copyWith(
          state: MessageState.failed,
          error: e.message,
          errorKind: e.kind,
        ),
      );
    } catch (_) {
      if (!ref.mounted) return;
      _update(
        answer.id,
        (m) => m.copyWith(
          state: MessageState.failed,
          error: 'Web search failed. Please try again.',
          errorKind: AiErrorKind.unknown,
        ),
      );
    }
    _saveAnswer(answer.id);
  }

  /// "next exam kab hai?": the exam dates saved in Study.
  void _answerExams() {
    final now = _now();
    final coming = upcomingExams(ref.read(examsProvider), now);
    if (coming.isEmpty) {
      _localAnswer(_say('No exams coming up in Study.', 'Study mein koi aane wala exam nahi hai.', 'स्टडी में कोई आने वाला एग्ज़ाम नहीं है।'));
      return;
    }
    final next = coming.first;
    final lines = coming
        .take(8)
        .map((e) => '- ${e.subject}: ${e.day.day}/${e.day.month} (${whenExam(e, now)})')
        .join('\n');
    _localAnswer(
      '${_say('Next exam: **${next.subject}** ${whenExam(next, now)}.', 'Agla exam: **${next.subject}**, ${whenExam(next, now)}.', 'अगला एग्ज़ाम: **${next.subject}**, ${whenExam(next, now)}।')}\n$lines',
    );
  }

  /// "aaj kya padhu?": today's chapters from the exams and syllabus.
  void _answerTodayPlan() {
    final now = _now();
    final steps =
        todayPlan(ref.read(examsProvider), ref.read(syllabusProvider), now);
    if (steps.isEmpty) {
      final hw = openHomework(ref.read(plannerProvider));
      _localAnswer([
        _say(
            'I have no chapters to plan for today. Add exam dates and each subject\'s chapters in Study, and I will plan each day.',
            'Aaj ke liye koi chapter plan nahi hai. Study mein exam dates aur chapters add karo, main roz plan bana dunga.',
            'आज के लिए कोई अध्याय योजना नहीं है। Study में परीक्षा की तारीखें और अध्याय जोड़ें, मैं रोज़ योजना बना दूँगा।'),
        if (hw.isNotEmpty)
          _say('You do have ${hw.length} homework pending.',
              'Waise ${hw.length} homework baaki hai.',
              'वैसे ${hw.length} होमवर्क बाकी है।'),
      ].join(' '));
      return;
    }
    final lines = [
      for (final s in steps)
        '- ${s.revise ? 'Revise' : 'Study'} **${s.chapter.name}** (${s.exam.subject} exam ${whenExam(s.exam, now)})',
    ].join('\n');
    _localAnswer(
        '${_say('Today\'s plan:', 'Aaj ka plan:', 'आज की योजना:')}\n$lines\n${_say('Tell me "<chapter> ho gaya" when you finish one.', 'Ek khatam ho to "<chapter> ho gaya" bolo.', 'एक पूरा होने पर "<chapter> ho gaya" कहें।')}');
  }

  /// "syllabus kitna hua?": chapters studied and revised per subject, or
  /// for the one subject named.
  void _answerSyllabus(String message) {
    final all = ref.read(syllabusProvider);
    final lower = message.toLowerCase();
    final subjects = syllabusSubjects(all);
    final named = subjects
        .where((s) => lower.contains(s.toLowerCase()))
        .toList();
    final pick = named.isEmpty ? subjects : named;
    final lines = [
      for (final s in pick)
        () {
          final p = progressOf(all, s);
          return '- $s: ${p.studied}/${p.total} studied (${percentOf(p)}%), ${p.revised} revised';
        }(),
    ];
    if (named.length == 1) {
      final left = [
        for (final c in all)
          if (c.subject.toLowerCase() == named.first.toLowerCase() &&
              c.state == ChapterState.todo)
            c.name,
      ];
      if (left.isNotEmpty) {
        lines.add(_say('Not started: ${left.take(8).join(', ')}.',
            'Abhi baaki: ${left.take(8).join(', ')}.',
            'अभी बाकी: ${left.take(8).join(', ')}।'));
      }
    }
    _localAnswer(
        '${_say('Syllabus so far:', 'Syllabus ab tak:', 'अब तक का सिलेबस:')}\n${lines.join('\n')}');
  }

  /// "English exam on 4 January": saves it in Study → Exams with the two
  /// reminders, unless that exam is already there.
  Future<void> _answerExamAdded((String, DateTime) add) async {
    final (subject, date) = add;
    final now = _now();
    final control = ref.read(examsProvider.notifier);
    final existing = ref.read(examsProvider).where((e) =>
        e.subject.toLowerCase() == subject.toLowerCase() && e.day == date);
    if (existing.isNotEmpty) {
      _localAnswer(_say(
          '$subject exam on ${date.day}/${date.month} is already in Study.',
          '$subject exam ${date.day}/${date.month} pehle se Study mein hai.',
          '$subject परीक्षा ${date.day}/${date.month} पहले से Study में है।'));
      return;
    }
    final exam = await control.add(subject, date);
    final n = await control.addReminders(exam);
    if (!ref.mounted) return;
    _localAnswer([
      _say('Exam added: **$subject** on ${date.day}/${date.month}/${date.year} (${whenExam(exam, now)}).',
          'Exam add kiya: **$subject**, ${date.day}/${date.month}/${date.year} (${whenExam(exam, now)}).',
          'परीक्षा जोड़ी: **$subject**, ${date.day}/${date.month}/${date.year} (${whenExam(exam, now)})।'),
      if (n > 0)
        _say('I will remind you ${n == 2 ? 'a week before and ' : ''}the evening before at 8 PM.',
            '${n == 2 ? 'Ek hafte pehle aur ' : ''}ek din pehle raat 8 baje yaad dilaunga.',
            '${n == 2 ? 'एक हफ़्ते पहले और ' : ''}एक दिन पहले रात 8 बजे याद दिलाऊँगा।'),
    ].join(' '));
  }

  /// "maths mein 42/50 aaye": saves the result in Study → Marks.
  Future<void> _answerMarkAdded((String, double, double) mark) async {
    final (subject, got, outOf) = mark;
    final saved =
        await ref.read(marksProvider.notifier).add(subject, got, outOf);
    if (!ref.mounted || saved == null) return;
    final all = ref.read(marksProvider);
    final avg = subjectAverages(all)
        .firstWhere((s) => s.$1.toLowerCase() == subject.toLowerCase());
    _localAnswer([
      _say(
          'Saved: **$subject ${marksNumber(got)}/${marksNumber(outOf)}** (${percentText(saved.percent)}).',
          'Save kiya: **$subject ${marksNumber(got)}/${marksNumber(outOf)}** (${percentText(saved.percent)}).',
          'सेव किया: **$subject ${marksNumber(got)}/${marksNumber(outOf)}** (${percentText(saved.percent)})।'),
      if (avg.$3 > 1)
        _say('$subject average is now ${percentText(avg.$2)} over ${avg.$3} tests.',
            '$subject ka average ab ${percentText(avg.$2)} hai (${avg.$3} tests).',
            '$subject का औसत अब ${percentText(avg.$2)} है (${avg.$3} टेस्ट)।'),
    ].join(' '));
  }

  /// "mera average kya hai": averages per subject and overall vs target.
  void _answerMarks() {
    final all = ref.read(marksProvider);
    final target = ref.read(marksTargetProvider);
    final overall = overallPercent(all)!;
    final lines = [
      for (final (name, avg, n) in subjectAverages(all))
        '- $name: ${percentText(avg)} ($n test${n == 1 ? '' : 's'})',
    ].join('\n');
    final gap = overall >= target
        ? _say('You are at or above your $target% target.',
            'Aap $target% target par ya usse upar ho.',
            'आप $target% लक्ष्य पर या उससे ऊपर हैं।')
        : _say('${percentText(target - overall)} to go for your $target% target.',
            '$target% target ke liye ${percentText(target - overall)} aur chahiye.',
            '$target% लक्ष्य के लिए ${percentText(target - overall)} और चाहिए।');
    _localAnswer(
        '${_say('Overall: **${percentText(overall)}**.', 'Overall: **${percentText(overall)}**.', 'कुल: **${percentText(overall)}**।')} $gap\n$lines');
  }

  /// "maths homework ex 5.2": a Planner task due at the subject's next
  /// class.
  Future<void> _answerHomework(HomeworkRequest hw) async {
    final planner = ref.read(plannerProvider.notifier);
    final item = planner.draft(
      hw.title,
      due: hw.due,
      notes: homeworkNotes(hw.subject),
    );
    await planner.add(item);
    if (!ref.mounted) return;
    final when = whenText(item, _now()).toLowerCase();
    _localAnswer([
      _say('Homework added: **${item.title}**, due $when.',
          'Homework add kiya: **${item.title}**, $when tak.',
          'होमवर्क जोड़ा: **${item.title}**, $when तक।'),
      if (hw.fromTimetable)
        _say('That is your next ${hw.subject} class.',
            'Yeh aapki agli ${hw.subject} class hai.',
            'यह आपकी अगली ${hw.subject} क्लास है।'),
    ].join(' '));
  }

  /// "pending homework?": open homework, soonest first.
  void _answerHomeworkList() {
    final now = _now();
    final open = openHomework(ref.read(plannerProvider));
    if (open.isEmpty) {
      _localAnswer(_say('No homework pending. Tell me "maths homework ex 5.2" to add one.',
          'Koi homework baaki nahi. "maths homework ex 5.2" bolo to add ho jayega.',
          'कोई होमवर्क बाकी नहीं। "maths homework ex 5.2" कहें तो जुड़ जाएगा।'));
      return;
    }
    final lines = open
        .take(10)
        .map((i) => '- ${i.title} (${whenText(i, now)})')
        .join('\n');
    _localAnswer(
        '${_say('${open.length} homework pending:', '${open.length} homework baaki:', '${open.length} होमवर्क बाकी:')}\n$lines');
  }

  /// "kitna padha is hafte?": focus minutes per subject this week.
  void _answerStudyTime() {
    final now = _now();
    final prefs = ref.read(sharedPreferencesProvider);
    final days = [
      for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i),
    ];
    final bySubject = subjectMinutes(prefs, days);
    final total = days.fold<int>(
        0,
        (a, d) =>
            a + (prefs.getInt('study.minutes.${d.year}-${d.month}-${d.day}') ?? 0));
    final today = prefs
            .getInt('study.minutes.${now.year}-${now.month}-${now.day}') ??
        0;
    if (total == 0) {
      _localAnswer(_say(
          'No focus sessions in the last 7 days. Study → Focus timer counts them, and you can pick the subject there.',
          'Pichhle 7 din mein koi focus session nahi. Study → Focus timer mein subject chunkar shuru karo.',
          'पिछले 7 दिन में कोई फ़ोकस सेशन नहीं। Study → Focus timer में विषय चुनकर शुरू करें।'));
      return;
    }
    final lines = [
      for (final (name, m) in bySubject.take(8)) '- $name: $m min',
    ];
    final neglected =
        neglectedExams(ref.read(examsProvider), bySubject, now).take(3);
    _localAnswer([
      _say('Last 7 days: **$total minutes** of focus ($today today).',
          'Pichhle 7 din: **$total minute** focus (aaj $today).',
          'पिछले 7 दिन: **$total मिनट** फ़ोकस (आज $today)।'),
      ...lines,
      if (neglected.isNotEmpty)
        _say(
            'Exam soon with no focus time yet: ${neglected.map((e) => '${e.subject} (${whenExam(e, now)})').join(', ')}.',
            'Exam paas hai par abhi tak padhai nahi: ${neglected.map((e) => '${e.subject} (${whenExam(e, now)})').join(', ')}.',
            'एग्ज़ाम पास है पर अभी तक पढ़ाई नहीं: ${neglected.map((e) => '${e.subject} (${whenExam(e, now)})').join(', ')}।'),
    ].join('\n'));
  }

  /// "kal ka timetable?", "next class?": the timetable saved in Study.
  void _answerTimetable(int weekday, {required bool next}) {
    final now = _now();
    final all = ref.read(timetableProvider);
    if (next) {
      final cur = currentClass(all, now);
      final up = nextClass(all, now);
      final parts = [
        if (cur != null)
          _say('Now: **${cur.subject}** until ${clockText(cur.end)}.',
              'Abhi: **${cur.subject}**, ${clockText(cur.end)} tak.',
              'अभी: **${cur.subject}**, ${clockText(cur.end)} तक।'),
        if (up != null)
          _say(
              'Next class: **${up.$1.subject}** ${classDayText(up.$2, now)} at ${clockText(up.$1.start)}.',
              'Agli class: **${up.$1.subject}**, ${classDayText(up.$2, now)} ${clockText(up.$1.start)} baje.',
              'अगली क्लास: **${up.$1.subject}**, ${classDayText(up.$2, now)} ${clockText(up.$1.start)} बजे।'),
      ];
      _localAnswer(parts.join('\n'));
      return;
    }
    final day = weekdayLong[weekday - 1];
    final classes = classesOn(all, weekday);
    if (classes.isEmpty) {
      _localAnswer(_say('No classes on $day in your timetable.',
          '$day ko timetable mein koi class nahi hai.',
          '$day को टाइमटेबल में कोई क्लास नहीं है।'));
      return;
    }
    final lines = classes
        .map((c) => '- ${clockText(c.start)}: ${c.subject}')
        .join('\n');
    _localAnswer(
      '${_say('$day: ${classes.length} classes.', '$day: ${classes.length} classes.', '$day: ${classes.length} क्लास।')}\n$lines',
    );
  }

  /// "spent 200 on books" or "kitna kharcha hua?": the money log on the
  /// phone.
  Future<void> _answerMoney(MoneyCommand command) async {
    final ctrl = ref.read(moneyProvider.notifier);
    switch (command) {
      case AddMoney(:final paise, :final note, :final earned):
        final item = await ctrl.add(paise, note: note, earned: earned);
        if (!ref.mounted) return;
        final month = monthMoney(ref.read(moneyProvider), _now());
        final budget = ref.read(budgetProvider);
        final warn = !earned && budget > 0 && month.spent >= budget * 0.8
            ? '\n${month.spent > budget ? _say('⚠️ Over your monthly limit by ${rupees(month.spent - budget)}.', '⚠️ Mahine ki limit se ${rupees(month.spent - budget)} zyada.', '⚠️ महीने की सीमा से ${rupees(month.spent - budget)} ज़्यादा।') : _say('⚠️ ${rupees(budget - month.spent)} left of your monthly limit.', '⚠️ Mahine ki limit mein ${rupees(budget - month.spent)} bache.', '⚠️ महीने की सीमा में ${rupees(budget - month.spent)} बचे।')}'
            : '';
        _localAnswer(earned
            ? '${_say('Saved: +${rupees(paise)}', 'Save kiya: +${rupees(paise)}', 'सेव किया: +${rupees(paise)}')}${note.isEmpty ? '' : ' ($note)'}. '
                '${_say('Earned this month', 'Is mahine kamaye', 'इस महीने कमाए')}: ${rupees(month.earned)}.'
            : '${_say('Saved: ${rupees(paise)} on ${item.category.label}', 'Save kiya: ${rupees(paise)}, ${item.category.label}', 'सेव किया: ${rupees(paise)}, ${item.category.label}')}${note.isEmpty ? '' : ' ($note)'}. '
                '${_say('Spent this month', 'Is mahine kharcha', 'इस महीने खर्च')}: ${rupees(month.spent)}.$warn');
      case AskMoney(:final lastMonth):
        await ctrl.ready();
        if (!ref.mounted) return;
        final now = _now();
        final month = monthMoney(ref.read(moneyProvider),
            DateTime(now.year, now.month - (lastMonth ? 1 : 0)));
        if (month.items.isEmpty) {
          _localAnswer(_say(
              'Nothing saved for that month yet. Tell me "spent 120 on lunch" to start.',
              'Us mahine ka kuch save nahi hai. "120 ka khana" bolo, shuru ho jayega.',
              'उस महीने का कुछ सेव नहीं है। "120 का खाना" बोलिए, शुरू हो जाएगा।'));
          return;
        }
        final top = month.byCategory.entries
            .take(3)
            .map((e) => '- ${e.key.label}: ${rupees(e.value)}')
            .join('\n');
        _localAnswer(
          '${_say(lastMonth ? 'Last month' : 'This month', lastMonth ? 'Pichhle mahine' : 'Is mahine', lastMonth ? 'पिछले महीने' : 'इस महीने')}: '
          '${_say('spent', 'kharcha', 'खर्च')} ${rupees(month.spent)}, '
          '${_say('earned', 'kamaye', 'कमाए')} ${rupees(month.earned)}.'
          '${top.isEmpty ? '' : '\n$top'}',
        );
    }
  }

  /// "call Papa": finds the number in the phone's contacts (which never
  /// leave the phone) and offers the call or message card.
  Future<void> _answerContact(ContactRequest person) async {
    final (result, action, people) =
        await resolveContact(ref.read(contactBookProvider), person);
    if (!ref.mounted) return;
    switch (result) {
      case ContactLookup.found:
        ref.read(phoneOfferProvider.notifier).offer(action!);
        _localAnswer(
          '${action.label}${action.text.isEmpty ? '' : ': "${action.text}"'}\n'
          '${_say('Tap **Open** below. You press Call or Send yourself.', 'Neeche **Open** dabao. Call ya Send aap khud dabana.', 'नीचे **Open** दबाइए। Call या Send आप खुद दबाइए।')}',
        );
      case ContactLookup.many:
        _localAnswer(
          '${_say('More than one contact matches "${person.name}":', '"${person.name}" naam ke kai contacts hain:', '"${person.name}" नाम के कई संपर्क हैं:')}\n'
          '${people.map((p) => '• ${p.name}').join('\n')}\n'
          '${_say('Say the full name, like "call ${people.first.name}".', 'Poora naam bolo, jaise "call ${people.first.name}".', 'पूरा नाम बोलिए, जैसे "call ${people.first.name}"।')}',
        );
      case ContactLookup.none:
        _localAnswer(_say(
          'No contact named "${person.name}" on this phone. You can type the number instead.',
          '"${person.name}" naam ka koi contact nahi mila. Number likh sakte ho.',
          '"${person.name}" नाम का कोई संपर्क नहीं मिला। नंबर लिख सकते हैं।',
        ));
      case ContactLookup.noNumber:
        _localAnswer(_say(
          '${people.first.name} has no phone number saved.',
          '${people.first.name} ka koi number saved nahi hai.',
          '${people.first.name} का कोई नंबर सेव नहीं है।',
        ));
      case ContactLookup.noPermission:
        _localAnswer(_say(
          'AURIX needs permission to read your contacts to find "${person.name}". Allow it when asked, or type the number. Contacts stay on your phone.',
          '"${person.name}" dhoondhne ke liye Contacts ki permission chahiye. Puchhe to Allow karo, ya number likho. Contacts phone par hi rehte hain.',
          '"${person.name}" ढूंढने के लिए संपर्कों की अनुमति चाहिए। पूछे तो Allow कीजिए, या नंबर लिखिए। संपर्क फ़ोन पर ही रहते हैं।',
        ));
    }
  }

  /// Runs a routine by name and writes each step's result into one answer.
  Future<void> _runRoutine(Routine routine) async {
    final answer = ChatMessage(
      id: _newId(),
      author: ChatAuthor.aurix,
      text: '**${routine.name}**',
      createdAt: _now(),
      state: MessageState.streaming,
      engine: AiEngine.offline,
    );
    state = _with([...state.messages, answer]);
    final lines = <String>['**${routine.name}**'];
    await for (final r in ref.read(routineRunnerProvider).run(routine)) {
      if (!ref.mounted) return;
      // "Open a screen" steps become a suggestion in chat.
      lines.add(r.route != null
          ? '${_say('Next', 'Ab', 'अब')}: ${r.lines.first}'
          : r.lines.join('\n'));
      _update(answer.id, (m) => m.copyWith(text: lines.join('\n\n')));
    }
    if (!ref.mounted) return;
    _update(answer.id, (m) => m.copyWith(state: MessageState.done));
    _saveAnswer(answer.id);
  }

  /// Lists planner items; returns false when there is nothing to list for
  /// a "plan for today" question, so the AI can help plan instead.
  bool _answerPlanList(PlanListScope scope) {
    final now = _now();
    final items = ref.read(plannerProvider);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final shown = switch (scope) {
      PlanListScope.today => todayItems(items, now),
      PlanListScope.tomorrow => [
          for (final i in items)
            if (!i.done && i.due != null && sameDay(i.due!, tomorrow)) i,
        ],
      PlanListScope.all => items.where((i) => !i.done).toList(),
    };
    // Phone calendar events (if turned on) for today or tomorrow.
    final phone = ref.read(phoneEventsProvider);
    final events = switch (scope) {
      PlanListScope.today => phone.on(now),
      PlanListScope.tomorrow => phone.on(tomorrow),
      PlanListScope.all => const <CalendarEvent>[],
    };
    if (shown.isEmpty && events.isNotEmpty) {
      _localAnswer('${scope == PlanListScope.today ? _say('Today:', 'Aaj:', 'आज:') : _say('Tomorrow:', 'Kal:', 'कल:')}\n'
          '${events.take(15).map((e) => '- 📅 ${e.title} (${eventTime(e)})').join('\n')}');
      return true;
    }
    if (shown.isEmpty) {
      if (scope != PlanListScope.all) return false;
      _localAnswer(_say(
        'Your planner is empty. Say "remind me to … at 5 pm" or tap + in '
            'Planner.',
        'Planner khaali hai. "kal 5 baje … yaad dilana" bolo, ya Planner '
            'mein + dabao.',
        'प्लानर खाली है। "कल 5 बजे … याद दिलाना" बोलिए, या प्लानर में + '
            'दबाइए।',
      ));
      return true;
    }
    final lines = shown
        .take(15)
        .map((i) => '- ${i.title} (${whenText(i, now)})')
        .join('\n');
    final more = shown.length > 15 ? '\n…and ${shown.length - 15} more.' : '';
    final fromPhone = events.isEmpty
        ? ''
        : '\n${events.take(10).map((e) => '- 📅 ${e.title} (${eventTime(e)})').join('\n')}';
    final head = switch (scope) {
      PlanListScope.today => _say('Today:', 'Aaj:', 'आज:'),
      PlanListScope.tomorrow => _say('Tomorrow:', 'Kal:', 'कल:'),
      PlanListScope.all => _say('Your open items:', 'Baaki kaam:', 'बाकी काम:'),
    };
    _localAnswer('$head\n$lines$more$fromPhone');
    return true;
  }

  /// When a message states a lasting fact ("my exam is on 4 January"),
  /// offers to remember it. Nothing is saved without the user's tap.
  void _offerToRemember(String text) {
    if (!ref.read(memoryEnabledProvider)) return;
    final level = ref.read(safetyProvider).levelOf(ActionKind.rememberFacts);
    if (level == SafetyLevel.blocked) return;
    final fact = suggestMemory(text);
    if (fact == null) return;
    final clean = cleanMemory(fact);
    if (ref.read(memoriesProvider.notifier).contains(clean)) return;
    ref
        .read(memoryOfferProvider.notifier)
        .offer(MemoryOffer.save(clean, source: MemorySource.suggested));
  }

  void _startReply() {
    final history = state.messages
        .where((m) => m.state != MessageState.failed && m.text.isNotEmpty)
        .toList();
    final turns = history
        .skip(history.length > historyLimit ? history.length - historyLimit : 0)
        .map(
          (m) => AiTurn(m.isUser ? AiRole.user : AiRole.assistant, m.text),
        )
        .toList();

    final answer = ChatMessage(
      id: _newId(),
      author: ChatAuthor.aurix,
      text: '',
      createdAt: _now(),
      state: MessageState.streaming,
    );
    state = _with([...state.messages, answer]);

    final request = AiRequest(system: systemPrompt(), turns: turns);
    final buffer = StringBuffer();
    _reply = ref.read(aiGatewayProvider).reply(request).listen(
      (event) {
        switch (event) {
          case AiStarted(:final engine):
            _update(answer.id, (m) => m.copyWith(engine: engine));
          case AiText(:final delta):
            buffer.write(delta);
            final text = buffer.toString();
            _update(answer.id, (m) => m.copyWith(text: text));
          case AiNotice(:final message):
            _update(answer.id, (m) => m.copyWith(notice: message));
        }
      },
      onError: (Object error) {
        final e = error is AiException
            ? error
            : const AiException(
                AiErrorKind.unknown,
                'Something went wrong. Please try again.',
              );
        _update(
          answer.id,
          (m) => m.copyWith(
            text: buffer.toString().trimRight(),
            state: MessageState.failed,
            error: e.message,
            errorKind: e.kind,
          ),
        );
        _reply = null;
        _saveAnswer(answer.id);
      },
      onDone: () {
        _update(
          answer.id,
          (m) => m.isStreaming
              ? m.copyWith(
                  text: buffer.toString().trimRight(),
                  state: MessageState.done,
                )
              : m,
        );
        _reply = null;
        _saveAnswer(answer.id);
      },
      cancelOnError: true,
    );
  }

  void _update(String id, ChatMessage Function(ChatMessage) change) {
    state = _with([
      for (final m in state.messages) m.id == id ? change(m) : m,
    ]);
  }

  /// Saves a finished, stopped or failed answer (empty ones are skipped).
  void _saveAnswer(String id) {
    final conversation = state.conversationId;
    final message = state.messages.where((m) => m.id == id).firstOrNull;
    if (conversation == null || message == null) return;
    if (message.isStreaming) return;
    if (message.text.isEmpty && message.state != MessageState.failed) return;
    _queue(() => _repo.saveMessage(conversation, message));
  }

  /// Stops the answer being written; keeps what is there.
  void stop() {
    final last = state.messages.isEmpty ? null : state.messages.last;
    _reply?.cancel();
    _reply = null;
    if (last != null && last.isStreaming) {
      _update(
        last.id,
        (m) =>
            m.copyWith(text: m.text.trimRight(), state: MessageState.stopped),
      );
      _saveAnswer(last.id);
    }
  }

  /// Asks again: removes the last AURIX answer and writes a new one.
  void retry() {
    if (state.isReplying || state.messages.isEmpty) return;
    final messages = [...state.messages];
    if (!messages.last.isUser) {
      final removed = messages.removeLast();
      _queue(() => _repo.deleteMessage(removed.id));
    }
    if (messages.isEmpty || !messages.last.isUser) return;
    state = _with(messages);
    _startReply();
  }

  void delete(String id) {
    if (state.isReplying && state.messages.last.id == id) stop();
    state = _with(state.messages.where((m) => m.id != id).toList());
    _queue(() => _repo.deleteMessage(id));
  }

  /// Starts a fresh conversation. The old one stays in the history.
  void newChat() {
    stop();
    state = const ChatState();
  }

  /// Opens a saved conversation from the history.
  Future<void> open(String conversationId) async {
    stop();
    await flush();
    final messages = await _repo.messages(conversationId);
    state = ChatState(conversationId: conversationId, messages: messages);
  }

  /// Called when conversations are deleted from the history.
  void forget(String? conversationId) {
    if (conversationId == null || state.conversationId == conversationId) {
      newChat();
    }
  }
}
