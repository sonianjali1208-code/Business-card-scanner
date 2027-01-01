import 'package:country_code_picker/country_code_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// The selected country travels with its number when the primary is swapped.
class DialNumber extends TextEditingController {
  static final countries = codes.map(CountryCode.fromJson).toList();
  static final _byPrefix = <String, CountryCode>{
    for (final c in countries) c.dialCode!: c,
    for (final iso in ['US', 'GB', 'RU', 'AU', 'FI', 'NO', 'IT', 'FR'])
      CountryCode.fromCountryCode(iso).dialCode!: CountryCode.fromCountryCode(
        iso,
      ),
  };
  CountryCode country = CountryCode.fromCountryCode('IN');
  String get prefix => country.dialCode!;
  final String _original;
  late final String _initialText;
  late final String _initialPrefix;

  DialNumber([String value = '']) : _original = value {
    load(value);
    _initialText = text;
    _initialPrefix = prefix;
  }

  // Preserve existing stored values if the user only edits other details.
  bool get changed => text != _initialText || prefix != _initialPrefix;
  String get edited => changed ? international : _original;

  static String _digits(String value) => value.replaceAll(RegExp(r'\D'), '');

  void load(String number) {
    text = number.trim();
    if (!splitPrefix() &&
        country.code == 'IN' &&
        RegExp(r'^91[6-9]\d{9}$').hasMatch(_digits(text))) {
      text = _digits(text).substring(2);
    }
  }

  bool splitPrefix({bool typing = false}) {
    final input = text.trim();
    if (!RegExp(r'^(?:\+|00)[\d ().-]+$').hasMatch(input)) return false;
    final digits = _digits(input).substring(input.startsWith('+') ? 0 : 2);
    if (typing && digits.length < 7) return false;
    for (var n = digits.length.clamp(0, 4); n > 0; n--) {
      final code = '+${digits.substring(0, n)}';
      final match = _byPrefix[code];
      if (match == null) continue;
      if (prefix != code) country = match;
      final rest = digits.substring(n);
      value = TextEditingValue(
        text: rest,
        selection: TextSelection.collapsed(offset: rest.length),
      );
      return true;
    }
    return false;
  }

  String get international {
    final raw = text.trim();
    if (raw.isEmpty) return '';
    var digits = _digits(raw);
    if (raw.startsWith('+')) return '+$digits';
    if (raw.startsWith('00')) return '+${digits.substring(2)}';
    if (prefix == '+91' && RegExp(r'^91[6-9]\d{9}$').hasMatch(digits)) {
      return '+$digits';
    }
    // Remove national trunk prefixes only for known plans. Some countries
    // (e.g. Italy) retain a leading zero in international numbers.
    const trunkZero = {
      'IN',
      'GB',
      'DE',
      'FR',
      'AU',
      'NZ',
      'ZA',
      'JP',
      'PK',
      'BD',
      'AE',
      'SA',
      'NL',
      'CH',
      'SE',
      'TR',
      'ID',
      'MY',
      'TH',
      'KR',
      'LK',
    };
    if (trunkZero.contains(country.code) && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (prefix == '+1' && digits.length == 11 && digits.startsWith('1')) {
      digits = digits.substring(1);
    }
    return '$prefix$digits';
  }

  bool get valid =>
      text.trim().isEmpty ||
      (RegExp(r'^\+?[\d ().-]+$').hasMatch(text.trim()) &&
          RegExp(r'^\+[1-9]\d{6,14}$').hasMatch(international));
}

class CountryPhoneField extends StatefulWidget {
  final DialNumber number;
  final String label;
  final bool readOnly;
  const CountryPhoneField({
    super.key,
    required this.number,
    required this.label,
    this.readOnly = false,
  });

  @override
  State<CountryPhoneField> createState() => _CountryPhoneFieldState();
}

class _CountryPhoneFieldState extends State<CountryPhoneField> {
  static final _english = CountryLocalizations(const Locale('en'));
  static final _loadNames = _english.load();
  static const _favorites = ['IN', 'US', 'GB', 'AE', 'CA', 'AU'];
  static const _aliases = {
    'GB': 'UK Britain',
    'AE': 'UAE Dubai',
    'US': 'USA America',
  };
  Widget _flag(CountryCode country) => Image.asset(
    country.flagUri!,
    package: 'country_code_picker',
    width: 24,
    errorBuilder: (_, _, _) => const Icon(Icons.public, size: 20),
  );

  Future<void> _choose() async {
    if (widget.readOnly) return;
    FocusScope.of(context).unfocus();
    final number = widget.number;
    final countries = [
      for (final iso in _favorites) CountryCode.fromCountryCode(iso),
      ...DialNumber.countries.where((c) => !_favorites.contains(c.code)),
    ];
    var query = '';
    final choice = await showModalBottomSheet<CountryCode>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      builder: (sheet) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
        child: FractionallySizedBox(
          heightFactor: .85,
          child: FutureBuilder<bool>(
            future: _loadNames,
            builder: (context, snapshot) {
              String name(CountryCode c) {
                final localized = snapshot.data == true
                    ? _english.translate(c.code)
                    : null;
                // Some entries contain a list of aliases, e.g. UK and USA.
                if (localized == null || localized.startsWith('[')) {
                  return c.name ?? c.code!;
                }
                return localized;
              }

              return StatefulBuilder(
                builder: (context, refresh) {
                  final visible = countries.where((c) {
                    final terms =
                        '${name(c)} ${c.name} ${c.code} ${c.dialCode} ${_aliases[c.code] ?? ""}';
                    return terms.toLowerCase().contains(query);
                  }).toList();
                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: TextField(
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.search),
                            hintText: 'Search country or dial code',
                          ),
                          onChanged: (v) =>
                              refresh(() => query = v.trim().toLowerCase()),
                        ),
                      ),
                      Expanded(
                        child: visible.isEmpty
                            ? const Center(child: Text('No matching countries'))
                            : ListView.builder(
                                keyboardDismissBehavior:
                                    ScrollViewKeyboardDismissBehavior.onDrag,
                                itemCount: visible.length,
                                itemBuilder: (context, index) {
                                  final c = visible[index];
                                  return ListTile(
                                    leading: _flag(c),
                                    title: Text(name(c)),
                                    trailing: Text(c.dialCode!),
                                    selected: c.code == number.country.code,
                                    onTap: () => Navigator.pop(sheet, c),
                                  );
                                },
                              ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
    if (!mounted ||
        choice == null ||
        widget.readOnly ||
        widget.number != number) {
      return;
    }
    setState(() => number.country = choice);
  }

  @override
  Widget build(BuildContext context) {
    final number = widget.number;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        controller: number,
        readOnly: widget.readOnly,
        keyboardType: TextInputType.phone,
        onChanged: (_) {
          if (number.splitPrefix(typing: true)) setState(() {});
        },
        decoration: InputDecoration(
          labelText: widget.label,
          floatingLabelBehavior: FloatingLabelBehavior.always,
          prefixIcon: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: ValueKey('country-${widget.label}'),
              onTap: widget.readOnly ? null : _choose,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.only(left: 10, right: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _flag(number.country),
                    const SizedBox(width: 5),
                    Text(
                      number.prefix,
                      semanticsLabel:
                          '${widget.label} country code ${number.prefix}',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                      ),
                    ),
                    const Icon(
                      Icons.arrow_drop_down,
                      color: AppColors.accent,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
