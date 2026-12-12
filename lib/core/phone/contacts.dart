import 'package:flutter/foundation.dart';
import 'package:flutter_contacts/flutter_contacts.dart' as fc;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'phone_actions.dart';

/// A person from the phone's contacts. Contacts stay on the phone: AURIX
/// never sends them to an AI or anywhere else.
@immutable
class PhoneContact {
  const PhoneContact(this.name, this.numbers);

  final String name;
  final List<String> numbers;
}

/// What happened when AURIX looked someone up.
enum ContactLookup { found, many, none, noPermission, noNumber }

abstract interface class ContactBook {
  /// Asks for permission to read contacts (once). True when allowed.
  Future<bool> requestPermission();

  /// Contacts whose name contains [name].
  Future<List<PhoneContact>> search(String name);
}

class DeviceContactBook implements ContactBook {
  @override
  Future<bool> requestPermission() async {
    try {
      if (await fc.FlutterContacts.permissions.has(fc.PermissionType.read)) {
        return true;
      }
      final s =
          await fc.FlutterContacts.permissions.request(fc.PermissionType.read);
      return s == fc.PermissionStatus.granted ||
          s == fc.PermissionStatus.limited;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<PhoneContact>> search(String name) async {
    try {
      final list = await fc.FlutterContacts.getAll(
        properties: {fc.ContactProperty.name, fc.ContactProperty.phone},
        filter: fc.ContactFilter.name(name),
        limit: 20,
      );
      return [
        for (final c in list)
          PhoneContact(
            (c.displayName ?? '').trim(),
            [for (final p in c.phones) p.number],
          ),
      ];
    } catch (_) {
      return const [];
    }
  }
}

final contactBookProvider = Provider<ContactBook>((ref) => DeviceContactBook());

/// A call or message to someone named, not a number: "call Papa",
/// "Mummy ko call karo", "sms Rahul: reaching", "whatsapp Bittu bhaiya: …".
@immutable
class ContactRequest {
  const ContactRequest(this.kind, this.name, [this.text = '']);

  final PhoneKind kind;
  final String name;
  final String text;
}

final _name = r"([\p{L}][\p{L}\p{M}.' ]{0,40}?)";

ContactRequest? parseContactRequest(String message) {
  final t = message.trim().replaceAll(RegExp(r'[.!?।]+$'), '');
  RegExpMatch? m;
  m = RegExp('^(?:please\\s+)?(?:call|dial|phone)\\s+$_name\$',
          caseSensitive: false, unicode: true)
      .firstMatch(t);
  m ??= RegExp(
          '^$_name\\s+(?:ko|pe|par)\\s+(?:call|phone)\\s+(?:karo|kar\\s+do|lagao|milao)\$',
          caseSensitive: false,
          unicode: true)
      .firstMatch(t);
  if (m != null) {
    final n = _cleanName(m.group(1)!);
    if (n != null) return ContactRequest(PhoneKind.call, n);
  }
  m = RegExp('^(?:sms|text|message)\\s+$_name\\s*[:,-]\\s*(.+)\$',
          caseSensitive: false, unicode: true, dotAll: true)
      .firstMatch(t);
  if (m != null) {
    final n = _cleanName(m.group(1)!);
    if (n != null) return ContactRequest(PhoneKind.sms, n, m.group(2)!.trim());
  }
  m = RegExp(
          '^whats\\s?app(?:\\s+(?:karo|bhejo|message|msg))?\\s+(?:to\\s+)?$_name\\s*[:,-]\\s*(.+)\$',
          caseSensitive: false,
          unicode: true,
          dotAll: true)
      .firstMatch(t);
  if (m != null) {
    final n = _cleanName(m.group(1)!);
    if (n != null) {
      return ContactRequest(PhoneKind.whatsapp, n, m.group(2)!.trim());
    }
  }
  return null;
}

const _notNames = {'me', 'mujhe', 'karo', 'him', 'her', 'them', 'back'};

String? _cleanName(String raw) {
  final n = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (n.isEmpty || n.length > 40 || _notNames.contains(n.toLowerCase())) {
    return null;
  }
  return n;
}

/// Picks the contact for [name]: an exact name wins; otherwise one match.
(ContactLookup, List<PhoneContact>) pickContact(
    String name, List<PhoneContact> found) {
  final withNumbers = found.where((c) => c.numbers.isNotEmpty).toList();
  if (found.isEmpty) return (ContactLookup.none, const []);
  if (withNumbers.isEmpty) return (ContactLookup.noNumber, found);
  final exact = withNumbers
      .where((c) => c.name.toLowerCase() == name.toLowerCase())
      .toList();
  if (exact.length == 1) return (ContactLookup.found, exact);
  if (withNumbers.length == 1) return (ContactLookup.found, withNumbers);
  return (ContactLookup.many, withNumbers.take(5).toList());
}

/// Looks the person up and turns the request into a phone action.
Future<(ContactLookup, PhoneAction?, List<PhoneContact>)> resolveContact(
  ContactBook book,
  ContactRequest request,
) async {
  if (!await book.requestPermission()) {
    return (ContactLookup.noPermission, null, const <PhoneContact>[]);
  }
  final (result, people) =
      pickContact(request.name, await book.search(request.name));
  if (result != ContactLookup.found) return (result, null, people);
  final person = people.single;
  final number = cleanNumber(person.numbers.first) ??
      person.numbers.first.replaceAll(RegExp(r'[^\d+]'), '');
  return (
    ContactLookup.found,
    PhoneAction(request.kind, to: number, text: request.text, who: person.name),
    people,
  );
}
