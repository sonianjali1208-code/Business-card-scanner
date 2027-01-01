import 'card_model.dart';
import 'card_numbers.dart';

class CardParser {
  static final emailRegex = RegExp(r'[^\s@]+@[^\s@]+');
  // Phone detection
  static final RegExp phoneRegex = RegExp(
    r'(?:\+\d[\d ().-]{6,}\d|\d[\d ().-]{7,}\d)',
  );

  // Website detection
  static final RegExp websiteRegex = RegExp(
    r'\b(?:https?://|www\.)[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}(?:/[^\s]*)?',
    caseSensitive: false,
  );

  // Indian PIN code
  static final RegExp pinCodeRegex = RegExp(r'\b[1-9]\d{5}\b');

  // Job titles
  static final RegExp designationRegex = RegExp(
    r'\b(chief (?:executive|operating|financial|technology|marketing|information) officer|'
    r'executive director|general manager|manager|director|founder|co-founder|ceo|ed(?=$|[,|)])|cto|cfo|coo|'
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
    r'contact us|follow us|call now|call us|'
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
      if (n.startsWith('+')) return length >= 8 && length <= 15;
      if (n.startsWith('00')) return length >= 10 && length <= 17;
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

  static Map<String, String> _emails(String text) {
    final found = <String, String>{};
    for (final match in _emailToken.allMatches(text)) {
      final token = match[0]!.replaceFirst(RegExp(r'\.+$'), '');
      if (_validEmail.hasMatch(token)) {
        found.putIfAbsent(token.toLowerCase(), () => token);
      }
    }
    return found;
  }

  static String _withoutEmail(String line) => !line.contains('@')
      ? line
      : line
            .replaceAll(_emailToken, '')
            .replaceFirst(
              RegExp(
                r'(?:\be-?mail|\bmail|\be)\s*[:.-]?\s*$',
                caseSensitive: false,
              ),
              '',
            )
            .trim();

  // Match by name first. A block or AI hint can resolve a non-name alias,
  // but never invent an address or distribute a shared inbox by position.
  static void _assignEmails(
    List<CardPerson> people,
    List<String> lines,
    Map<String, String> emails,
    Iterable<CardPerson> suggestions,
  ) {
    if (emails.isEmpty || people.isEmpty) return;
    final blocks = <String, Set<int>>{};
    int? owner;
    for (final line in lines) {
      final header = _key(_withoutEmail(line));
      final names = [
        for (var i = 0; i < people.length; i++)
          if (header.contains(_key(people[i].name))) i,
      ];
      if (names.isNotEmpty) owner = names.length == 1 ? names.single : null;
      final onLine = _emails(line);
      if (owner != null) {
        for (final address in onLine.keys) {
          (blocks[address] ??= {}).add(owner);
        }
      }
      if (names.isEmpty &&
          onLine.isEmpty &&
          _phone(line).isEmpty &&
          !designationRegex.hasMatch(line)) {
        owner = null;
      }
    }
    final choices = <int, Map<String, int>>{};
    for (final entry in emails.entries) {
      final local = entry.key.split('@').first.split('+').first;
      if (people.length > 1 &&
          RegExp(
            r'^(info|admin|support|office|sales|contact|hello|enquiry|enquiries|team|help|mail|hr|reception|business|marketing|accounts|service|connect|care)([._-]|$)',
          ).hasMatch(local)) {
        continue;
      }
      final alias = local.replaceAll(RegExp(r'[^a-z]'), '');
      final named = <int>{};
      final hinted = <int>{};
      for (var i = 0; i < people.length; i++) {
        final name = _key(people[i].name);
        final words = people[i].name
            .toLowerCase()
            .split(RegExp(r'\s+'))
            .where((s) => s.isNotEmpty)
            .toList();
        if (words.isNotEmpty &&
            (alias == name ||
                words.any((w) => w.length >= 3 && alias == w) ||
                alias == words.first[0] + words.last ||
                alias == words.first + words.last[0] ||
                alias == words.last + words.first)) {
          named.add(i);
        }
        if (suggestions.any(
          (p) =>
              _key(p.name) == name && p.email.trim().toLowerCase() == entry.key,
        )) {
          hinted.add(i);
        }
      }
      final nearby = blocks[entry.key] ?? <int>{};
      final int index;
      final int score;
      if (named.length == 1) {
        index = named.single;
        score = 4;
      } else if (hinted.length == 1) {
        index = hinted.single;
        score = 3;
      } else if (nearby.length == 1 &&
          blocks.values.where((set) => set.contains(nearby.single)).length ==
              1) {
        index = nearby.single;
        score = 2;
      } else if (people.length == 1 && emails.length == 1) {
        index = 0;
        score = 1;
      } else {
        continue;
      }
      (choices[index] ??= {})[entry.value] = score;
    }
    for (final entry in choices.entries) {
      final best = entry.value.values.reduce((a, b) => a > b ? a : b);
      final matches = entry.value.keys.where((k) => entry.value[k] == best);
      if (matches.length != 1) continue;
      final p = people[entry.key];
      people[entry.key] = CardPerson(
        name: p.name,
        phone: p.phone,
        designation: p.designation,
        email: matches.single,
      );
    }
  }

  // Normalize a phone line only if there is one complete number. Small
  // stray prefixes before +country are often handset icons read as text.
  static String _cleanPhoneLine(String line) {
    final phone = _phone(line);
    if (phone.isEmpty) return line;
    final rest = line.replaceFirst(phone, '').trim();
    if (RegExp(r'^[^\p{L}\d]*$', unicode: true).hasMatch(rest) ||
        (phone.startsWith('+') &&
            line.endsWith(phone) &&
            RegExp(r'^[a-zA-Z][.:…-]{0,2}$').hasMatch(rest))) {
      return phone;
    }
    return line;
  }

  // Collect direct matches first. OCR can also return a separate row of
  // numbers for multiple people, which is resolved after all names are known.
  static List<CardPerson> _people(List<String> lines) {
    final found = <CardPerson>[];
    for (var i = 0; i < lines.length; i++) {
      final line = _withoutEmail(lines[i]);
      final inlinePhone = _phone(line);
      final header =
          (inlinePhone.isEmpty ? line : line.replaceFirst(inlinePhone, ''))
              .replaceFirst(
                RegExp(r'^(?:Mr|Mrs|Ms|Dr|Prof)\.?\s+', caseSensitive: false),
                '',
              )
              .replaceFirst(RegExp(r'[\s,|:–—-]+$'), '')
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
      final adjacentEmail =
          next < lines.length &&
          _emails(lines[next]).isNotEmpty &&
          (_withoutEmail(lines[next]).isEmpty ||
              _phone(lines[next]).isNotEmpty);
      if (adjacentEmail && _withoutEmail(lines[next]).isEmpty) next++;
      var number = inlinePhone;
      if (number.isEmpty && next < lines.length) {
        final candidate = _withoutEmail(lines[next]);
        final phone = _phone(candidate);
        if (phone.isNotEmpty &&
            RegExp(
              r'^(?:(?:mob(?:ile)?|tel|phone|contact|cell|m|t)(?:\s*no)?)?[\s:.()|+-]*$',
              caseSensitive: false,
            ).hasMatch(candidate.replaceFirst(phone, '').trim())) {
          final startsPhoneList =
              found.any((p) => p.phone.isEmpty) &&
              next + 1 < lines.length &&
              _phone(lines[next + 1]).isNotEmpty &&
              !_possibleName(
                lines[next + 1]
                    .replaceFirst(_phone(lines[next + 1]), '')
                    .trim(),
              );
          if (!startsPhoneList) number = phone;
        }
      }
      if (title.isEmpty &&
          number.isEmpty &&
          !adjacentEmail &&
          _emails(lines[i]).isEmpty) {
        continue;
      }
      if (found.any((p) => _key(p.name) == _key(name) && p.phone == number)) {
        continue;
      }
      found.add(CardPerson(name: name, designation: title, phone: number));
    }
    return found;
  }

  // Fill once during parsing, never on a rebuild or after a manual edit.
  // A single remaining number must not be copied onto several people.
  static void _prefillMobiles(List<CardPerson> people, List<String> phones) {
    if (people.isEmpty || phones.isEmpty) return;
    final used = {
      for (final p in people)
        if (p.phone.isNotEmpty) CardNumbers.key(p.phone),
    };
    final unassigned = phones
        .where((n) => !used.contains(CardNumbers.key(n)))
        .toList();
    final missing = [
      for (var i = 0; i < people.length; i++)
        if (people[i].phone.isEmpty) i,
    ];
    if (missing.isEmpty || unassigned.isEmpty) return;
    if (people.length > 1 && unassigned.length != missing.length) return;
    // CardLayout orders the columns before extraction. Keep any explicit
    // matches and use that reading order only for the unpaired remainder.
    for (var i = 0; i < missing.length; i++) {
      final person = people[missing[i]];
      people[missing[i]] = CardPerson(
        name: person.name,
        designation: person.designation,
        phone: unassigned[i],
        email: person.email,
      );
    }
  }

  static CardModel parse(
    String text, {
    Iterable<CardPerson> suggestions = const [],
    String companyHint = '',
    String websiteHint = '',
    String addressHint = '',
  }) {
    final rawLines = text
        .replaceAllMapped(
          RegExp(
            r'(^|\n)((?:\+91[ \t]*)?[6-9]\d{4})[ \t]*\r?\n[ \t]*(\d{5})(?=[ \t]*(?:\r?\n|$))',
          ),
          (m) => '${m[1]}${m[2]} ${m[3]}',
        )
        .replaceAllMapped(
          RegExp(r'(\+\d{1,3})[ \t]*\r?\n[ \t]*(?=\d[\d .()-]{7,}\d)'),
          (m) => '${m[1]} ',
        )
        .split('\n')
        .expand(
          (line) => line.split(
            RegExp(r'\s*[|│]\s*(?=(?:https?://|www\.))', caseSensitive: false),
          ),
        )
        .map((line) => line.trim())
        .map((line) => line.replaceAll(RegExp(r'\s+'), ' '))
        .map(_cleanPhoneLine)
        .where(
          (line) => !RegExp(r'^[☎☏📞✆📱|│]+$', unicode: true).hasMatch(line),
        )
        .where((line) => line.isNotEmpty)
        .toList();

    final extracted = CardNumbers(rawLines, phoneRegex);
    final lines = extracted.lines;
    final emails = _emails(text);
    final email = emails.length == 1 ? emails.values.single : '';
    final people = _people(lines);
    final source = _key(text);
    final numbers = extracted.mobiles.values;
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
          matched.length == 1 &&
          !people.any(
            (p) => CardNumbers.key(p.phone) == CardNumbers.key(matched.single),
          );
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
              !emails.containsKey(suggestion.email.trim().toLowerCase()) &&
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

    final phones = numbers.toList();
    final phone = phones.isEmpty ? '' : phones.first;
    _prefillMobiles(people, phones);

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
    final addressLines = _extractAddress(
      rawLines
          .where((l) => !phoneRegex.hasMatch(l) || addressRegex.hasMatch(l))
          .toList(),
    );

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

    _assignEmails(people, lines, emails, suggestions);
    final first = people.isEmpty ? null : people.first;
    return CardModel(
      people: people,
      emailOptions: emails.values.toList(),
      phoneOptions: phones,
      alternatePhone: people.length <= 1 && phones.length == 2
          ? phones.firstWhere(
              (n) =>
                  CardNumbers.key(n) != CardNumbers.key(first?.phone ?? phone),
              orElse: () => '',
            )
          : '',
      landline: extracted.fixed.values.firstOrNull ?? '',
      name: first?.name ?? name,
      company:
          legal.isNotEmpty ||
              companyHint.isEmpty ||
              !source.contains(_key(companyHint))
          ? company
          : companyHint,
      designation: first?.designation ?? designation,
      phone: first?.phone ?? phone,
      email: first?.email ?? email,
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

    for (final original in lines) {
      final line = original
          .replaceFirst(
            RegExp(r'\s+[Il]\s+(?=www\.|https?://)', caseSensitive: false),
            ' ',
          )
          .replaceAll(websiteRegex, ' ')
          .replaceAll(RegExp(r'^[\s|│,;]+|[\s|│,;]+$'), '')
          .trim();
      if (line.isEmpty ||
          emailRegex.hasMatch(line) ||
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
        // A complete company title can be followed by an all-caps slogan.
        if (RegExp(
              r'\b(?:group|corporation|company|enterprises|industries)$',
              caseSensitive: false,
            ).hasMatch(line) &&
            line.split(' ').length >= 2) {
          return [line];
        }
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
