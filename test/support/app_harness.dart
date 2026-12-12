import 'dart:typed_data';

import 'package:aurix/app/app.dart';
import 'package:aurix/app/router.dart';
import 'package:aurix/app/theme/aurix_theme.dart';
import 'package:aurix/core/safety/safety.dart';
import 'package:aurix/core/security/secret_store.dart';
import 'package:aurix/core/settings/settings_controller.dart';
import 'package:aurix/core/memory/memory.dart';
import 'package:aurix/core/money/money.dart';
import 'package:aurix/core/planner/phone_calendar.dart';
import 'package:aurix/core/planner/planner.dart';
import 'package:aurix/core/planner/reminders.dart';
import 'package:aurix/core/docs/doc_text.dart';
import 'package:aurix/core/goals/goals.dart';
import 'package:aurix/core/security/app_lock.dart';
import 'package:aurix/core/phone/app_shortcuts.dart';
import 'package:aurix/core/phone/contacts.dart';
import 'package:aurix/core/phone/phone_actions.dart';
import 'package:aurix/core/docs/documents.dart';
import 'package:aurix/core/study/flashcards.dart';
import 'package:aurix/core/voice/voice.dart';
import 'package:aurix/features/chat/chat_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_calendar.dart';
import 'fake_contacts.dart';
import 'fake_files.dart';
import 'fake_lock.dart';
import 'fake_reminders.dart';
import 'fake_voice.dart';

/// Saved settings for a user who finished the welcome screen.
const Map<String, Object> onboardedPrefs = {'settings.onboarded': true};

/// Provider overrides every test needs: app storage (in memory) and an
/// in-memory secret store instead of the phone's Keystore.
Future<List<Override>> testOverrides({
  Map<String, Object> prefs = onboardedPrefs,
  SecretStore? secrets,
  ChatRepository? chats,
  AuditLog? audit,
  MemoryStore? memories,
  PlannerStore? planner,
  ReminderScheduler? reminders,
  FlashcardStore? flashcards,
  DocStore? docs,
  FilePickerService? files,
  TextSharer? sharer,
  AppShortcuts? shortcuts,
  GoalStore? goals,
  DeviceAuth? lock,
  ContactBook? contacts,
  PhoneCalendar? calendar,
  MoneyStore? money,
  VoiceInput? mic,
  VoiceOutput? speaker,
  List<Override> extra = const [],
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final instance = await SharedPreferences.getInstance();
  return [
    sharedPreferencesProvider.overrideWithValue(instance),
    secretStoreProvider.overrideWithValue(secrets ?? MemorySecretStore()),
    chatRepositoryProvider.overrideWithValue(chats ?? MemoryChatRepository()),
    auditLogProvider.overrideWithValue(audit ?? MemoryAuditLog()),
    memoryStoreProvider.overrideWithValue(memories ?? InMemoryMemoryStore()),
    plannerStoreProvider.overrideWithValue(planner ?? InMemoryPlannerStore()),
    flashcardStoreProvider.overrideWithValue(
      flashcards ?? InMemoryFlashcardStore(),
    ),
    docStoreProvider.overrideWithValue(docs ?? InMemoryDocStore()),
    filePickerProvider.overrideWithValue(files ?? FakeFilePicker()),
    pdfTextReaderProvider.overrideWithValue(FakePdfReader()),
    appShortcutsProvider.overrideWithValue(shortcuts ?? NoShortcuts()),
    goalStoreProvider.overrideWithValue(goals ?? InMemoryGoalStore()),
    deviceAuthProvider.overrideWithValue(lock ?? FakeDeviceAuth()),
    contactBookProvider.overrideWithValue(contacts ?? FakeContactBook()),
    phoneCalendarProvider.overrideWithValue(calendar ?? FakePhoneCalendar()),
    moneyStoreProvider.overrideWithValue(money ?? InMemoryMoneyStore()),
    secureScreenProvider.overrideWithValue(FakeSecureScreen()),
    textSharerProvider.overrideWithValue(sharer ?? RecordingSharer()),
    reminderSchedulerProvider.overrideWithValue(
      reminders ?? FakeReminderScheduler(),
    ),
    voiceInputProvider.overrideWithValue(mic ?? FakeVoiceInput()),
    voiceOutputProvider.overrideWithValue(speaker ?? FakeVoiceOutput()),
    ...extra,
  ];
}

/// Shows one screen inside the AURIX theme with test providers.
Future<void> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  Map<String, Object> prefs = onboardedPrefs,
  SecretStore? secrets,
  ChatRepository? chats,
  AuditLog? audit,
  MemoryStore? memories,
  PlannerStore? planner,
  ReminderScheduler? reminders,
  FlashcardStore? flashcards,
  DocStore? docs,
  FilePickerService? files,
  TextSharer? sharer,
  AppShortcuts? shortcuts,
  GoalStore? goals,
  DeviceAuth? lock,
  ContactBook? contacts,
  PhoneCalendar? calendar,
  MoneyStore? money,
  VoiceInput? mic,
  VoiceOutput? speaker,
  List<Override> extra = const [],
  TransitionBuilder? builder,
}) async {
  final overrides = await tester.runAsync(
    () => testOverrides(
      prefs: prefs,
      secrets: secrets,
      chats: chats,
      audit: audit,
      memories: memories,
      planner: planner,
      reminders: reminders,
      flashcards: flashcards,
      docs: docs,
      files: files,
      sharer: sharer,
      shortcuts: shortcuts,
      goals: goals,
      lock: lock,
      contacts: contacts,
      calendar: calendar,
      money: money,
      mic: mic,
      speaker: speaker,
      extra: extra,
    ),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides!,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AurixTheme.dark(),
        builder: builder,
        home: screen,
      ),
    ),
  );
}

