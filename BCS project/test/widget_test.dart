import 'dart:async';

import 'package:business_card_scanner/features/scanner/ai_card_extractor.dart';
import 'package:business_card_scanner/features/scanner/card_scan_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeExtractor extends AiCardExtractor {
  int calls = 0;
  bool fail = false;

  @override
  Future<AiCardExtraction> extractFromText(String ocrText) async {
    calls++;
    if (fail) throw TimeoutException('offline');
    return const AiCardExtraction(people: [AiScannedPerson(name: 'Mira Shah')]);
  }
}

void main() {
  const text =
      'Mira Shah, CEO\n+91 9876543210\nArun Roy, Director\n+91 9123456789';
  late _FakeExtractor ai;
  late CardScanService scanner;
  setUp(() {
    ai = _FakeExtractor();
    scanner = CardScanService(ai);
  });

  test('default scan pairs both phones without a Firebase call', () async {
    final result = await scanner.parse(text);
    expect(ai.calls, 0);
    expect(result.status, 'Local scan · On device');
    expect(result.card.people.map((p) => p.phone), [
      '+91 9876543210',
      '+91 9123456789',
    ]);
  });

  if (!AiCardExtractor.enabled) {
    test('disabled build blocks direct access and accidental opt-in', () async {
      await scanner.parse(text, allowCloud: true);
      expect(ai.calls, 0);
      await expectLater(
        AiCardExtractor().extractFromText(text),
        throwsStateError,
      );
      await expectLater(AiCardExtractor().verify(), throwsStateError);
    });
  } else {
    test('permission applies only to one card', () async {
      final first = await scanner.parse(text, allowCloud: true);
      expect(first.status, contains('Gemini responded'));
      await scanner.parse(text);
      expect(ai.calls, 1);
    });
    test('timeout keeps both local contacts', () async {
      ai.fail = true;
      final result = await scanner.parse(text, allowCloud: true);
      expect(ai.calls, 1);
      expect(result.status, contains('Request timed out'));
      expect(result.card.people, hasLength(2));
    });
  }
}
