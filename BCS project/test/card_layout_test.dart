import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:business_card_scanner/features/scanner/card_layout.dart';
import 'package:business_card_scanner/features/scanner/card_parser.dart';
import 'package:business_card_scanner/features/scanner/review_screen.dart';
import 'package:business_card_scanner/shared/widgets/country_phone_field.dart';
import 'package:material_ui/material_ui.dart'
    show MaterialApp, DropdownButtonFormField, CheckedPopupMenuItem;

CardFragment cell(String text, double x, double y, double w, [double h = 60]) =>
    (text: text, box: Rect.fromLTWH(x, y, w, h));

void main() {
  // Recreate the two-column layout with sample contact details.
  const company = 'NEXUS TECHNOLOGY GROUP';
  const address = '450 Lexington Avenue, New York, NY 10017';
  const site = 'www.nexustechgroup.com';
  final fragments = [
    cell(company, 643, 473, 1405),
    cell('ENTERPRISE SOLUTIONS', 967, 607, 756),
    cell('$address | $site', 471, 727, 1745),
    cell('DAVID STERLING', 212, 999, 779),
    cell('REBECCA CHEN', 1519, 999, 728),
    cell('Managing Director', 210, 1097, 525),
    cell('Chief Operating Officer', 1516, 1096, 652),
    cell('e.. +91 98123 45678', 213, 1222, 536),
    cell('+91 98123 45679', 1613, 1229, 445),
    cell('d.sterling@example.com', 303, 1318, 871),
    cell('r.chen@example.com', 1614, 1318, 783),
  ];
  test('side by side names, icon noise, shared address and website', () {
    final ordered = CardLayout.readingOrder(
      fragments.reversed.toList(),
      'unordered',
    );
    final result = CardParser.parse(ordered);
    expect(result.company, company);
    expect(result.website, site);
    expect(result.address, address);
    expect(result.people.map((p) => p.name), [
      'DAVID STERLING',
      'REBECCA CHEN',
    ]);
    expect(result.people.map((p) => p.designation), [
      'Managing Director',
      'Chief Operating Officer',
    ]);
    expect(result.people.map((p) => p.phone), [
      '+91 98123 45678',
      '+91 98123 45679',
    ]);
    expect(result.people.map((p) => p.email), [
      'd.sterling@example.com',
      'r.chen@example.com',
    ]);
    expect(result.phoneOptions, hasLength(2));
  });
  test('one name split into two OCR fragments still anchors the correct mobile column', () {
    final parts = [
      ...fragments.take(3),
      cell('DAVID', 212, 999, 294),
      cell('STERLING', 537, 998, 454),
      ...fragments.skip(4),
    ];
    final result = CardParser.parse(
      CardLayout.readingOrder(parts.reversed.toList(), 'unordered'),
    );
    expect(result.people.map((p) => p.phone), [
      '+91 98123 45678',
      '+91 98123 45679',
    ]);
  });
  test('split OCR rows spanning a gutter without breaking a name', () {
    final chunks = CardLayout.splitLine(
      cell('MIRA SHAH ARUN ROY', 10, 12, 525, 25),
      [
        cell('MIRA', 10, 12, 60, 25),
        cell('SHAH', 80, 12, 63, 25),
        cell('ARUN', 390, 12, 64, 25),
        cell('ROY', 464, 12, 51, 25),
      ],
    );
    expect(chunks.map((p) => p.text), ['MIRA SHAH', 'ARUN ROY']);
  });
  test('single column preserves ML Kit order and contact details', () {
    const text =
        'Raghuraj Singh,CEO\n+91 8982430900\nAparna Patel, ED\n+917007627739';
    expect(CardLayout.readingOrder([fragments.first], text), text);
    final result = CardParser.parse(text);
    expect(result.people.map((p) => p.phone), [
      '+91 8982430900',
      '+917007627739',
    ]);
  });
  test('US address and site without a separator', () {
    expect(CardParser.parse('$address $site').address, address);
  });
  test('country code, icon and phone read as separate lines', () {
    final card = CardParser.parse(
      'Mira Shah, CEO\n☎\n+91\n98123 45678\nArun Roy, Director\n+91 98123 45679',
    );
    expect(card.people.map((p) => p.phone), [
      '+91 98123 45678',
      '+91 98123 45679',
    ]);
  });
  test('OCR reads the vertical rule as a capital I', () {
    expect(CardParser.parse('$address I $site').address, address);
  });
  test('do not invent a number for missing phone data', () {
    final result = CardParser.parse(
      'Mira Shah, CEO\nArun Roy, Director\n+91 9123456789',
    );
    expect(result.people.first.phone, isEmpty);
    expect(result.people.last.phone, '+91 9123456789');
    expect(result.phoneOptions.single, '+91 9123456789');
  });

  const grouped = '''DAVID STERLING
Managing Director
REBECCA CHEN
Chief Operating Officer
+91 98123 45678
+91 98123 45679
d.sterling@example.com
r.chen@example.com''';
  test('OCR lists both names and titles first, then both mobile numbers', () {
    final result = CardParser.parse(grouped);
    expect(result.people.map((p) => p.phone), [
      '+91 98123 45678',
      '+91 98123 45679',
    ]);
  });
  test('a split country code and two number fragments stay together', () {
    final result = CardParser.parse(
      'DAVID STERLING\nManaging Director\n+91 98123\n45678\nREBECCA CHEN\nChief Operating Officer\n+91 98123 45679',
    );
    expect(result.people.map((p) => p.phone), [
      '+91 98123 45678',
      '+91 98123 45679',
    ]);
  });
  testWidgets(
    'both people have a mobile on first view and a dropdown correction persists',
    (tester) async {
      final result = CardParser.parse(
        'DAVID STERLING\nManaging Director\nCall now\n+91 98123 45678\nd.sterling@example.com\nREBECCA CHEN\nChief Operating Officer\n+91 98123 45679\nr.chen@example.com',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: ReviewScreen(card: result, imagePath: 'preview.jpg'),
        ),
      );
      await tester.pumpAndSettle();
      DialNumber mobile() => tester
          .widgetList<CountryPhoneField>(find.byType(CountryPhoneField))
          .singleWhere((f) => f.label == 'Mobile number')
          .number;
      Future<void> select(String name) async {
        final dropdown = find.byType(DropdownButtonFormField<int>);
        await tester.ensureVisible(dropdown);
        await tester.pumpAndSettle();
        await tester.tap(dropdown);
        await tester.pumpAndSettle();
        await tester.tap(find.text(name).last);
        await tester.pumpAndSettle();
      }

      expect(mobile().text, '9812345678');
      expect(mobile().prefix, '+91');
      await select('REBECCA CHEN');
      expect(mobile().international, '+919812345679');
      await select('DAVID STERLING');
      final menu = find.text('Choose primary mobile');
      await tester.ensureVisible(menu);
      await tester.pumpAndSettle();
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<String>, '+91 98123 45679'),
      );
      await tester.pumpAndSettle();
      expect(mobile().international, '+919812345679');
      await select('REBECCA CHEN');
      await select('DAVID STERLING');
      expect(mobile().international, '+919812345679');
    },
  );
}
