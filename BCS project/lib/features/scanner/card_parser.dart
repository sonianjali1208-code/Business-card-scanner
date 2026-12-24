import 'card_model.dart';

class CardParser {
  // Email detection
  static final RegExp emailRegex = RegExp(
    r'[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}',
  );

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
    r'\b(manager|director|founder|co-founder|ceo|cto|cfo|coo|'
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

  static CardModel parse(String text) {
    final lines = text
        .split('\n')
        .map((line) => line.trim())
        .map((line) => line.replaceAll(RegExp(r'\s+'), ' '))
        .where((line) => line.isNotEmpty)
        .toList();

    // Extract email
    final email = emailRegex.firstMatch(text)?.group(0) ?? '';

    // Extract phone
    String phone = '';

    for (final line in lines) {
      if (addressRegex.hasMatch(line) || emailRegex.hasMatch(line)) {
        continue;
      }

      final matches = phoneRegex.allMatches(line);

      for (final match in matches) {
        final number = match.group(0) ?? '';

        final digits = number.replaceAll(RegExp(r'\D'), '');

        if (digits.length >= 10 && digits.length <= 15) {
          phone = number.trim();
          break;
        }
      }

      if (phone.isNotEmpty) break;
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
          line.length <= 80) {
        designation = line;
        designationIndex = i;
        break;
      }
    }

    // Extract address
    final addressLines = _extractAddress(lines);

    final address = addressLines.join(' ');

    // Extract company
    final companyLines = _extractCompany(lines, addressLines);

    final company = companyLines.join(' ');

    // Extract person name
    final name = _extractName(
      lines: lines,
      designationIndex: designationIndex,
      companyLines: companyLines,
      addressLines: addressLines,
      email: email,
    );

    return CardModel(
      name: name,
      company: company,
      designation: designation,
      phone: phone,
      email: email,
      website: website,
      address: address,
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
          designationRegex.hasMatch(line) ||
          companyRegex.hasMatch(line) ||
          addressRegex.hasMatch(line) ||
          locationRegex.hasMatch(line) ||
          ignoredRegex.hasMatch(line) ||
          emailRegex.hasMatch(line) ||
          websiteRegex.hasMatch(line) ||
          RegExp(r'\d').hasMatch(line)) {
        continue;
      }

      final cleanedName = line.replaceFirst(
        RegExp(r'^(?:Mr|Mrs|Ms|Dr|Prof)\.?\s+', caseSensitive: false),
        '',
      );

      final words = cleanedName.trim().split(' ');

      if (words.length < 2 || words.length > 5) {
        continue;
      }

      if (!RegExp(r"^[a-zA-Z .'-]+$").hasMatch(cleanedName)) {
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
