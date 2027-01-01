import 'package:business_card_scanner/features/scanner/card_parser.dart';
import 'package:business_card_scanner/features/scanner/review_screen.dart';
import 'package:business_card_scanner/shared/widgets/country_phone_field.dart';
import 'package:business_card_scanner/features/contacts/contact_model.dart';
import 'package:business_card_scanner/features/contacts/contact_service.dart';
import 'package:flutter_contacts/flutter_contacts.dart' as fc;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const sample = '''Mira R. Shah
CEO & Founder
97555 44001
78277 17002
25-B, Vaibhav Nagar, Kanadiya Road,
Near Sharma Sweets, Indore - 452016
0731 - 4039003
mira@example.com
Lic. No. 11417690000002
Reg No. 21422850004527
ISO
Example Organics''';

void main() {
  test(
    'two mobile numbers and a work landline, ignoring registration data',
    () {
      final card = CardParser.parse(sample);
      expect(card.people.single.name, 'Mira R. Shah');
      expect(card.phone, '97555 44001');
      expect(card.phoneOptions, ['97555 44001', '78277 17002']);
      expect(card.alternatePhone, '78277 17002');
      expect(card.landline, '0731 - 4039003');
      expect(card.address, endsWith('452016'));
    },
  );

  test('split lines and two mobile numbers on one OCR line', () {
    for (final line in [
      '97555 44001 78277 17002',
      '9755544001 / 7827717002',
      '97555\n44001\n78277\n17002',
    ]) {
      final card = CardParser.parse(
        'Mira Shah, CEO\n$line\nLandline: 07314039003',
      );
      expect(card.phoneOptions, hasLength(2));
      expect(card.alternatePhone.replaceAll(' ', ''), '7827717002');
      expect(card.landline, '07314039003');
    }
  });

  test('do not assign a second person’s mobile as an alternate', () {
    final card = CardParser.parse(
      'Mira Shah, CEO\n9755544001\nArun Roy, Director\n7827717002\n0731-4039003',
    );
    expect(card.people.map((p) => p.phone), ['9755544001', '7827717002']);
    expect(card.alternatePhone, isEmpty);
    expect(card.landline, '0731-4039003');
  });

  test('landline alone is not a mobile and +91 duplicates collapse', () {
    final card = CardParser.parse('Mira Shah, CEO\n0731 - 4039003');
    expect(card.phone, isEmpty);
    expect(card.landline, '0731 - 4039003');
    final same = CardParser.parse(
      'Mira Shah, CEO\n9755544001\n+91 97555 44001',
    );
    expect(same.phoneOptions, hasLength(1));
    expect(same.alternatePhone, isEmpty);
  });

  const entry = ContactModel(
    userId: 'one',
    name: 'Mira Shah',
    phone: '+919755544001',
    alternatePhone: '+917827717002',
    landline: '07314039003',
    createdAt: 'a',
    updatedAt: 'b',
  );
  test('fields survive SQLite map round trip and pre-v6 data', () {
    final row = entry.toMap();
    final saved = ContactModel.fromMap(row);
    expect(saved.alternatePhone, entry.alternatePhone);
    expect(saved.landline, entry.landline);
    expect(saved.hasSecondaryPerson, isFalse);
    row
      ..remove('alternatePhone')
      ..remove('landline');
    expect(ContactModel.fromMap(row).landline, isEmpty);
  });

  test(
    'match by second mobile and swap priority without duplicating numbers',
    () {
      final service = ContactService();
      final fresh = entry.copyWith(
        phone: entry.alternatePhone,
        alternatePhone: '',
        landline: '',
      );
      expect(service.matchDuplicates(fresh, [entry], []), hasLength(1));
      final merged = service.merged(entry, fresh);
      expect(merged.alternatePhone, entry.phone);
      expect(merged.landline, entry.landline);
      final device = service.withDetails(
        service.withDetails(const fc.Contact(), entry),
        merged,
      );
      expect(device.phones, hasLength(3));
      expect(
        device.phones.singleWhere((p) => p.isPrimary == true).number,
        entry.alternatePhone,
      );
      expect(
        device.phones
            .singleWhere((p) => p.label.label == fc.PhoneLabel.work)
            .number,
        entry.landline,
      );
    },
  );

  testWidgets(
    'selecting mobile 2 swaps the editable fields and preserves landline',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ReviewScreen(
            card: CardParser.parse(sample),
            imagePath: 'missing.jpg',
          ),
        ),
      );
      await tester.pumpAndSettle();
      final menu = find.text('Choose primary mobile');
      await tester.ensureVisible(menu);
      await tester.pumpAndSettle();
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<String>, '+917827717002'),
      );
      await tester.pumpAndSettle();
      String value(String label) => tester
          .widgetList<TextField>(find.byType(TextField))
          .singleWhere((f) => f.decoration?.labelText == label)
          .controller!
          .text;
      expect(value('Primary mobile'), '78277 17002');
      expect(value('Second mobile'), '97555 44001');
      expect(value('Landline (with area code)'), '0731 - 4039003');
    },
  );

  test('calling codes load from international and 00 forms without duplicating prefixes', () {
    for (final entry in {
      '+44 7700 900111': '+447700900111',
      '00971 50 123 4567': '+971501234567',
      '+39 06 1234567': '+39061234567',
      '+1 202 555 0136': '+12025550136',
      '+354 555 0123': '+3545550123',
      '0731 - 4039003': '+917314039003',
    }.entries) {
      final n = DialNumber(entry.key);
      expect(n.international, entry.value);
      expect(n.edited, entry.key);
      expect(n.text.contains('+'), isFalse);
      n.dispose();
    }
    expect(
      CardParser.parse('Mira Shah, CEO\n+3545550123').phone,
      '+3545550123',
    );
    final service = ContactService();
    expect(
      service.normalizePhone('0044 7700 900111'),
      service.normalizePhone('+447700900111'),
    );
    expect(
      service.normalizePhone('+65 81234567'),
      isNot(service.normalizePhone('6581234567')),
    );
  });

  testWidgets(
    'all three phone fields have independent searchable country selectors',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ReviewScreen(
            card: CardParser.parse(sample),
            imagePath: 'missing.jpg',
          ),
        ),
      );
      await tester.pumpAndSettle();
      DialNumber number(String label) =>
          tester
                  .widgetList<TextField>(find.byType(TextField))
                  .singleWhere((f) => f.decoration?.labelText == label)
                  .controller!
              as DialNumber;
      Future<void> choose(String label, String search, String name) async {
        final button = find.byKey(ValueKey('country-$label'));
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
        final field = find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              w.decoration?.hintText == 'Search country or dial code',
        );
        await tester.enterText(field, search);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ListTile, name).first);
        await tester.pumpAndSettle();
      }

      await choose('Second mobile', '+44', 'United Kingdom');
      expect(number('Primary mobile').prefix, '+91');
      expect(number('Second mobile').international, '+447827717002');
      await choose('Primary mobile', 'United States', 'United States');
      await choose('Landline (with area code)', 'Australia', 'Australia');
      expect(number('Primary mobile').international, '+19755544001');
      expect(
        number('Landline (with area code)').international,
        '+617314039003',
      );
      final menu = find.text('Choose primary mobile');
      await tester.ensureVisible(menu);
      await tester.pumpAndSettle();
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<String>, '+447827717002'),
      );
      await tester.pumpAndSettle();
      expect(number('Primary mobile').prefix, '+44');
      expect(number('Second mobile').prefix, '+1');
      expect(number('Landline (with area code)').prefix, '+61');
    },
  );
}
