/// Keep fixed lines and registration IDs out of the mobile candidates,
/// including the set used to validate Gemini suggestions.
class CardNumbers {
  final List<String> lines = [];
  final Map<String, String> mobiles = {};
  final Map<String, String> fixed = {};

  static String key(String number) {
    var digits = number.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('00')) digits = digits.substring(2);
    if ((number.startsWith('+') || number.startsWith('00')) &&
        !digits.startsWith('91')) {
      return '+$digits';
    }
    if (digits.length == 12 && digits.startsWith('91')) {
      return digits.substring(2);
    }
    if (digits.length == 11 && digits.startsWith('0')) {
      return digits.substring(1);
    }
    return digits;
  }

  static final _identifier = RegExp(
    r'\b(?:lic(?:en[sc]e)?|reg(?:istration|d)?|gst(?:in)?|fssai|cin|pan|fax|udyam|iso|tin|aadh[a]?ar|pin\s*code)\b',
    caseSensitive: false,
  );
  static final _fixedLabel = RegExp(
    r'\b(?:land\s*line|fixed\s*line|office(?:\s+(?:tel|phone|no))?|residence|res)\s*[.:()-]*\s*$',
    caseSensitive: false,
  );
  static final _mobileLabel = RegExp(
    r'\b(?:mob(?:ile)?|cell|whatsapp)\b',
    caseSensitive: false,
  );
  static final _std = RegExp(
    r'^(?:(?:\+?91|0091)[ .-]*)?\(?0?\d{2,4}\)?[ .-]+\d{6,8}$',
  );
  static final _indianMobile = RegExp(
    r'(?<!\d)(?:(?:\+?91|0)[ .-]*)?[6-9]\d{4}[ .-]?\d{5}(?!\d)',
  );

  static bool _isFixed(String number, String prefix) {
    if (_fixedLabel.hasMatch(prefix)) return true;
    if (_mobileLabel.hasMatch(prefix)) return false;
    final digits = number.replaceAll(RegExp(r'\D'), '');
    final national = key(number);
    final indian =
        digits.length == 10 ||
        (digits.length == 11 && digits.startsWith('0')) ||
        (digits.length == 12 && digits.startsWith('91'));
    if (!indian || (number.startsWith('+') && !number.startsWith('+91'))) {
      return false;
    }
    return (_std.hasMatch(number) &&
            (digits.startsWith('0') ||
                number.contains('-') ||
                number.contains(')') ||
                RegExp(r'^(?:\+?91[ .-]*)?\d{3} \d{7}$').hasMatch(number))) ||
        (national.length == 10 && RegExp(r'^[1-5]').hasMatch(national));
  }

  CardNumbers(Iterable<String> input, RegExp phoneRegex) {
    bool afterId = false;
    for (final raw in input) {
      final line = raw.replaceAll(RegExp(r'[–—‑−]'), '-');
      final id = _identifier.hasMatch(line) && !line.contains('@');
      if (id || (afterId && RegExp(r'^[\d .-]+$').hasMatch(line))) {
        afterId =
            id &&
            !RegExp(r'\d{4}').hasMatch(line) &&
            RegExp(
              r'(?:no\.?|number|id|fax)\s*[:.-]?\s*$',
              caseSensitive: false,
            ).hasMatch(line);
        continue;
      }
      afterId = false;
      final mobileMatches = _indianMobile.allMatches(line).toList();
      final matches = mobileMatches.length >= 2
          ? mobileMatches
          : phoneRegex.allMatches(line);
      var remaining = line;
      final onLine = <String>[];
      for (final m in matches) {
        if (m.end < line.length && line[m.end] == '@') continue;
        final number = m[0]!;
        final digits = number.replaceAll(RegExp(r'\D'), '');
        final international = number.startsWith('+') || number.startsWith('00');
        final length = digits.length - (number.startsWith('00') ? 2 : 0);
        if (length < (international ? 8 : 10) || length > 15) continue;
        final prefix = line.substring(0, m.start);
        if (_isFixed(number, prefix)) {
          fixed.putIfAbsent(key(number), () => number);
          remaining = remaining.replaceFirst(number, '');
        } else if (digits.length > 12 &&
            !number.startsWith('+') &&
            !digits.startsWith('00')) {
          // Unlabelled long local IDs are common on Indian business cards.
          remaining = remaining.replaceFirst(number, '');
        } else {
          mobiles.putIfAbsent(key(number), () => number);
          onLine.add(number);
        }
      }
      if (onLine.length > 1) {
        for (final n in onLine) {
          remaining = remaining.replaceFirst(n, '');
        }
        remaining = remaining.replaceAll(RegExp(r'[\s,;/|:-]+$'), '');
        if (remaining.isNotEmpty) lines.add(remaining);
        lines.addAll(onLine);
      } else if (remaining.trim().isNotEmpty) {
        lines.add(remaining.trim());
      }
    }
  }
}
