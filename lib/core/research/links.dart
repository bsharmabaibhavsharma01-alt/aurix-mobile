import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../safety/safety.dart';
import '../safety/safety_ui.dart';

/// Opens a web page in the phone's browser. Tests use a fake.
abstract interface class LinkOpener {
  Future<bool> open(Uri url);
}

class DeviceLinkOpener implements LinkOpener {
  @override
  Future<bool> open(Uri url) async {
    try {
      return await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}

final linkOpenerProvider = Provider<LinkOpener>((ref) => DeviceLinkOpener());

/// Opens [url] after the "Open web links" safety check (it asks first by
/// default and shows the site). Only https links are opened.
Future<void> openLinkSafely(
  BuildContext context,
  WidgetRef ref,
  String url, {
  String title = '',
}) async {
  final uri = Uri.tryParse(url);
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
    messenger?.showSnackBar(
      const SnackBar(content: Text('AURIX only opens secure (https) links.')),
    );
    return;
  }
  final ok = await gateAction(
    context,
    ref,
    ActionKind.openLink,
    title: 'Open this page?',
    detail: '${title.isEmpty ? '' : '$title\n'}${uri.host}',
    confirmLabel: 'Open',
    danger: false,
  );
  if (!ok) return;
  final opened = await ref.read(linkOpenerProvider).open(uri);
  if (!opened) {
    messenger?.showSnackBar(
      const SnackBar(content: Text('No browser could open this link.')),
    );
  }
}
