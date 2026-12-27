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

  late final TextEditingController nameController;
  late final TextEditingController companyController;
  late final TextEditingController designationController;
  late final TextEditingController phoneController;
  late final TextEditingController secondaryNameController;
  late final TextEditingController secondaryDesignationController;
  late final TextEditingController secondaryPhoneController;
  late final TextEditingController emailController;
  late final TextEditingController websiteController;
  late final TextEditingController addressController;

  @override
  void initState() {
    super.initState();

    nameController = TextEditingController(text: widget.card.name);

    companyController = TextEditingController(text: widget.card.company);

    designationController = TextEditingController(
      text: widget.card.designation,
    );

    phoneController = TextEditingController(text: widget.card.phone);
    secondaryNameController = TextEditingController();
    secondaryDesignationController = TextEditingController();
    secondaryPhoneController = TextEditingController();

    emailController = TextEditingController(text: widget.card.email);

    websiteController = TextEditingController(text: widget.card.website);

    addressController = TextEditingController(text: widget.card.address);
  }

  @override
  void dispose() {
    nameController.dispose();
    companyController.dispose();
    designationController.dispose();
    phoneController.dispose();
    secondaryNameController.dispose();
    secondaryDesignationController.dispose();
    secondaryPhoneController.dispose();
    emailController.dispose();
    websiteController.dispose();
    addressController.dispose();

    super.dispose();
  }

  final service = ContactService();
  final db = ContactsDatabase.instance;
  bool busy = false;
  ContactModel? pending;
  bool wantConnect = false;
  int priorityPerson = 1;
  String primaryCountryIso = 'IN';
  String primaryDialCode = '+91';
  String secondaryCountryIso = 'IN';
  String secondaryDialCode = '+91';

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
    if (digits.startsWith('00')) return '+${digits.substring(2)}';

    final nationalNumber = digits.startsWith('0')
        ? digits.substring(1)
        : digits;
    final normalizedDialCode = dialCode.startsWith('+')
        ? dialCode
        : '+$dialCode';
    return '$normalizedDialCode$nationalNumber';
  }

  void updateCountryFromNumber(String input, {required bool isSecondary}) {
    final value = input.trim();
    if (!value.startsWith('+') && !value.startsWith('00')) return;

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

      if (isSecondary) {
        if (secondaryCountryIso == isoCode) return;
        setState(() {
          secondaryCountryIso = isoCode;
          secondaryDialCode = dialCode;
        });
      } else {
        if (primaryCountryIso == isoCode) return;
        setState(() {
          primaryCountryIso = isoCode;
          primaryDialCode = dialCode;
        });
      }
      return;
    }
  }

  Future<void> save(bool connect) async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    final user = FirebaseAuth.instance.currentUser;
    if (user == null ||
        !user.emailVerified ||
        (pending != null && pending!.userId != user.uid)) {
      notify('Sign in with your verified account first.');
      return;
    }
    final now = DateTime.now().toUtc().toIso8601String();
    var item =
        pending ??
        ContactModel(
          userId: user.uid,
          name: nameController.text.trim(),
          company: companyController.text.trim(),
          designation: designationController.text.trim(),
          phone: internationalPhoneNumber(
            primaryDialCode,
            phoneController.text,
          ),
          secondaryName: secondaryNameController.text.trim(),
          secondaryDesignation: secondaryDesignationController.text.trim(),
          secondaryPhone: internationalPhoneNumber(
            secondaryDialCode,
            secondaryPhoneController.text,
          ),
          priorityPerson: priorityPerson,
          email: emailController.text.trim(),
          website: websiteController.text.trim(),
          address: addressController.text.trim(),
          createdAt: now,
          updatedAt: now,
        );
    if (item.name.isEmpty || (item.phone.isEmpty && item.email.isEmpty)) {
      notify('Enter a name and a phone number or email.');
      return;
    }
    if (item.secondaryPhone.isNotEmpty && item.secondaryName.isEmpty) {
      notify("Enter the second person's name for their phone number.");
      return;
    }
    if (item.email.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(item.email)) {
      notify('Check the email address.');
      return;
    }
    final digits = item.phone.replaceAll(RegExp(r'\D'), '');
    if (item.phone.isNotEmpty &&
        (digits.length < 7 ||
            digits.length > 15 ||
            !RegExp(r'^\+?[\d ().-]+$').hasMatch(item.phone))) {
      notify('Check the phone number.');
      return;
    }
    final secondaryDigits = item.secondaryPhone.replaceAll(RegExp(r'\D'), '');
    if (item.secondaryPhone.isNotEmpty &&
        (secondaryDigits.length < 7 ||
            secondaryDigits.length > 15 ||
            !RegExp(r'^\+?[\d ().-]+$').hasMatch(item.secondaryPhone))) {
      notify("Check the second person's phone number.");
      return;
    }
    if (item.priorityPerson == 2 && !item.hasSecondaryPerson) {
      notify('Add the optional second person before prioritizing them.');
      return;
    }
    setState(() {
      busy = true;
      wantConnect = connect;
    });
    bool sameUser() => FirebaseAuth.instance.currentUser?.uid == user.uid;
    bool completed = false;
    try {
      if (pending == null) {
        if (!await service.requestPermission()) {
          notify('Allow Contacts access in Settings to save on your phone.');
          return;
        }
        final local = await db.getContacts(user.uid);
        final duplicate =
            local.any(
              (c) =>
                  (item.phone.isNotEmpty &&
                      service.normalizePhone(c.phone) ==
                          service.normalizePhone(item.phone)) ||
                  (item.secondaryPhone.isNotEmpty &&
                      (service.normalizePhone(c.phone) ==
                              service.normalizePhone(item.secondaryPhone) ||
                          service.normalizePhone(c.secondaryPhone) ==
                              service.normalizePhone(item.secondaryPhone))) ||
                  (item.email.isNotEmpty &&
                      c.email.toLowerCase() == item.email.toLowerCase()),
            ) ||
            await service.isDuplicate(item);
        if (!mounted || !sameUser()) return;
        if (duplicate) {
          final proceed = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Possible duplicate'),
              content: const Text(
                'This phone number or email already exists. Save another copy?',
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
          if (proceed != true || !mounted || !sameUser()) return;
        }
      }
      if (item.deviceContactId.isEmpty ||
          (item.hasSecondaryPerson && item.secondaryDeviceContactId.isEmpty)) {
        final ids = await service.saveToDevice(item);
        item = item.copyWith(
          deviceContactId: ids.primaryId,
          secondaryDeviceContactId: ids.secondaryId,
        );
        pending = item;
      }
      if (!sameUser()) {
        notify('Phone contact saved. Sign back in to retry the app save.');
        return;
      }
      final id = await db.saveContact(item);
      completed = true;
      if (!mounted || !sameUser()) return;
      if (connect) {
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          backgroundColor: const Color(0xFF0C203B),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          builder: (_) =>
              ConnectSheet(contact: item.copyWith(id: id).priorityContact),
        );
      } else {
        notify('Saved to phone and My Contacts.');
      }
    } on PartialDeviceContactSaveException catch (error) {
      pending = item.copyWith(
        deviceContactId: error.primaryId,
        secondaryDeviceContactId: error.secondaryId,
      );
      notify(
        error.primaryId.isNotEmpty
            ? 'One person was saved on your phone. Tap Retry app save to finish the second person and My Contacts.'
            : 'Could not save the phone contacts. Please retry.',
      );
    } catch (error) {
      notify(
        completed
            ? 'Contact saved. Could not open connection options.'
            : pending != null
            ? 'Saved on phone. Retry saving in the app.'
            : 'Could not complete save. Check Contacts permission and try again.',
      );
    } finally {
      if (mounted) {
        if (completed) {
          Navigator.of(context).pop();
        } else {
          setState(() => busy = false);
        }
      }
    }
  }

  Widget buildField({
    required String label,
    required IconData icon,
    required TextEditingController controller,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: TextField(
        controller: controller,
        readOnly: busy || pending != null,
        keyboardType: keyboardType,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: AppColors.textPrimary),
        ),
      ),
    );
  }

  Widget buildPhoneField({
    required String label,
    required TextEditingController controller,
    required bool isSecondary,
  }) {
    final countryIso = isSecondary ? secondaryCountryIso : primaryCountryIso;

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: TextField(
        controller: controller,
        readOnly: busy || pending != null,
        keyboardType: TextInputType.phone,
        onChanged: (value) =>
            updateCountryFromNumber(value, isSecondary: isSecondary),
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(
            Icons.phone_outlined,
            color: AppColors.textPrimary,
          ),
          prefix: CountryCodePicker(
            key: ValueKey('$isSecondary-$countryIso'),
            initialSelection: countryIso,
            favorite: const ['+91', '+1', '+44'],
            showCountryOnly: false,
            showOnlyCountryWhenClosed: false,
            alignLeft: false,
            padding: EdgeInsets.zero,
            onChanged: (country) {
              setState(() {
                if (isSecondary) {
                  secondaryCountryIso = country.code ?? 'IN';
                  secondaryDialCode = country.dialCode ?? '+91';
                } else {
                  primaryCountryIso = country.code ?? 'IN';
                  primaryDialCode = country.dialCode ?? '+91';
                }
              });
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                  // Business Card Preview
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

                  // Glass Form
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: AppColors.glassGradient,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.glassBorder),
                    ),
                    child: Column(
                      children: [
                        buildField(
                          label: 'Full Name',
                          icon: Icons.person_outline,
                          controller: nameController,
                        ),
                        buildPhoneField(
                          label: 'Contact Number',
                          controller: phoneController,
                          isSecondary: false,
                        ),
                        buildField(
                          label: 'Designation',
                          icon: Icons.work_outline,
                          controller: designationController,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: TextField(
                            controller: secondaryNameController,
                            readOnly: busy || pending != null,
                            textCapitalization: TextCapitalization.words,
                            onChanged: (_) {
                              if (secondaryNameController.text.trim().isEmpty) {
                                priorityPerson = 1;
                              }
                              setState(() {});
                            },
                            decoration: const InputDecoration(
                              labelText: 'Full Name (optional)',
                              prefixIcon: Icon(Icons.person_add_alt_1_outlined),
                            ),
                          ),
                        ),
                        if (secondaryNameController.text.trim().isNotEmpty)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: ChoiceChip(
                              label: Text(
                                priorityPerson == 2
                                    ? 'Priority'
                                    : 'Set priority',
                              ),
                              selected: priorityPerson == 2,
                              onSelected: busy || pending != null
                                  ? null
                                  : (_) => setState(
                                      () => priorityPerson = priorityPerson == 2
                                          ? 1
                                          : 2,
                                    ),
                            ),
                          ),
                        buildPhoneField(
                          label: 'Contact Number',
                          controller: secondaryPhoneController,
                          isSecondary: true,
                        ),
                        buildField(
                          label: 'Designation',
                          icon: Icons.work_outline,
                          controller: secondaryDesignationController,
                        ),
                        buildField(
                          label: 'Company',
                          icon: Icons.business_outlined,
                          controller: companyController,
                        ),
                        buildField(
                          label: 'Email Address',
                          icon: Icons.email_outlined,
                          controller: emailController,
                          keyboardType: TextInputType.emailAddress,
                          maxLines: 2,
                        ),

                        buildField(
                          label: 'Website',
                          icon: Icons.language,
                          controller: websiteController,
                          keyboardType: TextInputType.url,
                        ),

                        buildField(
                          label: 'Address',
                          icon: Icons.location_on_outlined,
                          controller: addressController,
                          keyboardType: TextInputType.multiline,
                          maxLines: 4,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Original OCR Text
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
                  else if (pending != null) ...[
                    const Text(
                      'Saved on your phone. Retry before leaving to add it to My Contacts and history.',
                    ),
                    ElevatedButton(
                      onPressed: () => save(wantConnect),
                      child: const Text('Retry app save'),
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.accent,
                              side: const BorderSide(color: AppColors.accent),
                              minimumSize: const Size(0, 52),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: () => save(false),
                            child: const Text('Save', maxLines: 1),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.accent,
                              foregroundColor: const Color(0xFF0C203B),
                              minimumSize: const Size(0, 52),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: () => save(true),
                            child: const Text('Save & Connect', maxLines: 1),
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
