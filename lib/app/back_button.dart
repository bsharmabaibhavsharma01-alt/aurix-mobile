import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'router.dart';

/// Android back button for the whole app.
///
/// Some screens (Study decks and quizzes, documents, dialogs, bottom sheets)
/// open with Navigator.push on the root navigator, outside go_router's own
/// list of pages. go_router's back handling does not see them, so the back
/// button used to close the whole app instead of closing that screen.
///
/// This dispatcher first closes whatever is open on the root navigator, and
/// only then lets go_router handle back (tabs, Home, "press again to close").
class AurixBackButtonDispatcher extends RootBackButtonDispatcher {
  AurixBackButtonDispatcher(this.router);

  final GoRouter router;

  @override
  Future<bool> didPopRoute() async {
    final root = router.routerDelegate.navigatorKey.currentState;
    if (root != null && root.canPop()) {
      await root.maybePop();
      return true;
    }
    return super.didPopRoute();
  }
}

final backButtonDispatcherProvider = Provider<AurixBackButtonDispatcher>(
  (ref) => AurixBackButtonDispatcher(ref.watch(routerProvider)),
);


/// Keeps the Android back button inside AURIX.
///
/// The app runs in a FlutterFragmentActivity (needed for the fingerprint
/// lock). There, whenever a tab's own navigator reports "nothing to go back
/// to", Flutter tells Android it does not handle back, and Android then
/// closes the app on the next press, before AURIX's back code runs. AURIX
/// always handles back itself (screen on top → close it; other tab → Home;
/// Home → "press back again to close"), so this stops those reports and
/// keeps telling Android that the app handles back.
class KeepBackInApp extends StatefulWidget {
  const KeepBackInApp({super.key, required this.child});

  final Widget child;

  @override
  State<KeepBackInApp> createState() => _KeepBackInAppState();
}

class _KeepBackInAppState extends State<KeepBackInApp> {
  @override
  void initState() {
    super.initState();
    SystemNavigator.setFrameworkHandlesBack(true);
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<NavigationNotification>(
      onNotification: (_) {
        SystemNavigator.setFrameworkHandlesBack(true);
        return true;
      },
      child: widget.child,
    );
  }
}
