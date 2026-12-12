import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../research/links.dart';
import '../safety/safety.dart';
import '../safety/safety_ui.dart';

/// Things AURIX can start in another phone app. AURIX only opens the app
/// with everything filled in; the user presses Call or Send there.
enum PhoneKind { call, sms, whatsapp, email, maps }

@immutable
class PhoneAction {
  const PhoneAction(this.kind,
      {this.to = '', this.text = '', this.subject = '', this.who = ''});

  final PhoneKind kind;

  /// The contact's name, when the number came from the phone's contacts.
  final String who;

  /// Phone number, email address or place.
  final String to;
  final String text;
  final String subject;

  ActionKind get safety => switch (kind) {
        PhoneKind.call => ActionKind.makeCall,
        PhoneKind.sms ||
        PhoneKind.whatsapp ||
        PhoneKind.email =>
          ActionKind.sendMessage,
        PhoneKind.maps => ActionKind.openLink,
      };

  String get _whom => who.isEmpty ? to : '$who ($to)';

  String get label => switch (kind) {
        PhoneKind.call => 'Call $_whom',
        PhoneKind.sms => 'Text $_whom',
        PhoneKind.whatsapp => to.isEmpty ? 'WhatsApp' : 'WhatsApp $_whom',
        PhoneKind.email => 'Email $to',
        PhoneKind.maps => 'Maps: $to',
      };

  /// The address that opens the right app.
  Uri get uri => switch (kind) {
        PhoneKind.call => Uri(scheme: 'tel', path: to),
        PhoneKind.sms => Uri(
            scheme: 'sms',
            path: to,
            query: text.isEmpty ? null : 'body=${Uri.encodeComponent(text)}',
          ),
        PhoneKind.whatsapp => Uri.https(
            'wa.me',
            '/${to.replaceAll(RegExp(r'[^0-9]'), '')}',
            {if (text.isNotEmpty) 'text': text},
          ),
        PhoneKind.email => Uri(
            scheme: 'mailto',
            path: to,
            query: [
              if (subject.isNotEmpty) 'subject=${Uri.encodeComponent(subject)}',
              if (text.isNotEmpty) 'body=${Uri.encodeComponent(text)}',
            ].join('&'),
          ),
        PhoneKind.maps => Uri.https(
            'www.google.com',
            '/maps/search/',
            {'api': '1', 'query': to},
          ),
      };
}

/// A phone number as typed: 10 Indian digits, or +country code. Spaces and
/// dashes are removed. Returns null when it is not a number.
String? cleanNumber(String raw) {
  final t = raw.trim().replaceAll(RegExp(r'[\s\-().]'), '');
  if (RegExp(r'^\+\d{8,15}$').hasMatch(t)) return t;
  if (RegExp(r'^0?\d{10}$').hasMatch(t))
    return t.startsWith('0') ? t.substring(1) : t;
  if (RegExp(r'^\d{3,8}$').hasMatch(t)) return t; // 100, 112, 1098…
  return null;
}

final _emailRe = RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$');

/// Reads "call 98765 43210", "sms 9876543210 kal milte hain",
/// "whatsapp karo: reaching in 10 min", "email a@b.com about leave: …",
/// "navigate to India Gate", "maps pe Connaught Place dikhao".
PhoneAction? parsePhoneAction(String message) {
  final text = message.trim();
  RegExpMatch? m;

  m = RegExp(r'^(?:please\s+)?(?:call|dial|phone)\s+([+\d][\d\s\-()]{2,18})$',
          caseSensitive: false)
      .firstMatch(text);
  m ??= RegExp(
          r'^([+\d][\d\s\-()]{2,18})\s+(?:pe|par|ko)\s+call\s+(?:karo|kar\s+do|lagao|milao)$',
          caseSensitive: false)
      .firstMatch(text);
  if (m != null) {
    final n = cleanNumber(m.group(1)!);
    if (n != null) return PhoneAction(PhoneKind.call, to: n);
  }

  m = RegExp(r'^(?:sms|text|message)\s+([+\d][\d\s\-]{7,18}?)\s*[:,-]?\s+(.+)$',
          caseSensitive: false, dotAll: true)
      .firstMatch(text);
  if (m != null) {
    final n = cleanNumber(m.group(1)!);
    if (n != null)
      return PhoneAction(PhoneKind.sms, to: n, text: m.group(2)!.trim());
  }

  m = RegExp(
          r'^whats\s?app(?:\s+(?:karo|kar\s+do|message|msg|bhejo))?(?:\s+(?:to\s+)?([+\d][\d\s\-]{7,18}?))?\s*[:,-]\s*(.+)$',
          caseSensitive: false,
          dotAll: true)
      .firstMatch(text);
  if (m != null) {
    final n = m.group(1) == null ? '' : (cleanNumber(m.group(1)!) ?? '');
    return PhoneAction(PhoneKind.whatsapp, to: n, text: m.group(2)!.trim());
  }

  m = RegExp(
          r'^(?:email|mail)\s+(\S+@\S+)(?:\s+(?:about|subject)\s+([^:]+))?\s*[:,-]?\s*(.*)$',
          caseSensitive: false,
          dotAll: true)
      .firstMatch(text);
  if (m != null && _emailRe.hasMatch(m.group(1)!)) {
    return PhoneAction(
      PhoneKind.email,
      to: m.group(1)!,
      subject: m.group(2)?.trim() ?? '',
      text: m.group(3)?.trim() ?? '',
    );
  }

  m = RegExp(r'^(?:navigate|directions|take\s+me|route)\s+(?:to\s+)?(.+)$',
          caseSensitive: false)
      .firstMatch(text);
  m ??= RegExp(r'^(?:show\s+)?(.+?)\s+on\s+(?:the\s+)?maps?$',
          caseSensitive: false)
      .firstMatch(text);
  m ??= RegExp(
          r'^(?:maps?\s+(?:pe|par|me|mein)\s+)(.+?)(?:\s+dikhao|\s+kholo)?$',
          caseSensitive: false)
      .firstMatch(text);
  m ??= RegExp(r'^(.+?)\s+ka\s+rasta(?:\s+(?:batao|dikhao))?$',
          caseSensitive: false)
      .firstMatch(text);
  if (m != null) {
    final place = m.group(1)!.trim();
    if (place.length >= 3) return PhoneAction(PhoneKind.maps, to: place);
  }
  return null;
}

