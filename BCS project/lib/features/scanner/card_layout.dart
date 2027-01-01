import 'dart:ui';

import 'card_parser.dart';

/// Retain OCR geometry until side-by-side contact blocks have been separated.
typedef CardFragment = ({String text, Rect box});

class CardLayout {
  // A single ML Kit line can cover both columns. Only split on a wide gap.
  static List<CardFragment> splitLine(
    CardFragment line,
    List<CardFragment> words,
  ) {
    if (words.length < 2) return [line];
    final parts = <CardFragment>[];
    var current = words.first;
    for (final word in words.skip(1)) {
      if (word.box.left - current.box.right > 1.7 * line.box.height) {
        parts.add(current);
        current = word;
      } else {
        current = (
          text: '${current.text} ${word.text}',
          box: current.box.expandToInclude(word.box),
        );
      }
    }
    return parts.isEmpty ? [line] : [...parts, current];
  }

  static bool _couldBeName(String text) =>
      RegExp(
        r"^[\p{L}][\p{L}.'’\-]+(?:\s+[\p{L}.'’\-]+){1,4}$",
        unicode: true,
      ).hasMatch(text.trim()) &&
      !CardParser.designationRegex.hasMatch(text) &&
      !CardParser.companyRegex.hasMatch(text) &&
      !CardParser.addressRegex.hasMatch(text);

  static String readingOrder(List<CardFragment> parts, String original) {
    final sorted = [...parts]
      ..sort((a, b) => a.box.center.dy.compareTo(b.box.center.dy));
    final rows = <List<CardFragment>>[];
    for (final part in sorted) {
      if (rows.isEmpty ||
          part.box.center.dy - rows.last.first.box.center.dy >
              (part.box.height + rows.last.first.box.height) * .26) {
        rows.add([]);
      }
      rows.last.add(part);
    }
    for (final row in rows) {
      row.sort((a, b) => a.box.left.compareTo(b.box.left));
      // ML Kit sometimes emits the given name and surname as separate
      // fragments. Rejoin close words without crossing the column gap.
      for (var j = row.length - 1; j > 0; j--) {
        final a = row[j - 1];
        final b = row[j];
        final gap = b.box.left - a.box.right;
        if (gap >= 0 &&
            gap < (a.box.height + b.box.height) * .45 &&
            _couldBeName('${a.text} ${b.text}')) {
          row[j - 1] = (
            text: '${a.text} ${b.text}',
            box: a.box.expandToInclude(b.box),
          );
          row.removeAt(j);
        }
      }
    }
    // Two aligned names and independent evidence on each side are required.
    // Keep a shared header and footer out of both people's details.
    for (var i = 0; i < rows.length; i++) {
      final pair = rows[i].where((p) => _couldBeName(p.text)).toList();
      if (pair.length != 2) continue;
      final leftName = pair.first.box;
      final rightName = pair.last.box;
      if (rightName.left - leftName.right < leftName.height) continue;
      final split = (leftName.right + rightName.left) / 2;
      final left = <String>[];
      final right = <String>[];
      var end = i;
      for (; end < rows.length; end++) {
        final row = rows[end];
        if (end > i &&
            (row.first.box.top - rows[end - 1].first.box.bottom >
                    3 * leftName.height ||
                row.any(
                  (p) =>
                      p.box.left < split &&
                      p.box.right > split &&
                      p.box.center.dx > leftName.right,
                ))) {
          break;
        }
        for (final isLeft in [true, false]) {
          final cells = row.where((p) => (p.box.center.dx < split) == isLeft);
          if (cells.isEmpty) continue;
          (isLeft ? left : right).add(cells.map((p) => p.text).join(' '));
        }
      }
      bool hasContact(List<String> column) => column.any(
        (s) =>
            CardParser.phoneRegex.hasMatch(s) ||
            CardParser.emailRegex.hasMatch(s),
      );
      if (!hasContact(left) || !hasContact(right)) continue;
      return [
        for (final row in rows.take(i))
          for (final cell in row) cell.text,
        ...left,
        ...right,
        for (final row in rows.skip(end))
          for (final cell in row) cell.text,
      ].join('\n');
    }
    return original;
  }
}
