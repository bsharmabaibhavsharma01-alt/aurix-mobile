import 'package:aurix/core/settings/settings_controller.dart';
import 'package:aurix/core/study/flashcards.dart';
import 'package:aurix/core/study/syllabus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Pasted chapter lists are split and cleaned', () {
    expect(splitChapters('1. Climate\n2) Soil Resources\n\nCh 3 - Natural Vegetation\n- Water Resources\nclimate'),
        ['Climate', 'Soil Resources', 'Natural Vegetation', 'Water Resources']);
    expect(splitChapters('Light, Sound; Electricity'),
        ['Light', 'Sound', 'Electricity']);
    expect(splitChapters('   '), isEmpty);
  });

  test('Chapters move through studied and revised; progress adds up',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      studyClockProvider.overrideWithValue(() => DateTime(2026, 12, 14)),
    ]);
    addTearDown(c.dispose);
    final s = c.read(syllabusProvider.notifier);
    expect(await s.addChapters('Geography', ['Climate', 'Soil Resources', 'Minerals']), 3);
    expect(await s.addChapters('geography', ['climate', 'Water']), 1,
        reason: 'Climate is already there');
    final soil = await s.markByName('Soil Resources ho gaya', ChapterState.done);
    expect(soil!.name, 'Soil Resources');
    await s.markByName('revised Climate', ChapterState.revised);
    expect(await s.markByName('nothing here', ChapterState.done), isNull);
    final soilNow = c.read(syllabusProvider).firstWhere((x) => x.name == 'Soil Resources');
    expect(soilNow.studiedAt, DateTime(2026, 12, 14));
    final saved = Chapter.fromJson(soilNow.toJson())!;
    expect(saved.studiedAt, DateTime(2026, 12, 14));
    final p = progressOf(c.read(syllabusProvider), 'Geography');
    expect((p.studied, p.revised, p.total), (2, 1, 4));
    expect(percentOf(p), 50);
    expect(ChapterState.revised.next, ChapterState.todo);

    // Read back from storage.
    final c2 = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
    ]);
    addTearDown(c2.dispose);
    expect(c2.read(syllabusProvider), hasLength(4));
    await c2.read(syllabusProvider.notifier).removeSubject('GEOGRAPHY');
    expect(c2.read(syllabusProvider), isEmpty);
  });

  test('Chat words for a chapter update and a syllabus question', () {
    expect(chapterUpdateWanted('Climate chapter ho gaya'), ChapterState.done);
    expect(chapterUpdateWanted('finished Soil'), ChapterState.done);
    expect(chapterUpdateWanted('revised Minerals chapter'), ChapterState.revised);
    expect(chapterUpdateWanted('what is climate'), isNull);
    expect(asksSyllabus('syllabus kitna hua?'), isTrue);
    expect(asksSyllabus('how much syllabus is left'), isTrue);
    expect(asksSyllabus('geography syllabus?'), isTrue);
    expect(asksSyllabus('ICSE syllabus for class 10 maths topics explained'), isFalse);
  });
}