/// Starts the full app with a short splash and waits until Home is showing
/// (or the welcome screen, for a first run).
Future<void> pumpAurixApp(
  WidgetTester tester, {
  Map<String, Object> prefs = onboardedPrefs,
  SecretStore? secrets,
  ChatRepository? chats,
  AuditLog? audit,
  MemoryStore? memories,
  PlannerStore? planner,
  ReminderScheduler? reminders,
  FlashcardStore? flashcards,
  DocStore? docs,
  FilePickerService? files,
  TextSharer? sharer,
  AppShortcuts? shortcuts,
  GoalStore? goals,
  DeviceAuth? lock,
  ContactBook? contacts,
  PhoneCalendar? calendar,
  MoneyStore? money,
  VoiceInput? mic,
  VoiceOutput? speaker,
  List<Override> extra = const [],
}) async {
  final overrides = await tester.runAsync(
    () => testOverrides(
      prefs: prefs,
      secrets: secrets,
      chats: chats,
      audit: audit,
      memories: memories,
      planner: planner,
      reminders: reminders,
      flashcards: flashcards,
      docs: docs,
      files: files,
      sharer: sharer,
      shortcuts: shortcuts,
      goals: goals,
      lock: lock,
      contacts: contacts,
      calendar: calendar,
      money: money,
      mic: mic,
      speaker: speaker,
      extra: extra,
    ),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...overrides!,
        splashDurationProvider.overrideWithValue(
          const Duration(milliseconds: 100),
        ),
      ],
      child: const AurixApp(),
    ),
  );
  await tester.pump(const Duration(milliseconds: 150));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 100));
  // Home's entrance animation.
  await tester.pump(const Duration(milliseconds: 600));
}

/// Lets screen changes and animations finish (the app has looping
/// animations, so pumpAndSettle would never finish).
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

/// Presses the Android back button.
Future<void> pressBack(WidgetTester tester) async {
  final message = const JSONMethodCodec().encodeMethodCall(
    const MethodCall('popRoute'),
  );
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    message,
    (_) {},
  );
  await settle(tester);
}

/// Scrolls the first scrollable on screen (or [scrollable]) until [finder]
/// is built and visible.
Future<void> scrollTo(
  WidgetTester tester,
  Finder finder, {
  Finder? scrollable,
}) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: scrollable ?? find.byType(Scrollable).first,
  );
  await tester.pump();
}

/// Records the shortcut handler instead of using the launcher.
class NoShortcuts implements AppShortcuts {
  void Function(String route)? open;

  @override
  Future<void> start(void Function(String route) onOpen) async => open = onOpen;
}

/// Records what would be shared.
class RecordingSharer implements TextSharer {
  final List<String> shared = [];
  final List<(String, Uint8List)> files = [];

  @override
  Future<void> share(String text, {String? subject}) async => shared.add(text);

  @override
  Future<void> shareFile(String name, Uint8List bytes,
          {String? subject}) async =>
      files.add((name, bytes));
}
