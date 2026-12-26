import 'dart:io';

import 'package:material_ui/material_ui.dart';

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

  void notify(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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
          phone: phoneController.text.trim(),
          secondaryName: secondaryNameController.text.trim(),
          secondaryDesignation: secondaryDesignationController.text.trim(),
          secondaryPhone: secondaryPhoneController.text.trim(),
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
                        buildField(
                          label: 'Contact Number',
                          icon: Icons.phone_outlined,
                          controller: phoneController,
                          keyboardType: TextInputType.phone,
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
                        buildField(
                          label: 'Contact Number',
                          icon: Icons.phone_outlined,
                          controller: secondaryPhoneController,
                          keyboardType: TextInputType.phone,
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
