import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/aurix_colors.dart';
import '../../core/design/aurix_tokens.dart';
import '../../core/security/app_lock.dart';
import '../../core/widgets/aurix_background.dart';
import '../../core/widgets/aurix_button.dart';

/// Covers the whole app while App lock is on and locked. Also watches the
/// app going to the background and coming back.
class LockGate extends ConsumerStatefulWidget {
  const LockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<LockGate> createState() => _LockGateState();
}

class _LockGateState extends ConsumerState<LockGate>
    with WidgetsBindingObserver {
  late final AppLockController _lock;
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    _lock = ref.read(appLockProvider.notifier);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused || s == AppLifecycleState.hidden) {
      _lock.left();
      _asked = false;
    } else if (s == AppLifecycleState.resumed) {
      _lock.returned();
    }
  }

  Future<void> _unlock() async {
    _asked = true;
    await _lock.unlock();
  }

  @override
  Widget build(BuildContext context) {
    final locked = ref.watch(appLockProvider.select((s) => s.locked));
    if (locked && !_asked) {
      // Ask once by itself when the lock screen appears; the button is
      // there if the person cancels the phone's prompt.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_asked) _unlock();
      });
    }
    return Stack(
      children: [
        // Keeps the app alive underneath, but hidden and unreachable.
        Offstage(offstage: locked, child: widget.child),
        if (locked) _LockScreen(onUnlock: _unlock),
      ],
    );
  }
}

class _LockScreen extends StatelessWidget {
  const _LockScreen({required this.onUnlock});

  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      key: const Key('lock-screen'),
      color: AurixColors.background,
      child: AurixBackground(
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AurixSpacing.xxl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_outline,
                      size: 56, color: AurixColors.cyan),
                  const SizedBox(height: AurixSpacing.lg),
                  Text('AURIX is locked',
                      style: text.titleLarge, textAlign: TextAlign.center),
                  const SizedBox(height: AurixSpacing.sm),
                  Text(
                    'Use your fingerprint, face or phone PIN to open it.',
                    style: text.bodyMedium
                        ?.copyWith(color: AurixColors.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AurixSpacing.xl),
                  AurixButton(
                    key: const Key('lock-unlock'),
                    label: 'Unlock',
                    icon: Icons.fingerprint,
                    onPressed: onUnlock,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
