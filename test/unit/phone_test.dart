import 'package:aurix/core/phone/phone_actions.dart';
import 'package:aurix/core/safety/safety.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Numbers are cleaned; junk is not a number', () {
    expect(cleanNumber('98765 43210'), '9876543210');
    expect(cleanNumber('098765-43210'), '9876543210');
    expect(cleanNumber('+91 98765 43210'), '+919876543210');
    expect(cleanNumber('112'), '112');
    expect(cleanNumber('Mom'), isNull);
  });

  test('Calls, texts, WhatsApp, email and maps from chat', () {
    var a = parsePhoneAction('call 98765 43210')!;
    expect(a.kind, PhoneKind.call);
    expect(a.uri.toString(), 'tel:9876543210');
    expect(a.safety, ActionKind.makeCall);

    a = parsePhoneAction('9876543210 pe call karo')!;
    expect(a.to, '9876543210');

    a = parsePhoneAction('sms 9876543210 kal milte hain')!;
    expect(a.kind, PhoneKind.sms);
    expect(a.text, 'kal milte hain');
    expect(a.uri.toString(), 'sms:9876543210?body=kal%20milte%20hain');

    a = parsePhoneAction('whatsapp karo: reaching in 10 min')!;
    expect(a.kind, PhoneKind.whatsapp);
    expect(a.uri.toString(), 'https://wa.me/?text=reaching+in+10+min');
    a = parsePhoneAction('whatsapp +91 98765 43210: hi')!;
    expect(a.uri.toString(), 'https://wa.me/919876543210?text=hi');

    a = parsePhoneAction('email teacher@school.in about leave: I am unwell')!;
    expect(a.kind, PhoneKind.email);
    expect(a.subject, 'leave');
    expect(a.uri.toString(),
        'mailto:teacher@school.in?subject=leave&body=I%20am%20unwell');
    expect(a.safety, ActionKind.sendMessage);

    a = parsePhoneAction('navigate to India Gate')!;
    expect(a.kind, PhoneKind.maps);
    expect(a.uri.toString(),
        'https://www.google.com/maps/search/?api=1&query=India+Gate');
    expect(parsePhoneAction('Connaught Place ka rasta batao')!.to,
        'Connaught Place');
    expect(parsePhoneAction('maps pe Lodhi Garden dikhao')!.to, 'Lodhi Garden');
  });

  test('Ordinary messages are not phone actions', () {
    for (final t in [
      'call me later',
      'How do I call a function in Python?',
      'email etiquette tips',
      'explain the route of digestion',
      'text me a joke',
    ]) {
      expect(parsePhoneAction(t), isNull, reason: t);
    }
  });
}
