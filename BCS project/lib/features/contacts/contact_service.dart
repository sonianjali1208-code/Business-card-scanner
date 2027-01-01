import 'package:flutter_contacts/flutter_contacts.dart';

import 'contact_model.dart';

class ContactService {
  Future<bool> requestPermission() async {
    final status = await FlutterContacts.permissions.request(
      PermissionType.readWrite,
    );

    return status == PermissionStatus.granted;
  }

  // Normalize Indian phone numbers
  String normalizePhone(String phone) {
    String digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('00')) digits = digits.substring(2);
    if ((phone.trim().startsWith('+') || phone.trim().startsWith('00')) &&
        !digits.startsWith('91')) {
      return '+$digits';
    }

    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    }

    if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }

    return digits;
  }

  Set<String> _phoneKeys(ContactModel item) => {
    normalizePhone(item.phone),
    normalizePhone(item.alternatePhone),
    normalizePhone(item.landline),
  }..remove('');

  bool _matches(ContactModel a, ContactModel b) {
    return _phoneKeys(a).intersection(_phoneKeys(b)).isNotEmpty ||
        (a.email.trim().isNotEmpty &&
            a.email.trim().toLowerCase() == b.email.trim().toLowerCase());
  }

  bool _deviceMatches(Contact c, ContactModel item) {
    final numbers = _phoneKeys(item);
    final email = item.email.trim().toLowerCase();
    return c.phones.any((p) => numbers.contains(normalizePhone(p.number))) ||
        (email.isNotEmpty &&
            c.emails.any((e) => e.address.trim().toLowerCase() == email));
  }

  Future<({List<ContactModel> matches, Map<String, String> deviceLabels})>
  duplicates(ContactModel item, List<ContactModel> local) async {
    final devices = await FlutterContacts.getAll(
      properties: {ContactProperty.phone, ContactProperty.email},
    );
    final matches = matchDuplicates(item, local, devices);
    final ids = matches.map((m) => m.deviceContactId).toSet();
    final deviceLabels = <String, String>{
      for (final d in devices)
        if (d.id != null && ids.contains(d.id))
          d.id!: [
            d.displayName ?? '',
            d.phones.firstOrNull?.number ?? '',
            d.emails.firstOrNull?.address ?? '',
          ].where((v) => v.isNotEmpty).join(' · '),
    };
    return (matches: matches, deviceLabels: deviceLabels);
  }

  List<ContactModel> matchDuplicates(
    ContactModel item,
    List<ContactModel> local,
    List<Contact> devices,
  ) {
    final byId = {
      for (final d in devices)
        if ((d.id ?? '').isNotEmpty) d.id!: d,
    };
    final matching = devices
        .where((d) => byId.containsKey(d.id) && _deviceMatches(d, item))
        .toList();
    final results = <ContactModel>[];
    final used = <String>{};
    for (final row in local) {
      if (row.userId != item.userId) continue;
      var device = byId[row.deviceContactId];
      // A deleted or recycled device ID alone is not evidence of a match.
      if (device != null && !_deviceMatches(device, row)) device = null;
      if (!_matches(row, item) &&
          !(device != null && _deviceMatches(device, item))) {
        continue;
      }
      final candidates = matching.where((d) => _deviceMatches(d, row)).toList();
      if (device == null && candidates.isNotEmpty) {
        for (final d in candidates) {
          results.add(row.copyWith(deviceContactId: d.id));
          used.add(d.id!);
        }
      } else {
        results.add(row.copyWith(deviceContactId: device?.id ?? ''));
        if (device != null) used.add(device.id!);
      }
    }
    for (final d in matching) {
      if (used.contains(d.id)) continue;
      final mobile = d.phones
          .where(
            (p) =>
                p.label.label == PhoneLabel.mobile ||
                p.label.label == PhoneLabel.workMobile,
          )
          .toList();
      final work = d.phones
          .where((p) => p.label.label == PhoneLabel.work)
          .firstOrNull;
      results.add(
        ContactModel(
          userId: item.userId,
          deviceContactId: d.id!,
          name: d.displayName ?? '',
          phone:
              mobile.firstOrNull?.number ??
              (work == null ? d.phones.firstOrNull?.number ?? '' : ''),
          alternatePhone: mobile.skip(1).firstOrNull?.number ?? '',
          landline: work?.number ?? '',
          email: d.emails.firstOrNull?.address ?? '',
          createdAt: item.createdAt,
          updatedAt: item.updatedAt,
        ),
      );
    }
    return results;
  }

  ContactModel merged(ContactModel existing, ContactModel scan) {
    if (existing.userId != scan.userId) throw StateError('Different accounts');
    final notes = <String>[if (existing.notes.isNotEmpty) existing.notes];
    String combine(String label, String old, String fresh) {
      if (fresh.trim().isEmpty) return old;
      if (old.trim().isNotEmpty &&
          old.toLowerCase() != fresh.toLowerCase() &&
          !(label == 'phone' && normalizePhone(old) == normalizePhone(fresh))) {
        final previous = 'Previous $label: $old';
        if (!existing.notes.split('\n').contains(previous)) notes.add(previous);
      }
      return fresh;
    }

    final landline = combine('landline', existing.landline, scan.landline);
    final mobiles = <String, String>{};
    for (final value in [
      scan.phone,
      scan.alternatePhone,
      existing.phone,
      existing.alternatePhone,
    ]) {
      final key = normalizePhone(value);
      if (key.isNotEmpty && key != normalizePhone(landline)) {
        mobiles.putIfAbsent(key, () => value);
      }
    }
    for (final value in mobiles.values.skip(2)) {
      final previous = 'Previous phone: $value';
      if (!existing.notes.split('\n').contains(previous)) notes.add(previous);
    }
    return existing.copyWith(
      name: existing.name.trim().isEmpty ? scan.name : existing.name,
      phone: mobiles.values.firstOrNull ?? '',
      alternatePhone: mobiles.values.skip(1).firstOrNull ?? '',
      landline: landline,
      email: combine('email', existing.email, scan.email),
      designation: combine(
        'designation',
        existing.designation,
        scan.designation,
      ),
      company: combine('company', existing.company, scan.company),
      website: combine('website', existing.website, scan.website),
      address: combine('address', existing.address, scan.address),
      notes: notes.join('\n'),
      updatedAt: scan.updatedAt,
    );
  }

  Future<ContactModel> mergeOnDevice(
    ContactModel target,
    ContactModel scan,
  ) async {
    final result = merged(target, scan);
    if (target.deviceContactId.isEmpty) {
      final id = await FlutterContacts.create(
        _toDeviceContact(
          name: result.name,
          designation: result.designation,
          phone: result.phone,
          alternatePhone: result.alternatePhone,
          landline: result.landline,
          company: result.company,
          email: result.email,
          website: result.website,
          address: result.address,
        ),
      );
      return result.copyWith(deviceContactId: id);
    }
    final current = await FlutterContacts.get(
      target.deviceContactId,
      properties: {
        ContactProperty.name,
        ContactProperty.phone,
        ContactProperty.email,
        ContactProperty.organization,
        ContactProperty.website,
        ContactProperty.address,
      },
    );
    if (current == null || !_deviceMatches(current, target)) {
      throw StateError('Contact changed');
    }
    final updated = withDetails(current, result);
    if (updated != current) await FlutterContacts.update(updated);
    return result;
  }

  Contact withDetails(Contact current, ContactModel item) {
    final extra = _toDeviceContact(
      name: item.name,
      designation: item.designation,
      phone: item.phone,
      alternatePhone: item.alternatePhone,
      landline: item.landline,
      company: item.company,
      email: item.email,
      website: item.website,
      address: item.address,
    );
    String key(String? value) => (value ?? '').trim().toLowerCase();
    List<T> append<T>(List<T> old, List<T> more, String Function(T) identity) =>
        [
          ...old,
          for (final value in more)
            if (!old.any((v) => identity(v) == identity(value))) value,
        ];
    final phones = append(
      current.phones,
      extra.phones,
      (p) => normalizePhone(p.number),
    );
    final primary = normalizePhone(item.phone);
    final fixed = normalizePhone(item.landline);
    final preferred = phones.indexWhere(
      (p) => normalizePhone(p.number) == primary,
    );
    return current.copyWith(
      name: current.name ?? extra.name,
      phones: [
        for (var i = 0; i < phones.length; i++)
          phones[i].copyWith(
            isPrimary: preferred < 0 ? null : i == preferred,
            label: fixed.isNotEmpty && normalizePhone(phones[i].number) == fixed
                ? const Label(PhoneLabel.work)
                : null,
          ),
      ],
      emails: append(current.emails, extra.emails, (e) => key(e.address)),
      organizations: append(
        current.organizations,
        extra.organizations,
        (o) => '${key(o.name)}|${key(o.jobTitle)}',
      ),
      websites: append(current.websites, extra.websites, (w) => key(w.url)),
      addresses: append(
        current.addresses,
        extra.addresses,
        (a) => key(a.street ?? a.formatted),
      ),
    );
  }

  // Each person on a card becomes an independent entry in the phone Contacts app.
  Future<DeviceContactIds> saveToDevice(ContactModel contact) async {
    var primaryId = contact.deviceContactId;
    var secondaryId = contact.secondaryDeviceContactId;

    try {
      if (primaryId.isEmpty) {
        primaryId = await FlutterContacts.create(
          _toDeviceContact(
            name: contact.name,
            designation: contact.designation,
            phone: contact.phone,
            alternatePhone: contact.alternatePhone,
            landline: contact.landline,
            company: contact.company,
            email: contact.email,
            website: contact.website,
            address: contact.address,
          ),
        );
      }
      if (contact.hasSecondaryPerson && secondaryId.isEmpty) {
        secondaryId = await FlutterContacts.create(
          _toDeviceContact(
            name: contact.secondaryName,
            designation: contact.secondaryDesignation,
            phone: contact.secondaryPhone,
            company: contact.company,
            // The email/address printed on the card may belong to the company or
            // first person, so we keep those shared card fields on the primary.
          ),
        );
      }
      return DeviceContactIds(primaryId: primaryId, secondaryId: secondaryId);
    } catch (error) {
      throw PartialDeviceContactSaveException(
        primaryId: primaryId,
        secondaryId: secondaryId,
        cause: error,
      );
    }
  }

  Contact _toDeviceContact({
    required String name,
    required String designation,
    required String phone,
    String alternatePhone = '',
    String landline = '',
    required String company,
    String email = '',
    String website = '',
    String address = '',
  }) {
    return Contact(
      name: Name(first: name.trim()),
      phones: [
        if (phone.trim().isNotEmpty)
          Phone(number: phone.trim(), isPrimary: true),
        if (alternatePhone.trim().isNotEmpty &&
            normalizePhone(alternatePhone) != normalizePhone(phone))
          Phone(number: alternatePhone.trim()),
        if (landline.trim().isNotEmpty)
          Phone(number: landline.trim(), label: const Label(PhoneLabel.work)),
      ],
      emails: [if (email.trim().isNotEmpty) Email(address: email.trim())],
      organizations: [
        if (company.trim().isNotEmpty || designation.trim().isNotEmpty)
          Organization(name: company.trim(), jobTitle: designation.trim()),
      ],
      websites: [if (website.trim().isNotEmpty) Website(url: website.trim())],
      addresses: [
        if (address.trim().isNotEmpty) Address(street: address.trim()),
      ],
    );
  }
}

class DeviceContactIds {
  const DeviceContactIds({required this.primaryId, required this.secondaryId});

  final String primaryId;
  final String secondaryId;
}

class PartialDeviceContactSaveException implements Exception {
  const PartialDeviceContactSaveException({
    required this.primaryId,
    required this.secondaryId,
    required this.cause,
  });

  final String primaryId;
  final String secondaryId;
  final Object cause;
}
