import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:country_code_picker/country_code_picker.dart';

import '../../core/theme/app_colors.dart';

import 'package:firebase_auth/firebase_auth.dart';

import '../contacts/contact_model.dart';
import '../contacts/contact_service.dart';
import '../contacts/contacts_database.dart';
import '../contacts/connect_sheet.dart';
import 'card_model.dart';
import 'card_parser.dart';

class ReviewScreen extends StatefulWidget {
  final CardModel card;
  final String imagePath;

  const ReviewScreen({super.key, required this.card, required this.imagePath});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  static const Map<String, String> _isoByCallingCode = {
    '+1': 'US',
    '+7': 'RU',
    '+20': 'EG',
    '+27': 'ZA',
    '+30': 'GR',
    '+31': 'NL',
    '+32': 'BE',
    '+33': 'FR',
    '+34': 'ES',
    '+36': 'HU',
    '+39': 'IT',
    '+40': 'RO',
    '+41': 'CH',
    '+43': 'AT',
    '+44': 'GB',
    '+45': 'DK',
    '+46': 'SE',
    '+47': 'NO',
    '+48': 'PL',
    '+49': 'DE',
    '+51': 'PE',
    '+52': 'MX',
    '+54': 'AR',
    '+55': 'BR',
    '+56': 'CL',
    '+57': 'CO',
    '+60': 'MY',
    '+61': 'AU',
    '+62': 'ID',
    '+63': 'PH',
    '+64': 'NZ',
    '+65': 'SG',
    '+66': 'TH',
    '+81': 'JP',
    '+82': 'KR',
    '+84': 'VN',
    '+86': 'CN',
    '+90': 'TR',
    '+91': 'IN',
    '+92': 'PK',
    '+93': 'AF',
    '+94': 'LK',
    '+95': 'MM',
    '+98': 'IR',
    '+211': 'SS',
    '+212': 'MA',
    '+213': 'DZ',
    '+216': 'TN',
    '+218': 'LY',
    '+234': 'NG',
    '+254': 'KE',
    '+255': 'TZ',
    '+256': 'UG',
    '+260': 'ZM',
    '+263': 'ZW',
    '+351': 'PT',
    '+353': 'IE',
    '+358': 'FI',
    '+370': 'LT',
    '+380': 'UA',
    '+420': 'CZ',
    '+421': 'SK',
    '+880': 'BD',
    '+960': 'MV',
    '+966': 'SA',
    '+968': 'OM',
    '+971': 'AE',
    '+972': 'IL',
    '+973': 'BH',
    '+974': 'QA',
    '+975': 'BT',
    '+977': 'NP',
  };

  late final List<_ReviewPersonFields> peopleFields;
  int selectedIndex = 0;
  _ReviewPersonFields get selected => peopleFields[selectedIndex];
  bool get locked => busy || selected.pending != null || selected.saved != null;
  final scanIds = <String, int>{};
  final selectorKey = GlobalKey();

