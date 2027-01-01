import 'package:business_card_scanner/features/scanner/card_parser.dart';
import 'package:business_card_scanner/features/scanner/card_model.dart';
import 'package:business_card_scanner/features/contacts/contact_model.dart';
import 'package:business_card_scanner/features/contacts/contact_service.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const names =
      'Mira Shah, CEO\n+91 9876543210\nArun Roy, Director\n+91 9123456789\n';
  test('reversed emails and misleading AI hints', () {
    final card = CardParser.parse(
      '${names}arun.roy@example.com\nMira.Shah@example.com\ninfo@example.com',
      suggestions: const [
        CardPerson(name: 'Mira Shah', email: 'arun.roy@example.com'),
      ],
    );
    expect(card.people.map((p) => p.email), [
      'Mira.Shah@example.com',
      'arun.roy@example.com',
    ]);
    expect(card.emailOptions, hasLength(3));
  });
  test('separate blocks, email before phone', () {
    final card = CardParser.parse(
      'Mira Shah\nEmail: ms23@example.com\n9876543210\nArun Roy\nar24@example.com',
    );
    expect(card.people.map((p) => p.email), [
      'ms23@example.com',
      'ar24@example.com',
    ]);
    expect(card.people.first.phone, '9876543210');
  });
  test('shared and invented emails not auto-assigned', () {
    final card = CardParser.parse(
      '${names}info@example.com\nbad@info@example.com',
      suggestions: const [
        CardPerson(name: 'Arun Roy', email: 'new@example.com'),
      ],
    );
    expect(card.people.map((p) => p.email), ['', '']);
    expect(card.emailOptions, ['info@example.com']);
  });
  test('ambiguous aliases need a choice, grounded AI resolves them', () {
    const raw = '${names}x1@example.com\nx2@example.com';
    expect(CardParser.parse(raw).people.map((p) => p.email), ['', '']);
    final card = CardParser.parse(
      raw,
      suggestions: const [
        CardPerson(name: 'Arun Roy', email: 'x1@example.com'),
        CardPerson(name: 'Mira Shah', email: 'x2@example.com'),
      ],
    );
    expect(card.people.map((p) => p.email), [
      'x2@example.com',
      'x1@example.com',
    ]);
  });
  test('single contact keeps sole company email', () {
    expect(
      CardParser.parse('Mira Shah, CEO\ninfo@example.com').people.single.email,
      'info@example.com',
    );
  });
  final service = ContactService();
  const old = ContactModel(
    userId: 'me',
    id: 12,
    deviceContactId: '5',
    name: 'Mira Shah',
    phone: '9876543210',
    email: 'old@example.com',
    notes: 'Important',
    company: 'My Co',
    isFavourite: true,
    createdAt: 'then',
    updatedAt: 'then',
  );
  const scan = ContactModel(
    userId: 'me',
    name: 'Mira Shah',
    phone: '+91 98765 43210',
    email: 'new@example.com',
    createdAt: 'now',
    updatedAt: 'now',
  );
  final phone = Contact(
    id: '5',
    phones: [Phone(number: '9876543210')],
    emails: [Email(address: 'old@example.com')],
  );
  test('one linked local and phone match, unrelated users excluded', () {
    final matches = service.matchDuplicates(
      scan,
      [
        old,
        ContactModel.fromMap({...old.toMap(), 'userId': 'other'}),
      ],
      [phone],
    );
    expect(matches.single.id, 12);
    expect(matches.single.deviceContactId, '5');
    expect(service.matchDuplicates(scan, [], [phone]).single.id, isNull);
    expect(
      service.matchDuplicates(scan, [old], []).single.deviceContactId,
      isEmpty,
    );
  });
  test('preserve saved fields and previous email', () {
    final merged = service.merged(old, scan);
    expect(merged.id, 12);
    expect(merged.company, 'My Co');
    expect(merged.notes, 'Important\nPrevious email: old@example.com');
    expect(merged.isFavourite, isTrue);
    expect(merged.createdAt, 'then');
    expect(merged.email, 'new@example.com');
    expect(service.merged(merged, scan).notes, merged.notes);
  });
  test('device appends new addresses once', () {
    final updated = service.withDetails(service.withDetails(phone, scan), scan);
    expect(updated.phones, hasLength(1));
    expect(updated.emails.map((e) => e.address), [
      'old@example.com',
      'new@example.com',
    ]);
  });
  test('shared email offers separate matches', () {
    final different = old.copyWith(
      id: 13,
      name: 'Other Person',
      phone: '9123456789',
      deviceContactId: '8',
    );
    expect(
      service.matchDuplicates(
        scan.copyWith(email: 'OLD@example.com'),
        [old, different],
        [phone],
      ),
      hasLength(2),
    );
  });
}
