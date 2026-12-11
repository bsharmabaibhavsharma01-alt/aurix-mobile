import 'package:flutter/material.dart';

import '../../core/widgets/coming_soon_view.dart';

/// Chat tab. The chat screen arrives on Days 8–10, the AI on Days 11–15.
class ChatScreen extends StatelessWidget {
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ComingSoonView(
      key: Key('screen-chat'),
      title: 'Chat with AURIX',
      icon: Icons.chat_bubble_outline,
      description: 'Ask anything in English, Hindi or Hinglish. '
          'AURIX answers with Gemini, and Groq when Gemini is busy.',
      arrives: 'Days 8–15',
    );
  }
}
