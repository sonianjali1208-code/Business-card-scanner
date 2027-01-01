import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/country_phone_field.dart';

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
  final String scanStatus;

  const ReviewScreen({
    super.key,
    required this.card,
    required this.imagePath,
    this.scanStatus = '',
  });

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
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
              email: widget.card.email,
            ),
          ];
    peopleFields = detectedPeople
        .map((p) => _ReviewPersonFields(p, widget.card))
        .toList();
    if (peopleFields.length == 1 && widget.card.alternatePhone.isNotEmpty) {
      peopleFields.single.alternateController.load(widget.card.alternatePhone);
      peopleFields.single.showAlternate = true;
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
    var phone = person.phoneController.international;
    if (!person.phoneController.valid) {
      notify('Check the phone number for $name.');
      return null;
    }
    var alternate = person.alternateController.international;
    if (!person.alternateController.valid) {
      notify('Check the second mobile number.');
      return null;
    }
    if (phone.isEmpty) {
      phone = alternate;
      alternate = '';
    }
    final landline = person.landlineController.international;
    if (!person.landlineController.valid) {
      notify('Check the landline number and area code.');
      return null;
    }
    final keys = [
      phone,
      alternate,
      landline,
    ].where((n) => n.isNotEmpty).map(service.normalizePhone).toList();
    if (keys.toSet().length != keys.length) {
      notify('Use a different number in each field.');
      return null;
    }
    if (phone.isEmpty && landline.isEmpty && email.isEmpty) {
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
      alternatePhone: alternate,
      landline: landline,
      email: email,
      website: person.websiteController.text.trim(),
      address: person.addressController.text.trim(),
      createdAt: now,
      updatedAt: now,
    );
  }

  String _details(ContactModel entry) => [
    entry.name,
    entry.designation,
    entry.company,
    entry.phone,
    if (entry.alternatePhone.isNotEmpty) 'Mobile 2 · ${entry.alternatePhone}',
    if (entry.landline.isNotEmpty) 'Landline · ${entry.landline}',
    entry.email,
    entry.website,
    entry.address,
  ].where((s) => s.trim().isNotEmpty).join('\n');

  Future<ContactModel?> resolveDuplicate(ContactModel item) async {
    final local = await db.getContacts(item.userId);
    final (:matches, :deviceLabels) = await service.duplicates(item, local);
    if (!mounted || FirebaseAuth.instance.currentUser?.uid != item.userId) {
      return null;
    }
    final number = service.normalizePhone(item.phone);
    final secondary =
        number.isNotEmpty &&
        local.any(
          (p) =>
              p.hasSecondaryPerson &&
              service.normalizePhone(p.secondaryPhone) == number,
        );
    if (matches.isEmpty && !secondary) return item;
    // The original item represents "Save as new". A selected target needs a
    // second, explicit confirmation so a shared email cannot trigger a merge.
    final target = await showDialog<ContactModel>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Possible duplicate'),
        scrollable: true,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Scanned\n${_details(item)}'),
            const Divider(),
            if (secondary)
              const Text(
                'This number also appears under a second person on an older card. That entry will be kept.',
              ),
            if (matches.isNotEmpty)
              const Text('Select an existing contact to preview a merge.'),
            for (final match in matches)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  match.name.isEmpty ? 'Unnamed contact' : match.name,
                ),
                subtitle: Text(
                  [
                    if (match.phone.isNotEmpty) match.phone,
                    if (match.alternatePhone.isNotEmpty) match.alternatePhone,
                    if (match.landline.isNotEmpty)
                      'Landline · ${match.landline}',
                    if (match.email.isNotEmpty) match.email,
                    if (match.company.isNotEmpty) match.company,
                    match.id == null
                        ? 'Phone only'
                        : match.deviceContactId.isEmpty
                        ? 'My Contacts only'
                        : 'My Contacts + phone\n${deviceLabels[match.deviceContactId] ?? ""}',
                  ].join('\n'),
                ),
                trailing: const Icon(
                  Icons.chevron_right,
                  color: AppColors.accent,
                ),
                onTap: () => Navigator.pop(ctx, match),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, item),
            child: const Text('Save as new'),
          ),
        ],
      ),
    );
    if (target == null || identical(target, item) || !mounted) return target;
    final preview = service.merged(target, item);
    final approved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Merge contact?'),
        scrollable: true,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Existing\n${_details(target)}'),
            const Divider(),
            Text('After merge in My Contacts\n${_details(preview)}'),
            const SizedBox(height: 12),
            Text(
              target.deviceContactId.isEmpty
                  ? 'A new phone contact will be created.'
                  : 'Your phone keeps its existing details and adds new ones.',
            ),
            if (preview.notes != target.notes)
              const Text('Previous values will be kept in Notes.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Merge'),
          ),
        ],
      ),
    );
    return approved == true ? target : null;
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
        final target = await resolveDuplicate(item);
        if (target == null || !mounted || !sameUser()) return;
        if (identical(target, item)) {
          final ids = await service.saveToDevice(item);
          person.pending = item.copyWith(deviceContactId: ids.primaryId);
        } else {
          person.pending = await service.mergeOnDevice(target, item);
        }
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
      person.emailController.text = saved.email;
      person.nameController.text = saved.name;
      person.phoneController.load(saved.phone);
      person.alternateController.load(saved.alternatePhone);
      person.showAlternate = saved.alternatePhone.isNotEmpty;
      person.landlineController.load(saved.landline);
      person.companyController.text = saved.company;
      person.designationController.text = saved.designation;
      person.websiteController.text = saved.website;
      person.addressController.text = saved.address;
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
          CountryPhoneField(
            number: person.phoneController,
            readOnly: locked,
            label: person.showAlternate ? 'Primary mobile' : 'Mobile number',
          ),
          if (!locked &&
              (person.showAlternate ||
                  widget.card.phoneOptions.length > 1 ||
                  (person.phoneController.text.isEmpty &&
                      widget.card.phoneOptions.isNotEmpty)))
            PopupMenuButton<String>(
              tooltip: 'Choose primary mobile',
              onSelected: (number) {
                if (locked || selected != person) return;
                if (number == person.phoneController.international) return;
                setState(() {
                  if (person.showAlternate &&
                      number == person.alternateController.international) {
                    final oldPrimary = person.phoneController;
                    person.phoneController = person.alternateController;
                    person.alternateController = oldPrimary;
                  } else {
                    person.phoneController.load(number);
                  }
                });
              },
              itemBuilder: (_) {
                final current = person.phoneController.international;
                final choices = <String, String>{};
                for (final number in [
                  current,
                  person.alternateController.international,
                  if (!person.showAlternate ||
                      widget.card.phoneOptions.length > 2 ||
                      peopleFields.length > 1)
                    ...widget.card.phoneOptions,
                ]) {
                  final key = service.normalizePhone(number);
                  if (key.isNotEmpty) choices.putIfAbsent(key, () => number);
                }
                return [
                  for (final entry in choices.entries)
                    CheckedPopupMenuItem<String>(
                      checked: entry.key == service.normalizePhone(current),
                      value: entry.value,
                      child: Text(entry.value),
                    ),
                  if (choices.isEmpty)
                    const PopupMenuItem<String>(
                      enabled: false,
                      child: Text('Enter a mobile number'),
                    ),
                ];
              },
              child: const Padding(
                padding: EdgeInsets.only(bottom: 14),
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Choose primary mobile',
                        style: TextStyle(color: AppColors.accent),
                      ),
                    ),
                    Icon(Icons.arrow_drop_down, color: AppColors.accent),
                  ],
                ),
              ),
            ),
          if (person.showAlternate)
            CountryPhoneField(
              number: person.alternateController,
              readOnly: locked,
              label: 'Second mobile',
            )
          else if (!locked)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => person.showAlternate = true),
                icon: const Icon(Icons.add),
                label: const Text('Add second mobile'),
              ),
            ),
          CountryPhoneField(
            number: person.landlineController,
            readOnly: locked,
            label: 'Landline (with area code)',
          ),
          buildField(
            label: 'Designation',
            maxLines: 2,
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
                  if (widget.scanStatus.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        widget.scanStatus,
                        style: const TextStyle(color: AppColors.textSecondary),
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
                          maxLines: 2,
                          icon: Icons.business_outlined,
                          controller: person.companyController,
                          textCapitalization: TextCapitalization.words,
                        ),
                        if (invalidEmail.isNotEmpty &&
                            person.emailController.text.isEmpty &&
                            person.saved == null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Text(
                              'Check the printed email “$invalidEmail”. Enter a corrected address or leave it blank to save by phone.',
                              style: const TextStyle(color: AppColors.accent),
                            ),
                          ),
                        if (!locked &&
                            widget.card.emailOptions.isNotEmpty &&
                            (peopleFields.length > 1 ||
                                widget.card.emailOptions.length > 1))
                          PopupMenuButton<String>(
                            tooltip: 'Choose a scanned email',
                            onSelected: (value) => setState(
                              () => person.emailController.text = value,
                            ),
                            itemBuilder: (_) => [
                              for (final email in widget.card.emailOptions)
                                PopupMenuItem(value: email, child: Text(email)),
                              const PopupMenuItem(
                                value: '',
                                child: Text('Clear email'),
                              ),
                            ],
                            child: const Padding(
                              padding: EdgeInsets.only(bottom: 14, top: 4),
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Choose a scanned email',
                                      style: TextStyle(color: AppColors.accent),
                                    ),
                                  ),
                                  Icon(
                                    Icons.arrow_drop_down,
                                    color: AppColors.accent,
                                  ),
                                ],
                              ),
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
      phoneController = DialNumber(person.phone),
      landlineController = DialNumber(card.landline),
      designationController = TextEditingController(text: person.designation),
      companyController = TextEditingController(text: card.company),
      emailController = TextEditingController(text: person.email),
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
  DialNumber phoneController;
  DialNumber alternateController = DialNumber();
  final DialNumber landlineController;
  bool showAlternate = false;
  final TextEditingController designationController;

  void dispose() {
    nameController.dispose();
    phoneController.dispose();
    alternateController.dispose();
    landlineController.dispose();
    designationController.dispose();
    companyController.dispose();
    emailController.dispose();
    websiteController.dispose();
    addressController.dispose();
  }
}