/// Opens the other app after the safety check, which shows exactly what
/// will be filled in. Returns true when the app opened.
Future<bool> runPhoneAction(
  BuildContext context,
  WidgetRef ref,
  PhoneAction action,
) async {
  final detail = [
    action.label,
    if (action.subject.isNotEmpty) 'Subject: ${action.subject}',
    if (action.text.isNotEmpty) '"${action.text}"',
    switch (action.kind) {
      PhoneKind.call => 'Your phone app opens; you press Call.',
      PhoneKind.maps => 'Google Maps opens.',
      _ => 'The app opens with this filled in; you press Send.',
    },
  ].join('\n');
  final ok = await gateAction(
    context,
    ref,
    action.safety,
    title: 'Open ${switch (action.kind) {
      PhoneKind.call => 'the phone app',
      PhoneKind.sms => 'Messages',
      PhoneKind.whatsapp => 'WhatsApp',
      PhoneKind.email => 'your email app',
      PhoneKind.maps => 'Maps',
    }}?',
    detail: detail,
    confirmLabel: 'Open',
    danger: false,
  );
  if (!ok) return false;
  return ref.read(linkOpenerProvider).open(action.uri);
}

/// Shares text with another app through the phone's share sheet.
abstract interface class TextSharer {
  Future<void> share(String text, {String? subject});

  /// Shares a file, such as a backup, so it can be saved or sent.
  Future<void> shareFile(String name, Uint8List bytes, {String? subject});
}

class DeviceTextSharer implements TextSharer {
  @override
  Future<void> share(String text, {String? subject}) =>
      SharePlus.instance.share(ShareParams(text: text, subject: subject));

  @override
  Future<void> shareFile(String name, Uint8List bytes, {String? subject}) =>
      SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(bytes, name: name, mimeType: 'application/json')],
        fileNameOverrides: [name],
        subject: subject,
      ));
}

final textSharerProvider = Provider<TextSharer>((ref) => DeviceTextSharer());

/// Shares after the "Share your data" check (the user then picks the app
/// in the share sheet).
Future<void> shareSafely(
  BuildContext context,
  WidgetRef ref,
  String text, {
  String? subject,
}) async {
  final d = await ref.read(safetyProvider.notifier).check(
        ActionKind.shareData,
        detail: text.length > 80 ? '${text.substring(0, 80)}…' : text,
        ask: (_, __) async => true,
      );
  if (!passed(d)) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
            content: Text('Sharing is blocked in Settings → Safety.')),
      );
    }
    return;
  }
  await ref.read(textSharerProvider).share(text, subject: subject);
}

/// Shares a file after the same "Share your data" check.
Future<void> shareFileSafely(
  BuildContext context,
  WidgetRef ref,
  String name,
  Uint8List bytes, {
  String? subject,
}) async {
  final d = await ref.read(safetyProvider.notifier).check(
        ActionKind.shareData,
        detail: name,
        ask: (_, __) async => true,
      );
  if (!passed(d)) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
            content: Text('Sharing is blocked in Settings → Safety.')),
      );
    }
    return;
  }
  await ref.read(textSharerProvider).shareFile(name, bytes, subject: subject);
}

/// A phone action waiting for the user's tap in Chat.
final phoneOfferProvider = NotifierProvider<PhoneOfferController, PhoneAction?>(
    PhoneOfferController.new);

class PhoneOfferController extends Notifier<PhoneAction?> {
  @override
  PhoneAction? build() => null;

  void offer(PhoneAction? action) => state = action;

  void dismiss() => state = null;
}
