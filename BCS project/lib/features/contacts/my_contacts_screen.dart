import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/country_phone_field.dart';
import 'contact_model.dart';
import 'contacts_database.dart';
import 'connection_service.dart';

class MyContactsScreen extends StatefulWidget {
  const MyContactsScreen({super.key});

  @override
  State<MyContactsScreen> createState() => _MyContactsScreenState();
}

class _MyContactsScreenState extends State<MyContactsScreen> {
  final _database = ContactsDatabase.instance;
  final _connectionService = ConnectionService();
  final _searchController = TextEditingController();
  List<ContactModel> _contacts = [];
  bool _loading = true;
  bool _favouritesOnly = false;
  String? _error;
  int _requestNumber = 0;

  String? get _userId => FirebaseAuth.instance.currentUser?.uid;

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadContacts() async {
    final request = ++_requestNumber;
    final userId = _userId;
    if (userId == null) {
      if (mounted) {
        setState(() {
          _contacts = [];
          _loading = false;
          _error = 'Sign in to see your saved contacts.';
        });
      }
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final query = _searchController.text.trim();
      final contacts = query.isEmpty
          ? await _database.getContacts(userId)
          : await _database.searchContacts(userId, query);
      if (!mounted || request != _requestNumber || userId != _userId) return;
      setState(() {
        _contacts = contacts;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || request != _requestNumber) return;
      setState(() {
        _error = 'Could not load contacts. Tap retry to try again.';
        _loading = false;
      });
    }
  }

  List<ContactModel> get _visibleContacts => _favouritesOnly
      ? _contacts.where((contact) => contact.isFavourite).toList()
      : _contacts;

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _toggleFavourite(ContactModel contact) async {
    final userId = _userId;
    final id = contact.id;
    if (userId == null || id == null) return;
    try {
      await _database.toggleFavourite(id, userId, !contact.isFavourite);
      await _loadContacts();
    } catch (_) {
      _message('Could not update favourite. Please try again.');
    }
  }

  Future<void> _deleteContact(ContactModel contact) async {
    final userId = _userId;
    final id = contact.id;
    if (userId == null || id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove from My Contacts?'),
        content: const Text(
          'This removes the entry from this app. The contact in your phone Contacts app will remain.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || userId != _userId) return;
    try {
      await _database.deleteContact(id, userId);
      await _loadContacts();
      _message('Removed from My Contacts.');
    } catch (_) {
      _message('Could not remove this contact. Please try again.');
    }
  }

  Future<void> _editContact(ContactModel contact) async {
    final name = TextEditingController(text: contact.name);
    final company = TextEditingController(text: contact.company);
    final designation = TextEditingController(text: contact.designation);
    final phone = DialNumber(contact.phone);
    final alternatePhone = DialNumber(contact.alternatePhone);
    final landline = DialNumber(contact.landline);
    final secondaryName = TextEditingController(text: contact.secondaryName);
    final secondaryDesignation = TextEditingController(
      text: contact.secondaryDesignation,
    );
    final secondaryPhone = DialNumber(contact.secondaryPhone);
    final email = TextEditingController(text: contact.email);
    final website = TextEditingController(text: contact.website);
    final address = TextEditingController(text: contact.address);
    final category = TextEditingController(text: contact.category);
    final notes = TextEditingController(text: contact.notes);
    var priorityPerson = contact.priorityPerson;

    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit Contact'),
        content: StatefulBuilder(
          builder: (dialogContext, setDialogState) => SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _editField(name, 'Full Name'),
                  _editField(company, 'Company'),
                  _editField(designation, 'Designation'),
                  CountryPhoneField(number: phone, label: 'Primary mobile'),
                  CountryPhoneField(
                    number: alternatePhone,
                    label: 'Second mobile',
                  ),
                  CountryPhoneField(number: landline, label: 'Landline'),
                  const SizedBox(height: 4),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Second person (optional)'),
                  ),
                  _editField(
                    secondaryName,
                    'Second Full Name',
                    onChanged: () => setDialogState(() {}),
                  ),
                  _editField(secondaryDesignation, 'Second Designation'),
                  CountryPhoneField(
                    number: secondaryPhone,
                    label: 'Second Phone',
                  ),
                  if (secondaryName.text.trim().isNotEmpty) ...[
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Prioritize for connection'),
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text(
                            name.text.trim().isEmpty
                                ? 'Person 1'
                                : name.text.trim(),
                          ),
                          selected: priorityPerson == 1,
                          onSelected: (_) =>
                              setDialogState(() => priorityPerson = 1),
                        ),
                        ChoiceChip(
                          label: Text(secondaryName.text.trim()),
                          selected: priorityPerson == 2,
                          onSelected: (_) =>
                              setDialogState(() => priorityPerson = 2),
                        ),
                      ],
                    ),
                  ],
                  _editField(
                    email,
                    'Email',
                    keyboardType: TextInputType.emailAddress,
                  ),
                  _editField(website, 'Website'),
                  _editField(address, 'Address', maxLines: 3),
                  _editField(category, 'Category'),
                  _editField(notes, 'Notes', maxLines: 3),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if ([
                phone,
                alternatePhone,
                landline,
                secondaryPhone,
              ].any((n) => !n.valid && n.changed)) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(
                    content: Text('Check the country codes and phone numbers.'),
                  ),
                );
                return;
              }
              if (name.text.trim().isEmpty ||
                  (phone.text.trim().isEmpty &&
                      alternatePhone.text.trim().isEmpty &&
                      landline.text.trim().isEmpty &&
                      email.text.trim().isEmpty)) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(
                    content: Text('Enter a name and a phone number or email.'),
                  ),
                );
                return;
              }
              if (secondaryPhone.text.trim().isNotEmpty &&
                  secondaryName.text.trim().isEmpty) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Enter the second person name for this phone.',
                    ),
                  ),
                );
                return;
              }
              if (priorityPerson == 2 && secondaryName.text.trim().isEmpty) {
                priorityPerson = 1;
              }
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Save changes'),
          ),
        ],
      ),
    );

    if (save == true && mounted && contact.userId == _userId) {
      try {
        await _database.updateContact(
          contact.copyWith(
            name: name.text.trim(),
            company: company.text.trim(),
            designation: designation.text.trim(),
            phone: phone.text.trim().isEmpty
                ? alternatePhone.edited
                : phone.edited,
            alternatePhone: phone.text.trim().isEmpty
                ? ''
                : alternatePhone.edited,
            landline: landline.edited,
            secondaryName: secondaryName.text.trim(),
            secondaryDesignation: secondaryDesignation.text.trim(),
            secondaryPhone: secondaryPhone.edited,
            priorityPerson: priorityPerson,
            email: email.text.trim(),
            website: website.text.trim(),
            address: address.text.trim(),
            category: category.text.trim().isEmpty
                ? 'Other'
                : category.text.trim(),
            notes: notes.text.trim(),
            updatedAt: DateTime.now().toUtc().toIso8601String(),
          ),
        );
        await _loadContacts();
        _message('Contact updated in My Contacts.');
      } catch (_) {
        _message('Could not save changes. Please try again.');
      }
    }
    for (final controller in [
      name,
      company,
      designation,
      phone,
      alternatePhone,
      landline,
      secondaryName,
      secondaryDesignation,
      secondaryPhone,
      email,
      website,
      address,
      category,
      notes,
    ]) {
      controller.dispose();
    }
  }

  Widget _editField(
    TextEditingController controller,
    String label, {
    TextInputType? keyboardType,
    int maxLines = 1,
    VoidCallback? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        onChanged: onChanged == null ? null : (_) => onChanged(),
        maxLines: maxLines,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }

  Future<void> _runConnection(
    String label,
    Future<bool> Function() action,
  ) async {
    try {
      if (!await action()) _message('Could not open $label on this device.');
    } catch (_) {
      _message('Could not open $label on this device.');
    }
  }

  void _showDetails(ContactModel contact) {
    final sender = FirebaseAuth.instance.currentUser?.displayName ?? '';
    final priorityContact = contact.priorityContact;
    final message = _connectionService.createMessage(priorityContact, sender);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0C203B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.white38,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: AppColors.accent,
                    child: Text(
                      priorityContact.name.trim().isEmpty
                          ? '?'
                          : priorityContact.name.trim()[0].toUpperCase(),
                      style: const TextStyle(
                        color: Color(0xFF0C203B),
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          priorityContact.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (contact.company.isNotEmpty ||
                            priorityContact.designation.isNotEmpty)
                          Text(
                            [
                              priorityContact.designation,
                              contact.company,
                            ].where((value) => value.isNotEmpty).join(' • '),
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: contact.isFavourite
                        ? 'Remove favourite'
                        : 'Add favourite',
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _toggleFavourite(contact);
                    },
                    icon: Icon(
                      contact.isFavourite ? Icons.star : Icons.star_border,
                      color: AppColors.accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (contact.hasSecondaryPerson) ...[
                _detailLine(
                  Icons.person_outline,
                  'Person 1: ${contact.name}${contact.designation.isEmpty ? '' : ' • ${contact.designation}'}',
                ),
                _detailLine(Icons.phone_outlined, contact.phone),
                _detailLine(
                  Icons.person_outline,
                  'Person 2: ${contact.secondaryName}${contact.secondaryDesignation.isEmpty ? '' : ' • ${contact.secondaryDesignation}'}',
                ),
                _detailLine(Icons.phone_outlined, contact.secondaryPhone),
              ] else
                _detailLine(Icons.phone_outlined, contact.phone),
              if (contact.alternatePhone.isNotEmpty)
                _detailLine(
                  Icons.phone_android,
                  'Second mobile · ${contact.alternatePhone}',
                ),
              if (contact.landline.isNotEmpty)
                _detailLine(
                  Icons.phone_outlined,
                  'Landline · ${contact.landline}',
                ),
              _detailLine(Icons.email_outlined, contact.email),
              _detailLine(Icons.language_outlined, contact.website),
              _detailLine(Icons.location_on_outlined, contact.address),
              _detailLine(Icons.label_outline, contact.category),
              if (contact.notes.isNotEmpty)
                _detailLine(Icons.notes_outlined, contact.notes),
              const SizedBox(height: 18),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (priorityContact.phone.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () => _runConnection(
                        'phone',
                        () =>
                            _connectionService.makeCall(priorityContact.phone),
                      ),
                      icon: const Icon(Icons.call_outlined),
                      label: const Text('Call'),
                    ),
                  if (priorityContact.alternatePhone.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () => _runConnection(
                        'phone',
                        () => _connectionService.makeCall(
                          priorityContact.alternatePhone,
                        ),
                      ),
                      icon: const Icon(Icons.phone_android),
                      label: const Text('Call mobile 2'),
                    ),
                  if (priorityContact.landline.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () => _runConnection(
                        'phone',
                        () => _connectionService.makeCall(
                          priorityContact.landline,
                        ),
                      ),
                      icon: const Icon(Icons.phone_outlined),
                      label: const Text('Call landline'),
                    ),
                  if (priorityContact.phone.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () => _runConnection(
                        'WhatsApp',
                        () => _connectionService.openWhatsApp(
                          priorityContact,
                          message,
                        ),
                      ),
                      icon: const Icon(Icons.chat_outlined),
                      label: const Text('WhatsApp'),
                    ),
                  if (priorityContact.email.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () => _runConnection(
                        'email',
                        () => _connectionService.openEmail(
                          priorityContact,
                          message,
                        ),
                      ),
                      icon: const Icon(Icons.email_outlined),
                      label: const Text('Email'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _editContact(contact);
                    },
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _deleteContact(contact);
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Remove'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailLine(IconData icon, String value) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.accent, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(color: Colors.white, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }

  Widget _contactTile(ContactModel contact) {
    final subtitle = [
      contact.company,
      contact.priorityDesignation,
      if (contact.hasSecondaryPerson) '2 people',
      contact.priorityPhone.isNotEmpty
          ? contact.priorityPhone
          : contact.landline,
    ].where((value) => value.trim().isNotEmpty).join(' • ');
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        gradient: AppColors.glassGradient,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
        leading: CircleAvatar(
          backgroundColor: AppColors.accent,
          child: Text(
            contact.priorityName.trim().isEmpty
                ? '?'
                : contact.priorityName.trim()[0].toUpperCase(),
            style: const TextStyle(
              color: Color(0xFF0C203B),
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        title: Text(
          contact.priorityName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          subtitle.isEmpty ? contact.email : subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        trailing: IconButton(
          tooltip: contact.isFavourite ? 'Remove favourite' : 'Add favourite',
          onPressed: () => _toggleFavourite(contact),
          icon: Icon(
            contact.isFavourite ? Icons.star : Icons.star_border,
            color: AppColors.accent,
          ),
        ),
        onTap: () => _showDetails(contact),
      ),
    );
  }

  Widget _emptyState() {
    final hasSearch = _searchController.text.trim().isNotEmpty;
    final title = _favouritesOnly
        ? 'No favourite contacts yet'
        : hasSearch
        ? 'No contacts found'
        : 'Your contacts will appear here';
    final subtitle = _favouritesOnly
        ? 'Tap the star beside a contact to add it here.'
        : hasSearch
        ? 'Try another name, company, phone or email.'
        : 'Scan a business card and save it to My Contacts.';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _favouritesOnly ? Icons.star_border : Icons.contacts_outlined,
              size: 62,
              color: AppColors.accent,
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleContacts = _visibleContacts;
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Contacts'),
        actions: [
          IconButton(
            tooltip: 'Refresh contacts',
            onPressed: _loadContacts,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => _loadContacts(),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search name, company, phone or email',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              _searchController.clear();
                              _loadContacts();
                            },
                            icon: const Icon(Icons.close),
                          ),
                    filled: true,
                    fillColor: const Color(0x15FFFFFF),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${visibleContacts.length} ${visibleContacts.length == 1 ? 'contact' : 'contacts'}',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    FilterChip(
                      selected: _favouritesOnly,
                      label: const Text('Favourites'),
                      avatar: Icon(
                        _favouritesOnly ? Icons.star : Icons.star_border,
                        color: AppColors.accent,
                        size: 18,
                      ),
                      onSelected: (value) =>
                          setState(() => _favouritesOnly = value),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _loading
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.accent,
                        ),
                      )
                    : _error != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white),
                            ),
                            const SizedBox(height: 10),
                            TextButton(
                              onPressed: _loadContacts,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      )
                    : visibleContacts.isEmpty
                    ? _emptyState()
                    : RefreshIndicator(
                        onRefresh: _loadContacts,
                        color: AppColors.accent,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                          itemCount: visibleContacts.length,
                          itemBuilder: (context, index) =>
                              _contactTile(visibleContacts[index]),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
