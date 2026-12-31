import 'card_model.dart';

class CardParser {
  static final emailRegex = RegExp(r'[^\s@]+@[^\s@]+');
  // Phone detection
  static final RegExp phoneRegex = RegExp(r'\+?\d[\d ().-]{7,}\d');

  // Website detection
  static final RegExp websiteRegex = RegExp(
    r'\b(?:https?://|www\.)[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}(?:/[^\s]*)?',
    caseSensitive: false,
  );

  // Indian PIN code
  static final RegExp pinCodeRegex = RegExp(r'\b[1-9]\d{5}\b');

  // Job titles
  static final RegExp designationRegex = RegExp(
    r'\b(executive director|general manager|manager|director|founder|co-founder|ceo|ed(?=$|[,|)])|cto|cfo|coo|'
    r'developer|engineer|designer|consultant|executive|'
    r'president|owner|partner|head|officer|chairman|'
    r'chairperson|secretary|professor|architect|'
    r'advocate|accountant|analyst|specialist|'
    r'advisor|adviser|coordinator|supervisor|'
    r'principal|proprietor|administrator|'
    r'lead|recruiter|entrepreneur|doctor|'
    r'vice president|managing director)\b',
    caseSensitive: false,
  );

  // Company and organisation keywords
  static final RegExp companyRegex = RegExp(
    r'\b(pvt|ltd|limited|llp|inc|technologies|'
    r'solutions|enterprises|network|services|'
    r'corporation|studio|company|industries|'
    r'foundation|institute|university|college|'
    r'centre|center|group|agency|associates|'
    r'consultancy|systems|hospital|academy|'
    r'builders|developers|infotech|software|'
    r'innovations|international|partners|'
    r'traders|engineering|labs|bank)\b',
    caseSensitive: false,
  );

  // Address keywords
  static final RegExp addressRegex = RegExp(
    r'\b(address|floor|road|street|avenue|'
    r'lane|colony|nagar|vihar|sector|'
    r'scheme|plot|block|building|'
    r'apartment|apartments|flat|'
    r'near|opposite|behind|beside|'
    r'complex|tower|towers|'
    r'industrial area|premises|'
    r'house no|shop no|office no|'
    r'phase|district|taluka|'
    r'village|tehsil|marg|chowk|'
    r'main road|cross road|'
    r'palace|plaza|pin code|pincode)\b',
    caseSensitive: false,
  );

  // Common Indian locations
  static final RegExp locationRegex = RegExp(
    r'\b(indore|bhopal|mumbai|delhi|new delhi|'
    r'bangalore|bengaluru|pune|hyderabad|'
    r'chennai|kolkata|ahmedabad|surat|'
    r'jaipur|lucknow|noida|gurgaon|gurugram|'
    r'nagpur|ujjain|gwalior|jabalpur|'
    r'madhya pradesh|maharashtra|gujarat|'
    r'rajasthan|karnataka|uttar pradesh|'
    r'tamil nadu|telangana|haryana|india)\b',
    caseSensitive: false,
  );

  // Lines which are unlikely to be a person's name
  static final RegExp ignoredRegex = RegExp(
    r'\b(supported by|powered by|government|'
    r'mission|excellence|innovate|'
    r'ideate|incubate|startups|'
    r'innovation|quality|best|'
    r'since|established|certified|'
    r'contact us|follow us|'
    r'www|email|phone|mobile|'
    r'website|telephone|fax)\b',
    caseSensitive: false,
  );

  // OCR can mistake keyboard labels visible in a photo for card text.
  static final RegExp keyboardNoiseRegex = RegExp(
    r'\b(ctrl|control|shift|alt|enter|return|home|end|pgup|pgdn|page up|page down|backspace|delete|insert|escape|tab)\b',
    caseSensitive: false,
  );
  static final _legalCompany = RegExp(
    r'\b(?:pvt\.?|private|ltd\.?|limited|llp|inc\.?|llc)\s*$',
    caseSensitive: false,
  );
  static final _emailToken = RegExp(r'[a-zA-Z0-9._%+@-]*@[a-zA-Z0-9._%+@-]+');
  static final _validEmail = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  // Never salvage a plausible-looking suffix from an invalid printed address.
  static String invalidEmail(String text) {
    for (final match in _emailToken.allMatches(text)) {
      final token = match[0]!.replaceFirst(RegExp(r'\.+$'), '');
      if (!_validEmail.hasMatch(token)) return token;
    }
    return '';
  }

