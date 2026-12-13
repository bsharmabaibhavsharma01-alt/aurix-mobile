import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/chat/chat_screen.dart';
import '../features/chat/conversations_screen.dart';
import '../features/design_system/design_system_screen.dart';
import '../features/home/home_screen.dart';
import '../features/more/more_screen.dart';
import '../core/settings/settings_controller.dart';
import '../features/planner/planner_screen.dart';
import '../features/safety/audit_screen.dart';
import '../features/safety/safety_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/shell/animated_branch_container.dart';
import '../features/shell/app_shell.dart';
import '../features/splash/splash_screen.dart';
import '../features/study/study_screen.dart';
import '../features/welcome/welcome_screen.dart';
import '../features/voice/voice_mode_screen.dart';
import '../features/memory/memory_screen.dart';
import '../features/docs/docs_screen.dart';
import '../features/research/research_screen.dart';
import '../features/agent/agent_screen.dart';
import '../features/goals/goals_screen.dart';
import '../features/routines/routines_screen.dart';
import '../features/diagnostics/problems_screen.dart';
import '../features/help/help_screen.dart';
import '../features/whats_new/whats_new_screen.dart';
import '../features/money/money_screen.dart';
import '../features/review/review_screen.dart';

/// Screen addresses used with context.go / context.push.
abstract final class AurixRoutes {
  static const String splash = '/splash';
  static const String home = '/home';
  static const String chat = '/chat';
  static const String planner = '/planner';
  static const String study = '/study';
  static const String more = '/more';
  static const String design = '/design';
  static const String settings = '/settings';
  static const String welcome = '/welcome';
  static const String chats = '/chats';
  static const String safety = '/safety';
  static const String audit = '/audit';
  static const String voice = '/voice';
  static const String memory = '/memory';
  static const String docs = '/docs';
  static const String research = '/research';
  static const String agent = '/agent';
  static const String goals = '/goals';
  static const String routines = '/routines';
  static const String problems = '/problems';
  static const String help = '/help';
  static const String whatsNew = '/whats-new';
  static const String money = '/money';
  static const String review = '/review';
}

/// How long the animated splash stays. Tests override it with a short time.
final splashDurationProvider = Provider<Duration>(
  (ref) => const Duration(milliseconds: 2600),
);

/// The app's router, created once per ProviderScope.
final routerProvider = Provider<GoRouter>((ref) {
  final router = buildRouter(
    splashDuration: ref.watch(splashDurationProvider),
    isOnboarded: () => ref.read(settingsProvider).onboarded,
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Splash, then five tabs (Home, Chat, Planner, Study, More). Each tab keeps
/// its own history. Full-screen pages such as the design system open above
/// the tab bar.
GoRouter buildRouter({
  required Duration splashDuration,
  bool Function()? isOnboarded,
}) {
  final rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  late final GoRouter router;

  router = GoRouter(
    navigatorKey: rootKey,
    initialLocation: AurixRoutes.splash,
    routes: [
      GoRoute(
        path: AurixRoutes.splash,
        pageBuilder: (context, state) => NoTransitionPage<void>(
          key: state.pageKey,
          child: SplashScreen(
            duration: splashDuration,
            onFinished: () => router.go(
              (isOnboarded?.call() ?? true)
                  ? AurixRoutes.home
                  : AurixRoutes.welcome,
            ),
          ),
        ),
      ),
      GoRoute(
        path: AurixRoutes.welcome,
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          transitionDuration: const Duration(milliseconds: 500),
          child: WelcomeScreen(onDone: () => router.go(AurixRoutes.home)),
          transitionsBuilder: (context, animation, secondary, child) =>
              FadeTransition(opacity: animation, child: child),
        ),
      ),
      StatefulShellRoute(
        pageBuilder: (context, state, shell) => CustomTransitionPage<void>(
          key: state.pageKey,
          transitionDuration: const Duration(milliseconds: 500),
          child: AppShell(shell: shell),
          transitionsBuilder: (context, animation, secondary, child) =>
              FadeTransition(
            opacity: animation.drive(CurveTween(curve: Curves.easeOut)),
            child: child,
          ),
        ),
        navigatorContainerBuilder: (context, shell, children) =>
            AnimatedBranchContainer(
          currentIndex: shell.currentIndex,
          children: children,
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AurixRoutes.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AurixRoutes.chat,
                builder: (context, state) => const ChatScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AurixRoutes.planner,
                builder: (context, state) => const PlannerScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AurixRoutes.study,
                builder: (context, state) => const StudyScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AurixRoutes.more,
                builder: (context, state) => const MoreScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AurixRoutes.design,
        parentNavigatorKey: rootKey,
        builder: (context, state) => const DesignSystemScreen(),
      ),
      GoRoute(
        path: AurixRoutes.chats,
        parentNavigatorKey: rootKey,
        builder: (context, state) => const ConversationsScreen(),
      ),
      GoRoute(
        path: AurixRoutes.safety,
        parentNavigatorKey: rootKey,
        builder: (context, state) => const SafetyScreen(),
      ),
      GoRoute(
        path: AurixRoutes.audit,
        parentNavigatorKey: rootKey,
        builder: (context, state) => const AuditScreen(),
      ),
      GoRoute(
        path: AurixRoutes.whatsNew,
        parentNavigatorKey: rootKey,
        builder: (context, state) => const WhatsNewScreen(),
      ),
      GoRoute(
        path: AurixRoutes.goals,
        parentNavigatorKey: rootKey,
        builder: (context, state) => const GoalsScreen(),
      ),
      GoRoute(
        path: AurixRoutes.agent,
        parentNavigatorKey: rootKey,
        builder: (context, state) => const AgentScreen(),
      ),
      GoRoute(
        path: AurixRoutes.research,
        parentNavigatorKey: rootKey,
        builder: (context, state) => ResearchScreen(
            startOnNews: state.uri.queryParameters['tab'] == 'news'),
      ),
      GoRoute(
        path: AurixRoutes.docs,
        parentNavigatorKey: rootKey,
        builder: (context, state) => const DocsScreen(),
      ),
      GoRoute(
        path: AurixRoutes.review,
        parentNavigatorKey: rootKey,
        builder: (context, state) => const ReviewScreen(),
      ),
      GoRoute(
        path: AurixRoutes.money,
        parentNavigatorKey: rootKey,
        builder: (context, state) => const MoneyScreen(),
      ),
      GoRoute(
        path: AurixRoutes.help,
        parentNavigatorKey: rootKey,
        builder: (context, state) => const HelpScreen(),
      ),
      GoRoute(
        path: AurixRoutes.problems,
        parentNavigatorKey: rootKey,
        builder: (context, state) => const ProblemsScreen(),
      ),
      GoRoute(
        path: AurixRoutes.routines,
        parentNavigatorKey: rootKey,
        builder: (context, state) => const RoutinesScreen(),
      ),
      GoRoute(
        path: '${AurixRoutes.routines}/run/:id',
        parentNavigatorKey: rootKey,
        builder: (context, state) =>
            RoutineRunScreen(routineId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: AurixRoutes.memory,
        parentNavigatorKey: rootKey,
        builder: (context, state) => const MemoryScreen(),
      ),
      GoRoute(
        path: AurixRoutes.voice,
        parentNavigatorKey: rootKey,
        builder: (context, state) => const VoiceModeScreen(),
      ),
      GoRoute(
        path: AurixRoutes.settings,
        parentNavigatorKey: rootKey,
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
  return router;
}
