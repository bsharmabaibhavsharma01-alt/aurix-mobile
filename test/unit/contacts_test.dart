import 'package:aurix/core/phone/contacts.dart';
import 'package:aurix/core/phone/phone_actions.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_contacts.dart';

void main() {
  test('Reads calls and messages to a named person', () {
    var r = parseContactRequest('call Papa')!;
    expect((r.kind, r.name), (PhoneKind.call, 'Papa'));
    r = parseContactRequest('Bittu bhaiya ko call karo.')!;
    expect((r.kind, r.name), (PhoneKind.call, 'Bittu bhaiya'));
    r = parseContactRequest('sms Mummy: dinner ready')!;
    expect((r.kind, r.name, r.text), (PhoneKind.sms, 'Mummy', 'dinner ready'));
    r = parseContactRequest('whatsapp karo Rahul - reaching in 10 min')!;
    expect((r.kind, r.name, r.text),
        (PhoneKind.whatsapp, 'Rahul', 'reaching in 10 min'));
    r = parseContactRequest('call पापा')!;
    expect(r.name, 'पापा');
    expect(parseContactRequest('call 98765 43210'), isNull,
        reason: 'numbers are handled by phone actions');
    expect(parseContactRequest('call me'), isNull);
    expect(parseContactRequest('what is a phone call'), isNull);
    expect(parseContactRequest('call mom tomorrow at 5'), isNull);
  });

  test('Picks one contact, or says why not', () {
    const a = PhoneContact('Papa', ['+91 98765 43210']);
    const b = PhoneContact('Papa Office', ['011 2345 6789']);
    const c = PhoneContact('Pappu', []);
    expect(pickContact('Papa', [a, b]).$1, ContactLookup.found);
    expect(pickContact('Papa', [a, b]).$2.single, a);
    expect(pickContact('Pap', [a, b]).$1, ContactLookup.many);
    expect(pickContact('Pappu', [c]).$1, ContactLookup.noNumber);
    expect(pickContact('Zed', []).$1, ContactLookup.none);
    expect(pickContact('Office', [b]).$2.single, b);
  });

  test('Turns a named request into a filled-in phone action', () async {
    final book = FakeContactBook(const [
      PhoneContact('Mummy', ['098765 43210']),
    ]);
    final (result, action, _) = await resolveContact(
        book, const ContactRequest(PhoneKind.sms, 'mummy', 'Coming home'));
    expect(result, ContactLookup.found);
    expect(action!.to, '9876543210');
    expect(action.label, 'Text Mummy (9876543210)');
    expect(action.uri.toString(), 'sms:9876543210?body=Coming%20home');

    book.allowed = false;
    final denied = await resolveContact(
        book, const ContactRequest(PhoneKind.call, 'Mummy'));
    expect(denied.$1, ContactLookup.noPermission);
    expect(denied.$2, isNull);
  });
}
