import 'ai_card_extractor.dart';
import 'card_model.dart';
import 'card_parser.dart';

class CardScanService {
  final AiCardExtractor extractor;

  const CardScanService(this.extractor);

  Future<({CardModel card, String status})> parse(
    String text, {
    bool allowCloud = false,
  }) async {
    if (!AiCardExtractor.enabled || !allowCloud) {
      return (card: CardParser.parse(text), status: 'Local scan · On device');
    }

    final AiCardExtraction result;
    try {
      result = await extractor.extractFromText(text);
    } catch (error) {
      return (
        card: CardParser.parse(text),
        status: 'Local scan · ${AiCardExtractor.failureReason(error)}',
      );
    }
    if (result.people.isEmpty) {
      return (
        card: CardParser.parse(text),
        status: 'Local scan · Gemini returned no people',
      );
    }
    return (
      card: CardParser.parse(
        text,
        suggestions: result.people.map(
          (person) => CardPerson(
            name: person.name,
            phone: person.phone,
            designation: person.designation,
            email: person.email,
          ),
        ),
        companyHint: result.company,
        websiteHint: result.website,
        addressHint: result.address,
      ),
      status: 'Gemini responded · ${result.people.length} detected',
    );
  }
}
