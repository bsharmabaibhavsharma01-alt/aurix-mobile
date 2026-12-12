import 'package:aurix/core/phone/contacts.dart';

/// A pretend address book.
class FakeContactBook implements ContactBook {
  FakeContactBook([this.people = const [], this.allowed = true]);

  final List<PhoneContact> people;
  bool allowed;
  int asks = 0;

  @override
  Future<bool> requestPermission() async {
    asks++;
    return allowed;
  }

  @override
  Future<List<PhoneContact>> search(String name) async => [
        for (final p in people)
          if (p.name.toLowerCase().contains(name.toLowerCase())) p,
      ];
}