  void selectPerson(int index) {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() => selectedIndex = index);
  }

  @override
  void initState() {
    super.initState();

    final detectedPeople = widget.card.people.isNotEmpty
        ? widget.card.people
        : <CardPerson>[
            CardPerson(
              name: widget.card.name,
              phone: widget.card.phone,
              designation: widget.card.designation,
            ),
          ];
    peopleFields = detectedPeople
        .map((p) => _ReviewPersonFields(p, widget.card))
        .toList();
    for (var index = 0; index < peopleFields.length; index++) {
      updateCountryFromNumber(
        peopleFields[index].phoneController.text,
        index,
        rebuild: false,
      );
    }
  }

  @override
  void dispose() {
    for (final person in peopleFields) {
      person.dispose();
    }
    super.dispose();
  }

  final service = ContactService();
  final db = ContactsDatabase.instance;
  bool busy = false;
  void notify(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String internationalPhoneNumber(String dialCode, String input) {
    final value = input.trim();
    if (value.isEmpty) return '';

    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (value.startsWith('+')) return '+$digits';
    if (value.startsWith('00')) return '+${digits.substring(2)}';

    final nationalNumber = digits.startsWith('0')
        ? digits.substring(1)
        : digits;
    final normalizedDialCode = dialCode.startsWith('+')
        ? dialCode
        : '+$dialCode';
    return '$normalizedDialCode$nationalNumber';
  }

  void updateCountryFromNumber(
    String input,
    int personIndex, {
    bool rebuild = true,
  }) {
    final value = input.trim();
    if (!value.startsWith('+') && !value.startsWith('00')) {
      if (!rebuild && RegExp(r'^91[6-9]\d{9}$').hasMatch(value)) {
        peopleFields[personIndex].phoneController.text = value.substring(2);
      }
      return;
    }

    final digits = value.replaceAll(RegExp(r'\D'), '');
    final internationalDigits = value.startsWith('00')
        ? digits.substring(2)
        : digits;
    final maxPrefixLength = internationalDigits.length < 3
        ? internationalDigits.length
        : 3;

    for (var length = maxPrefixLength; length > 0; length--) {
      final dialCode = '+${internationalDigits.substring(0, length)}';
      final isoCode = _isoByCallingCode[dialCode];
      if (isoCode == null) continue;

      final person = peopleFields[personIndex];
      final localPart = internationalDigits.substring(length);
      person.countryIso = isoCode;
      person.dialCode = dialCode;
      if (!rebuild || localPart.length >= 7) {
        person.phoneController.value = TextEditingValue(
          text: localPart,
          selection: TextSelection.collapsed(offset: localPart.length),
        );
      }
      if (rebuild) setState(() {});
      return;
    }
  }

  void addPerson() {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      peopleFields.add(_ReviewPersonFields(const CardPerson(), widget.card));
      selectedIndex = peopleFields.length - 1;
    });
  }

  void removePerson(int index) {
    if (locked || peopleFields.length <= 1) return;
    FocusScope.of(context).unfocus();
    final removed = peopleFields.removeAt(index);
    setState(() {
      if (selectedIndex >= peopleFields.length) selectedIndex--;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => removed.dispose());
  }

  Future<void> openConnection(ContactModel contact) async {
    if (FirebaseAuth.instance.currentUser?.uid != contact.userId) {
      notify('Sign back into the account that saved this contact.');
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0C203B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => ConnectSheet(contact: contact),
    );
  }

  ContactModel? readContact(_ReviewPersonFields person, String userId) {
    final name = person.nameController.text.trim();
    if (name.isEmpty) {
      notify('Enter a full name.');
      return null;
    }
    final email = person.emailController.text.trim();
    if (email.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      notify('Correct the email address or clear the field.');
      return null;
    }
    final input = person.phoneController.text.trim();
    final phone = internationalPhoneNumber(person.dialCode, input);
    if (phone.isNotEmpty &&
        (!RegExp(r'^\+?[\d ().-]+$').hasMatch(input) ||
            !RegExp(r'^\+[1-9]\d{6,14}$').hasMatch(phone))) {
      notify('Check the phone number for $name.');
      return null;
    }
    if (phone.isEmpty && email.isEmpty) {
      notify('Add a phone number or an email address for $name.');
      return null;
    }
    final now = DateTime.now().toUtc().toIso8601String();
    return ContactModel(
      userId: userId,
      name: name,
      company: person.companyController.text.trim(),
      designation: person.designationController.text.trim(),
      phone: phone,
      email: email,
      website: person.websiteController.text.trim(),
      address: person.addressController.text.trim(),
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<bool> confirmDuplicate(ContactModel item) async {
    final local = await db.getContacts(item.userId);
    final phone = service.normalizePhone(item.phone);
    final email = item.email.toLowerCase();
    final duplicate = local.any(
      (contact) =>
          (phone.isNotEmpty &&
              (service.normalizePhone(contact.phone) == phone ||
                  service.normalizePhone(contact.secondaryPhone) == phone)) ||
          (email.isNotEmpty && contact.email.toLowerCase() == email),
    );
    if (!duplicate && !await service.isDuplicate(item)) return true;
    if (!mounted) return false;
    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Possible duplicate'),
        content: Text(
          'This phone number or email already exists. Save ${item.name} anyway?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save anyway'),
          ),
        ],
      ),
    );
    return proceed == true;
  }

  Future<void> save(bool connect) async {
    final person = selected;
    if (busy || person.saved != null) return;
    FocusScope.of(context).unfocus();
    final user = FirebaseAuth.instance.currentUser;
    if (user == null ||
        !user.emailVerified ||
        (person.pending != null && person.pending!.userId != user.uid)) {
      notify('Sign in with your verified account first.');
      return;
    }
    final item = person.pending ?? readContact(person, user.uid);
    if (item == null) return;
    bool sameUser() => FirebaseAuth.instance.currentUser?.uid == user.uid;
    setState(() {
      busy = true;
      person.wantConnect = connect;
    });
    try {
      if (person.pending == null) {
        if (!await service.requestPermission()) {
          notify('Allow Contacts access in Settings to save on your phone.');
          return;
        }
        if (!mounted || !sameUser()) return;
        if (!await confirmDuplicate(item) || !mounted || !sameUser()) return;
        final ids = await service.saveToDevice(item);
        person.pending = item.copyWith(deviceContactId: ids.primaryId);
      }
      if (!sameUser()) {
        notify('Saved on your phone. Sign back in to finish the app save.');
        return;
      }
      final pending = person.pending!;
      final result = await db.saveScanContact(
        pending,
        scanId: scanIds[user.uid],
      );
      scanIds[user.uid] = result.scanId;
      final saved = pending.copyWith(id: result.contactId);
      person.saved = saved;
      person.pending = null;
      if (!mounted || !sameUser()) return;
      if (connect) {
        await openConnection(saved);
      } else {
        notify('${saved.name} saved to your phone and My Contacts.');
      }
      if (mounted && peopleFields.length == 1) Navigator.of(context).pop();
    } on PartialDeviceContactSaveException catch (error) {
      if (error.primaryId.isNotEmpty) {
        person.pending = item.copyWith(deviceContactId: error.primaryId);
        notify('Saved on phone. Tap Retry app save.');
      } else {
        notify('Could not save the phone contact. Please retry.');
      }
    } catch (_) {
      notify(
        person.saved != null
            ? 'Contact saved. Could not open connection options.'
            : person.pending != null
            ? 'Saved on your phone. Tap Retry app save.'
            : 'Could not save. Check Contacts permission and try again.',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget buildField({
    required String label,
    required IconData icon,
    required TextEditingController controller,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    int maxLines = 1,
    VoidCallback? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: TextField(
        controller: controller,
        readOnly: locked,
        keyboardType: keyboardType,
        textCapitalization: textCapitalization,
        maxLines: maxLines,
        onChanged: onChanged == null ? null : (_) => onChanged(),
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: AppColors.textPrimary),
        ),
      ),
    );
  }

  // Use the same Material library as the rest of Review Contact. The
  // country package supplies data and flags, not the tap target or dialog.
  static final _countries = codes.map(CountryCode.fromJson).toList();

  Widget _flag(CountryCode country) => Image.asset(
    country.flagUri!,
    package: 'country_code_picker',
    width: 28,
    errorBuilder: (_, _, _) => const Icon(Icons.public, size: 24),
  );

  Future<void> _pickCountry(_ReviewPersonFields person) async {
    if (locked) return;
    FocusScope.of(context).unfocus();
    const favorites = ['IN', 'US', 'GB'];
    final countries = [
      for (final iso in favorites) CountryCode.fromCountryCode(iso),
      ..._countries.where((c) => !favorites.contains(c.code)),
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
          heightFactor: 0.85,
          child: StatefulBuilder(
            builder: (context, refresh) {
              final visible = countries.where((c) {
                final terms =
                    '${c.name} ${c.code} ${c.dialCode} ${c.code == 'IN' ? 'India' : ''}';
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
                      onChanged: (value) => refresh(() {
                        query = value.trim().toLowerCase();
                      }),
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
                              final country = visible[index];
                              return ListTile(
                                leading: _flag(country),
                                title: Text(
                                  country.code == 'IN'
                                      ? 'India'
                                      : country.name ?? country.code!,
                                ),
                                trailing: Text(country.dialCode!),
                                selected: country.code == person.countryIso,
                                onTap: () => Navigator.pop(sheet, country),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    if (!mounted || choice == null || locked || person != selected) return;
    setState(() {
      person.countryIso = choice.code!;
      person.dialCode = choice.dialCode!;
    });
  }

  Widget buildPhoneField(int personIndex) {
    final person = peopleFields[personIndex];
    final country = CountryCode.tryFromCountryCode(person.countryIso);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: TextField(
        controller: person.phoneController,
        readOnly: locked,
        keyboardType: TextInputType.phone,
        onChanged: (value) => updateCountryFromNumber(value, personIndex),
        decoration: InputDecoration(
          labelText: 'Contact Number',
          floatingLabelBehavior: FloatingLabelBehavior.always,
          prefixIcon: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: locked ? null : () => _pickCountry(person),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.only(left: 14, right: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (country != null) ...[
                      _flag(country),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      person.dialCode,
                      semanticsLabel: 'Country code ${person.dialCode}',
                      style: Theme.of(context).textTheme.bodyLarge
                          ?.copyWith(color: AppColors.textPrimary),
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

  Widget buildPersonEditor(int index) {
    final person = peopleFields[index];
    final displayName = person.nameController.text.trim();
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.glassBorder),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  displayName.isEmpty ? 'Person ${index + 1}' : displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (peopleFields.length > 1)
                IconButton(
                  tooltip: 'Remove person',
                  onPressed: locked ? null : () => removePerson(index),
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
          buildField(
            label: 'Full Name',
            icon: Icons.person_outline,
            controller: person.nameController,
            textCapitalization: TextCapitalization.words,
            onChanged: () => setState(() {}),
          ),
          buildPhoneField(index),
          buildField(
            label: 'Designation',
            icon: Icons.work_outline,
            controller: person.designationController,
            textCapitalization: TextCapitalization.words,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final person = selected;
    final saveStyle = OutlinedButton.styleFrom(
      backgroundColor: Colors.transparent,
      foregroundColor: AppColors.accent,
      side: const BorderSide(color: AppColors.accent, width: 1.5),
      minimumSize: const Size(0, 52),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      elevation: 0,
    );
    final invalidEmail = CardParser.invalidEmail(widget.card.rawText);
    final next = peopleFields.indexWhere((p) => p.saved == null);
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Review Contact')),
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: AppColors.backgroundGradient,
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.file(
                      File(widget.imagePath),
                      width: double.infinity,
                      height: 210,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) {
                        return const Center(
                          child: Text('Image preview unavailable'),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 25),
                  const Text(
                    'Contact Details',
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: AppColors.glassGradient,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.glassBorder),
                    ),
                    child: Column(
                      children: [
                        if (peopleFields.length > 1) ...[
                          Container(
                            key: selectorKey,
                            child: DropdownButtonFormField<int>(
                              key: ObjectKey(person),
                              initialValue: selectedIndex,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Select person',
                                prefixIcon: Icon(Icons.people_outline),
                              ),
                              items: List.generate(peopleFields.length, (
                                index,
                              ) {
                                final entry = peopleFields[index];
                                final label = entry.label(index);
                                return DropdownMenuItem<int>(
                                  value: index,
                                  child: Text(
                                    entry.saved != null
                                        ? '$label · Saved'
                                        : entry.pending != null
                                        ? '$label · Retry'
                                        : label,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }),
                              onChanged: busy
                                  ? null
                                  : (value) {
                                      if (value != null) selectPerson(value);
                                    },
                            ),
                          ),
                          const SizedBox(height: 18),
                        ],
                        KeyedSubtree(
                          key: ObjectKey(person),
                          child: buildPersonEditor(selectedIndex),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: busy ? null : addPerson,
                            icon: const Icon(Icons.person_add_alt_1_outlined),
                            label: const Text('Add another person'),
                          ),
                        ),
                        buildField(
                          label: 'Company',
                          icon: Icons.business_outlined,
                          controller: person.companyController,
                          textCapitalization: TextCapitalization.words,
                        ),
                        if (invalidEmail.isNotEmpty &&
                            widget.card.email.isEmpty &&
                            person.saved == null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Text(
                              'Check the printed email “$invalidEmail”. Enter a corrected address or leave it blank to save by phone.',
                              style: const TextStyle(color: AppColors.accent),
                            ),
                          ),
                        buildField(
                          label: 'Email Address',
                          icon: Icons.email_outlined,
                          controller: person.emailController,
                          keyboardType: TextInputType.emailAddress,
                          maxLines: 2,
                        ),
                        buildField(
                          label: 'Website',
                          icon: Icons.language,
                          controller: person.websiteController,
                          keyboardType: TextInputType.url,
                        ),
                        buildField(
                          label: 'Address',
                          icon: Icons.location_on_outlined,
                          controller: person.addressController,
                          keyboardType: TextInputType.multiline,
                          maxLines: 4,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  ExpansionTile(
                    title: const Text('View Scanned Text'),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(15),
                        child: SelectableText(widget.card.rawText),
                      ),
                    ],
                  ),
                  const SizedBox(height: 25),
                  if (busy)
                    const Center(
                      child: CircularProgressIndicator(color: AppColors.accent),
                    )
                  else if (person.pending != null) ...[
                    Text(
                      '${person.pending!.name} is on your phone. Finish saving to My Contacts.',
                    ),
                    ElevatedButton(
                      onPressed: () => save(person.wantConnect),
                      child: const Text('Retry app save'),
                    ),
                  ] else if (person.saved != null) ...[
                    Text(
                      '${person.saved!.name} saved',
                      style: const TextStyle(
                        color: AppColors.accent,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (next >= 0)
                      ElevatedButton.icon(
                        icon: const Icon(Icons.person_outline),
                        label: Text(
                          'Review ${peopleFields[next].label(next)}',
                          overflow: TextOverflow.ellipsis,
                        ),
                        onPressed: () {
                          selectPerson(next);
                          final target = selectorKey.currentContext;
                          if (target != null) {
                            Scrollable.ensureVisible(
                              target,
                              duration: const Duration(milliseconds: 250),
                            );
                          }
                        },
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () => openConnection(person.saved!),
                            child: const Text('Connect'),
                          ),
                        ),
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Done'),
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    if (peopleFields.length > 1)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          'Saving only ${person.label(selectedIndex)}',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: saveStyle,
                            onPressed: () => save(false),
                            child: const Text('Save', maxLines: 1),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            style: saveStyle,
                            onPressed: () => save(true),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Save & Connect', maxLines: 1),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 25),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReviewPersonFields {
  _ReviewPersonFields(CardPerson person, CardModel card)
    : nameController = TextEditingController(text: person.name),
      phoneController = TextEditingController(text: person.phone),
      designationController = TextEditingController(text: person.designation),
      companyController = TextEditingController(text: card.company),
      emailController = TextEditingController(text: card.email),
      websiteController = TextEditingController(text: card.website),
      addressController = TextEditingController(text: card.address);

  String label(int index) {
    final name = nameController.text.trim();
    return name.isEmpty ? 'Person ${index + 1}' : name;
  }

  ContactModel? pending;
  ContactModel? saved;
  bool wantConnect = false;
  final TextEditingController companyController;
  final TextEditingController emailController;
  final TextEditingController websiteController;
  final TextEditingController addressController;
  final TextEditingController nameController;
  final TextEditingController phoneController;
  final TextEditingController designationController;
  String countryIso = 'IN';
  String dialCode = '+91';

  void dispose() {
    nameController.dispose();
    phoneController.dispose();
    designationController.dispose();
    companyController.dispose();
    emailController.dispose();
    websiteController.dispose();
    addressController.dispose();
  }
}
