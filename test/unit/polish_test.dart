import 'package:aurix/features/chat/chat_screen.dart';
import 'package:aurix/features/chat/widgets/markdown_lite.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Copied answers have no Markdown signs', () {
    expect(
      plainText(
          '## Plan\n- **Geography** first\n1. Use `for` loops\nDone *today*'),
      'Plan\n• Geography first\n1. Use for loops\nDone today',
    );
    expect(plainText('5 * 3 = 15'), '5 * 3 = 15');
  });

  test('Day separators read naturally', () {
    final now = DateTime(2026, 12, 11, 20);
    expect(dayLabel(DateTime(2026, 12, 11, 8), now), 'Today');
    expect(dayLabel(DateTime(2026, 12, 10, 23), now), 'Yesterday');
    expect(dayLabel(DateTime(2026, 12, 1), now), 'Tuesday, 1 December');
    expect(dayLabel(DateTime(2025, 12, 1), now), 'Monday, 1 December 2025');
  });
}
