// Run with flutter run --dart-define=ENABLE_GEMINI=true -t test/gemini_live.dart on a test emulator.
// Uses the normal Firebase and App Check initialization. No local parser.
import 'package:business_card_scanner/main.dart' as app;
import 'package:business_card_scanner/features/scanner/ai_card_extractor.dart';
import 'package:flutter/foundation.dart';

Future<void> main() async {
  if (!AiCardExtractor.enabled) {
    debugPrint('BCS_GEMINI_CHECK: DISABLED');
    return;
  }
  try {
    await app.main();
    final ok = await AiCardExtractor().verify();
    debugPrint('BCS_GEMINI_CHECK: ${ok ? "PASS" : "SAMPLE_MISMATCH"}');
  } catch (error) {
    debugPrint('BCS_GEMINI_CHECK: ${AiCardExtractor.failureReason(error)}');
  }
}
