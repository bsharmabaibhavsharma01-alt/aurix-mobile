import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/phone/phone_actions.dart';
import '../../core/voice/voice.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_button.dart';
import '../chat/chat_controller.dart';
import 'voice_orb.dart';

/// What the hands-free loop is doing now.
enum VoicePhase { idle, listening, thinking, speaking, problem }

/// Hands-free voice mode: listen, send to AURIX, read the answer aloud,
/// then listen again. The conversation is the same one as in Chat.
class VoiceModeScreen extends ConsumerStatefulWidget {
  const VoiceModeScreen({super.key});

  @override
  ConsumerState<VoiceModeScreen> createState() => _VoiceModeScreenState();
}

class _VoiceModeScreenState extends ConsumerState<VoiceModeScreen> {
  late final VoiceInput _input;
  late final VoiceOutput _output;
  late final VoiceModeActive _active;
  StreamSubscription<HearEvent>? _sub;
  VoicePhase _phase = VoicePhase.idle;
  String _heard = '';
  String _answer = '';
  String? _problem;
  double _level = 0;

  /// Stays on until the user pauses; then the loop waits for a tap.
  bool _loop = true;

  @override
  void initState() {
    super.initState();
    _input = ref.read(voiceInputProvider);
    _output = ref.read(voiceOutputProvider);
    _active = ref.read(voiceModeActiveProvider.notifier);
    _output.speaking.addListener(_onSpeaking);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _active.set(true);
      _startListening();
    });
  }

  @override
  void dispose() {
    _output.speaking.removeListener(_onSpeaking);
    _sub?.cancel();
    if (_phase == VoicePhase.listening) _input.cancel();
    _output.stop();
    // Riverpod does not allow changes while the tree is being torn down.
    final active = _active;
    Future<void>.microtask(() => active.set(false));
    super.dispose();
  }

  void _setPhase(VoicePhase phase) {
    if (mounted) setState(() => _phase = phase);
  }

  void _startListening() {
    _sub?.cancel();
    _output.stop();
    setState(() {
      _phase = VoicePhase.listening;
      _heard = '';
      _problem = null;
      _level = 0;
    });
    _sub = _input.listen(ref.read(voiceLocaleProvider)).listen(
      (event) {
        if (!mounted) return;
        switch (event) {
          case HearPartial(:final text):
            setState(() => _heard = text);
          case HearLevel(:final level):
            setState(() => _level = level);
          case HearFinal(:final text):
            _onHeard(text.trim());
          case HearError(:final message):
            setState(() {
              _phase = VoicePhase.problem;
              _problem = message;
            });
        }
      },
      onDone: () {
        // The phone stopped listening without words: wait for a tap.
        if (mounted && _phase == VoicePhase.listening) {
          _setPhase(VoicePhase.idle);
        }
      },
    );
  }

  void _onHeard(String text) {
    if (text.isEmpty) {
      _setPhase(VoicePhase.idle);
      return;
    }
    final lower = text.toLowerCase();
    if (const ['stop', 'bas', 'band karo', 'बस', 'रुको'].contains(lower)) {
      _loop = false;
      _setPhase(VoicePhase.idle);
      return;
    }
    setState(() {
      _heard = text;
      _answer = '';
      _phase = VoicePhase.thinking;
    });
    ref.read(chatProvider.notifier).send(text);
    // The chat refuses during emergency stop: its last message is then a
    // finished AURIX notice, which the listener below reads aloud.
    _checkFinished(ref.read(chatProvider));
  }

  void _checkFinished(ChatState chat) {
    if (_phase != VoicePhase.thinking || chat.isReplying) return;
    final last = chat.messages.isEmpty ? null : chat.messages.last;
    if (last == null || last.isUser) return;
    final text = last.error ?? last.text;
    setState(() {
      _answer = text;
      _phase = VoicePhase.speaking;
    });
    final voice = ref.read(voiceSettingsProvider);
    _output.speak(
      text,
      localeId: ref.read(voiceLocaleProvider),
      rate: voice.rate,
      pitch: voice.pitch,
    );
  }

  void _onSpeaking() {
    if (!mounted || _phase != VoicePhase.speaking) return;
    if (_output.speaking.value) return;
    if (_loop) {
      _startListening();
    } else {
      _setPhase(VoicePhase.idle);
    }
  }

  void _onOrbTap() {
    switch (_phase) {
      case VoicePhase.listening:
        _input.stop();
      case VoicePhase.thinking:
        ref.read(chatProvider.notifier).stop();
        _setPhase(VoicePhase.idle);
      case VoicePhase.speaking:
        // Interrupt AURIX and talk.
        _loop = true;
        _startListening();
      case VoicePhase.idle:
      case VoicePhase.problem:
        _loop = true;
        _startListening();
    }
  }

  String _title(bool hindi) => switch (_phase) {
        VoicePhase.listening => hindi ? 'बोलिए…' : 'Listening…',
        VoicePhase.thinking => hindi ? 'सोच रहा हूँ…' : 'Thinking…',
        VoicePhase.speaking => hindi ? 'AURIX बोल रहा है' : 'AURIX is speaking',
        VoicePhase.problem => 'Voice problem',
        VoicePhase.idle => hindi ? 'बात करने के लिए टैप करें' : 'Tap to talk',
      };

  String get _hint => switch (_phase) {
        VoicePhase.listening => 'Tap the orb when you finish.',
        VoicePhase.thinking => 'Tap the orb to stop.',
        VoicePhase.speaking => 'Tap the orb to interrupt.',
        VoicePhase.problem => 'Tap the orb to try again.',
        VoicePhase.idle => 'Say "stop" or "bas" to pause hands-free.',
      };

  @override
  Widget build(BuildContext context) {
    ref.listen(chatProvider, (_, next) => _checkFinished(next));
    final textTheme = Theme.of(context).textTheme;
    final hindi = ref.watch(voiceLocaleProvider) == 'hi-IN';
    final shown = _phase == VoicePhase.problem
        ? (_problem ?? '')
        : (_answer.isNotEmpty && _phase != VoicePhase.listening
            ? speakableText(_answer)
            : _heard);

    return Scaffold(
      key: const Key('screen-voice'),
      body: AurixBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AurixSpacing.xl),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    key: const Key('voice-close'),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.close),
                    color: AurixColors.textSecondary,
                  ),
                ),
                const Spacer(),
                Text(
                  _title(hindi),
                  key: const Key('voice-phase'),
                  style: textTheme.headlineSmall,
                ),
                const SizedBox(height: AurixSpacing.xxl),
                Semantics(
                  button: true,
                  label: _hint,
                  child: GestureDetector(
                    key: const Key('voice-orb'),
                    onTap: _onOrbTap,
                    child: VoiceOrb(
                      level: _phase == VoicePhase.listening ? _level : 0.2,
                      size: 180,
                      active: _phase != VoicePhase.idle &&
                          _phase != VoicePhase.problem,
                      speaking: _phase == VoicePhase.speaking,
                    ),
                  ),
                ),
                const SizedBox(height: AurixSpacing.xxl),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 180),
                  child: SingleChildScrollView(
                    child: Text(
                      shown,
                      key: const Key('voice-text'),
                      textAlign: TextAlign.center,
                      style: textTheme.bodyLarge?.copyWith(
                        color: _phase == VoicePhase.problem
                            ? AurixColors.warning
                            : AurixColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                if (ref.watch(phoneOfferProvider) case final phone?)
                  Padding(
                    padding: const EdgeInsets.only(top: AurixSpacing.md),
                    child: AurixButton(
                      key: const Key('voice-phone-open'),
                      label: 'Open: ${phone.label}',
                      icon: Icons.open_in_new,
                      onPressed: () async {
                        _loop = false;
                        ref.read(phoneOfferProvider.notifier).dismiss();
                        await runPhoneAction(context, ref, phone);
                      },
                    ),
                  ),
                const Spacer(),
                Text(
                  _hint,
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(
                    color: AurixColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AurixSpacing.md),
                AurixButton(
                  key: const Key('voice-done'),
                  label: 'Back to chat',
                  icon: Icons.chat_bubble_outline,
                  variant: AurixButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
