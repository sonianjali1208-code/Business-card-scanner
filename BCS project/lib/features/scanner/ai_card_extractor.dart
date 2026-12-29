import 'dart:convert';

import 'package:firebase_ai/firebase_ai.dart';

class AiScannedPerson {
  final String name;
  final String phone;
  final String designation;

  const AiScannedPerson({
    this.name = '',
    this.phone = '',
    this.designation = '',
  });
}

class AiCardExtraction {
  final List<AiScannedPerson> people;
  final String company;
  final String email;
  final String website;
  final String address;

  const AiCardExtraction({
    this.people = const [],
    this.company = '',
    this.email = '',
    this.website = '',
    this.address = '',
  });
}

class AiCardExtractor {
  final GenerativeModel _model = FirebaseAI.googleAI().generativeModel(
    model: 'gemini-3.5-flash-lite',
    generationConfig: GenerationConfig(
      responseMimeType: 'application/json',
      temperature: 0.1,
    ),
  );

  Future<AiCardExtraction> extractFromText(String ocrText) async {
    if (ocrText.trim().isEmpty) {
      throw const FormatException('No scanned text was provided.');
    }

    final prompt =
        '''
Extract business-card details from the OCR text below.

Return one JSON object only, using exactly these keys:
{
  "people": [
    {
      "name": "",
      "phone": "",
      "designation": ""
    }
  ],
  "company": "",
  "email": "",
  "website": "",
  "address": ""
}

Rules:
- Include every clearly identified person's name in the people array.
- Put that person's phone number and designation with their name only when the card makes the association clear.
- Do not invent or guess missing details. Use an empty string when a value is unclear or absent.
- Keep the spelling and phone digits from the scanned text.
- Do not put company names, slogans, or addresses in the people array.
- Do not add explanations or Markdown.

OCR text:
${jsonEncode(ocrText)}
''';

    final response = await _model.generateContent([Content.text(prompt)]);

    final responseText = response.text?.trim();
    if (responseText == null || responseText.isEmpty) {
      throw const FormatException('AI returned an empty response.');
    }

    final decoded = jsonDecode(responseText);
    if (decoded is! Map) {
      throw const FormatException('AI returned an invalid JSON object.');
    }

    final data = Map<String, dynamic>.from(decoded);
    final people = <AiScannedPerson>[];
    final peopleData = data['people'];

    if (peopleData is List) {
      for (final item in peopleData) {
        if (item is! Map) continue;

        final personData = Map<String, dynamic>.from(item);
        final person = AiScannedPerson(
          name: _stringValue(personData['name']),
          phone: _stringValue(personData['phone']),
          designation: _stringValue(personData['designation']),
        );

        if (person.name.isNotEmpty ||
            person.phone.isNotEmpty ||
            person.designation.isNotEmpty) {
          people.add(person);
        }
      }
    }

    return AiCardExtraction(
      people: people,
      company: _stringValue(data['company']),
      email: _stringValue(data['email']),
      website: _stringValue(data['website']),
      address: _stringValue(data['address']),
    );
  }

  String _stringValue(Object? value) {
    return value is String ? value.trim() : '';
  }
}