  static String _phone(String line) {
    final numbers = phoneRegex.allMatches(line).map((m) => m[0]!).where((n) {
      final length = n.replaceAll(RegExp(r'\D'), '').length;
      return length >= 10 && length <= 15;
    }).toList();
    return numbers.length == 1 ? numbers.single : '';
  }

  static String _key(String value) =>
      value.toLowerCase().replaceAll(RegExp(r"[\s.'-]"), '');

  static bool _possibleName(String value) =>
      !keyboardNoiseRegex.hasMatch(value) &&
      !ignoredRegex.hasMatch(value) &&
      !addressRegex.hasMatch(value) &&
      !companyRegex.hasMatch(value) &&
      !locationRegex.hasMatch(value) &&
      !designationRegex.hasMatch(value) &&
      !RegExp(
        r'^(?:in|www|follow|instagram|linkedin)\s',
        caseSensitive: false,
      ).hasMatch(value) &&
      RegExp(
        r"^[\p{L}][\p{L}.'’-]*(?:\s+[\p{L}][\p{L}.'’-]*){1,4}$",
        unicode: true,
      ).hasMatch(value);

  // Only take a number from the name line or the immediately following
  // phone line. Never distribute a list of numbers by global position.
  static List<CardPerson> _people(List<String> lines) {
    final found = <CardPerson>[];
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final inlinePhone = _phone(line);
      final header =
          (inlinePhone.isEmpty ? line : line.replaceFirst(inlinePhone, ''))
              .replaceFirst(
                RegExp(r'^(?:Mr|Mrs|Ms|Dr|Prof)\.?\s+', caseSensitive: false),
                '',
              )
              .replaceFirst(RegExp(r'[\s|:–—-]+$'), '')
              .trim();
      var name = header;
      var title = '';
      var next = i + 1;
      final separated = RegExp(r'^(.+?)\s*(?:[,|:–—]|\s-|\()\s*([^,|()]+)\)?$')
          .firstMatch(header);
      if (separated != null && designationRegex.hasMatch(separated[2]!)) {
        name = separated[1]!.trim();
        title = separated[2]!.trim();
      } else {
        final role = designationRegex.firstMatch(header);
        if (role != null && role.end == header.length && role.start > 0) {
          name = header.substring(0, role.start).trim();
          title = role[0]!;
        }
      }
      if (!_possibleName(name)) continue;
      if (title.isEmpty &&
          next < lines.length &&
          designationRegex.hasMatch(lines[next]) &&
          !RegExp(r'[\d@,|]').hasMatch(lines[next]) &&
          !keyboardNoiseRegex.hasMatch(lines[next]) &&
          lines[next].length <= 60) {
        title = lines[next++];
      }
      var number = inlinePhone;
      if (number.isEmpty && next < lines.length) {
        final candidate = lines[next];
        final phone = _phone(candidate);
        if (phone.isNotEmpty &&
            RegExp(
              r'^(?:(?:mob(?:ile)?|tel|phone|contact|cell|m|t)(?:\s*no)?)?[\s:.()|+-]*$',
              caseSensitive: false,
            ).hasMatch(candidate.replaceFirst(phone, '').trim())) {
          number = phone;
        }
      }
      if (title.isEmpty && number.isEmpty) continue;
      if (found.any((p) => _key(p.name) == _key(name) && p.phone == number)) {
        continue;
      }
      found.add(CardPerson(name: name, designation: title, phone: number));
    }
    return found;
  }

  static CardModel parse(
    String text, {
    Iterable<CardPerson> suggestions = const [],
    String companyHint = '',
    String websiteHint = '',
    String addressHint = '',
  }) {
    final lines = text
        .split('\n')
        .map((line) => line.trim())
        .map((line) => line.replaceAll(RegExp(r'\s+'), ' '))
        .where((line) => line.isNotEmpty)
        .toList();

    final emails = _emailToken
        .allMatches(text)
        .map((m) => m[0]!.replaceFirst(RegExp(r'\.+$'), ''))
        .where(_validEmail.hasMatch)
        .toSet();
    final email = emails.length == 1 ? emails.single : '';
    final people = _people(lines);
    final source = _key(text);
    final numbers = lines
        .expand((line) => phoneRegex.allMatches(line))
        .map((m) => m[0]!)
        .toSet();
    // Match by name, never by the position of a model result. Keep directly
    // paired numbers even when suggestions arrive in a different order.
    for (final suggestion in suggestions) {
      final key = _key(suggestion.name);
      if (key.isEmpty ||
          !lines.any((l) => _key(l).contains(key)) ||
          keyboardNoiseRegex.hasMatch(suggestion.name) ||
          companyRegex.hasMatch(suggestion.name) ||
          ignoredRegex.hasMatch(suggestion.name) ||
          designationRegex.hasMatch(suggestion.name) ||
          RegExp(r'[@\d,]').hasMatch(suggestion.name)) {
        continue;
      }
      final index = people.indexWhere((p) => _key(p.name) == key);
      final existing = index < 0 ? null : people[index];
      final digits = suggestion.phone.replaceAll(RegExp(r'\D'), '');
      final matched = numbers
          .where(
            (n) =>
                digits.length >= 7 &&
                n.replaceAll(RegExp(r'\D'), '').endsWith(digits),
          )
          .toList();
      final phoneAvailable =
          matched.length == 1 && !people.any((p) => p.phone == matched.single);
      final title = _key(suggestion.designation);
      final validTitle =
          title.isNotEmpty &&
          !title.contains(key) &&
          !people.any((p) => title.contains(_key(p.name))) &&
          source.contains(title) &&
          !keyboardNoiseRegex.hasMatch(suggestion.designation);
      if (existing == null &&
          people.isNotEmpty &&
          (!phoneAvailable &&
              (!validTitle || !_possibleName(suggestion.name)))) {
        continue;
      }
      final person = CardPerson(
        name: existing?.name ?? suggestion.name,
        phone: existing != null && existing.phone.isNotEmpty
            ? existing.phone
            : phoneAvailable
            ? matched.single
            : '',
        designation: existing != null && existing.designation.isNotEmpty
            ? existing.designation
            : validTitle
            ? suggestion.designation
            : '',
      );
      if (index < 0) {
        people.add(person);
      } else {
        people[index] = person;
      }
    }

    // A single contact can have a phone printed elsewhere on the card.
    final phones = lines
        .where((line) => !addressRegex.hasMatch(line))
        .map(_phone)
        .where((n) => n.isNotEmpty)
        .toSet();
    final phone = phones.isEmpty ? '' : phones.first;
    if (people.length == 1 &&
        people.single.phone.isEmpty &&
        phones.length == 1) {
      final single = people.single;
      people[0] = CardPerson(
        name: single.name,
        phone: phone,
        designation: single.designation,
      );
    }

    // Extract website
    final website = websiteRegex.firstMatch(text)?.group(0) ?? '';

    // Extract designation
    String designation = '';
    int designationIndex = -1;

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];

      if (designationRegex.hasMatch(line) &&
          !emailRegex.hasMatch(line) &&
          !phoneRegex.hasMatch(line) &&
          !addressRegex.hasMatch(line) &&
          !keyboardNoiseRegex.hasMatch(line) &&
          line.length <= 80) {
        designation = designationRegex.firstMatch(line)?.group(0) ?? line;
        designationIndex = i;
        break;
      }
    }

    // Extract address
    final addressLines = _extractAddress(lines);

    final address = addressLines.join(' ');

    // Extract company
    final legal = lines.where(
      (line) =>
          _legalCompany.hasMatch(line) &&
          !line.contains('@') &&
          !phoneRegex.hasMatch(line) &&
          !addressRegex.hasMatch(line),
    );
    final companyLines = legal.isNotEmpty
        ? [legal.first]
        : _extractCompany(lines, addressLines);

    final company = companyLines.join(' ');

    // Extract person name
    final name = _extractName(
      lines: lines,
      designationIndex: designationIndex,
      companyLines: companyLines,
      addressLines: addressLines,
      email: email,
    );

    final first = people.isEmpty ? null : people.first;
    return CardModel(
      people: people,
      name: first?.name ?? name,
      company:
          legal.isNotEmpty ||
              companyHint.isEmpty ||
              !source.contains(_key(companyHint))
          ? company
          : companyHint,
      designation: first?.designation ?? designation,
      phone: first?.phone ?? phone,
      email: email,
      website: website.isEmpty && source.contains(_key(websiteHint))
          ? websiteHint
          : website,
      address: addressHint.isNotEmpty && source.contains(_key(addressHint))
          ? addressHint
          : address,
      rawText: text,
    );
  }

  // ---------------------------------------
  // NAME EXTRACTION
  // ---------------------------------------

  static String _extractName({
    required List<String> lines,
    required int designationIndex,
    required List<String> companyLines,
    required List<String> addressLines,
    required String email,
  }) {
    String bestName = '';
    int bestScore = 0;

    final emailPrefix = email.isEmpty
        ? ''
        : email.split('@').first.toLowerCase();

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];

      if (companyLines.contains(line) ||
          addressLines.contains(line) ||
          websiteRegex.hasMatch(line)) {
        continue;
      }

      final cleanedName = line.replaceFirst(
        RegExp(r'^(?:Mr|Mrs|Ms|Dr|Prof)\.?\s+', caseSensitive: false),
        '',
      );

      final words = cleanedName.trim().split(' ');

      if (!_possibleName(cleanedName)) {
        continue;
      }

      int score = 0;

      // Name directly above designation
      if (designationIndex >= 0 && i == designationIndex - 1) {
        score += 15;
      }

      // Name directly below designation
      if (designationIndex >= 0 && i == designationIndex + 1) {
        score += 10;
      }

      // Typical name length
      if (words.length == 2) {
        score += 5;
      } else if (words.length == 3) {
        score += 4;
      }

      // Capitalized words
      final capitalized = words.every(
        (word) => RegExp(r'^[A-Z]').hasMatch(word),
      );

      if (capitalized) {
        score += 4;
      }

      // Compare with email username
      for (final word in words) {
        if (word.length >= 3 && emailPrefix.contains(word.toLowerCase())) {
          score += 8;
        }
      }

      // Avoid selecting uppercase brand names too easily
      if (cleanedName == cleanedName.toUpperCase()) {
        score -= 2;
      }

      if (score > bestScore) {
        bestScore = score;
        bestName = cleanedName.trim();
      }
    }

    return bestScore >= 5 ? bestName : '';
  }

  // ---------------------------------------
  // ADDRESS EXTRACTION
  // ---------------------------------------

  static List<String> _extractAddress(List<String> lines) {
    final addressLines = <String>[];

    bool collectingAddress = false;

    for (final line in lines) {
      if (emailRegex.hasMatch(line) ||
          websiteRegex.hasMatch(line) ||
          designationRegex.hasMatch(line) ||
          ignoredRegex.hasMatch(line)) {
        collectingAddress = false;
        continue;
      }

      final hasAddressKeyword = addressRegex.hasMatch(line);

      final hasPinCode = pinCodeRegex.hasMatch(line);

      final hasLocation = locationRegex.hasMatch(line);

      final isPhone =
          phoneRegex.hasMatch(line) && !hasAddressKeyword && !hasPinCode;

      if (isPhone) {
        collectingAddress = false;
        continue;
      }

      if (hasAddressKeyword || hasPinCode) {
        collectingAddress = true;

        if (!addressLines.contains(line)) {
          addressLines.add(line);
        }

        if (hasPinCode) {
          collectingAddress = false;
        }

        continue;
      }

      if (collectingAddress &&
          addressLines.length < 5 &&
          !companyRegex.hasMatch(line) &&
          (hasLocation || line.contains(',') || RegExp(r'\d').hasMatch(line))) {
        addressLines.add(line);
      } else {
        collectingAddress = false;
      }
    }

    return addressLines;
  }

  // ---------------------------------------
  // COMPANY EXTRACTION
  // ---------------------------------------

  static List<String> _extractCompany(
    List<String> lines,
    List<String> addressLines,
  ) {
    final companyLines = <String>[];

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];

      if (addressLines.contains(line) ||
          designationRegex.hasMatch(line) ||
          ignoredRegex.hasMatch(line) ||
          keyboardNoiseRegex.hasMatch(line) ||
          emailRegex.hasMatch(line) ||
          phoneRegex.hasMatch(line) ||
          websiteRegex.hasMatch(line)) {
        continue;
      }

      if (companyRegex.hasMatch(line)) {
        // Combine uppercase company logo lines
        if (line == line.toUpperCase()) {
          int start = i;
          int end = i;

          while (start > 0 && i - start < 3 && _isBrandLine(lines[start - 1])) {
            start--;
          }

          while (end + 1 < lines.length &&
              end - i < 2 &&
              _isBrandLine(lines[end + 1])) {
            end++;
          }

          for (int j = start; j <= end; j++) {
            if (!addressLines.contains(lines[j])) {
              companyLines.add(lines[j]);
            }
          }
        } else {
          companyLines.add(line);
        }

        break;
      }
    }

    return companyLines;
  }

  // Check uppercase company branding
  static bool _isBrandLine(String line) {
    return line == line.toUpperCase() &&
        line.length >= 2 &&
        line.length <= 45 &&
        !designationRegex.hasMatch(line) &&
        !addressRegex.hasMatch(line) &&
        !ignoredRegex.hasMatch(line) &&
        !RegExp(r'\d|@').hasMatch(line);
  }
}
