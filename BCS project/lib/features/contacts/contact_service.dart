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

    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    }

    if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }

    return digits;
  }

  // Check duplicate contacts
  Future<bool> isDuplicate(ContactModel contact) async {
    final contacts = await FlutterContacts.getAll(
      properties: {ContactProperty.phone, ContactProperty.email},
    );

    final phones = {
      normalizePhone(contact.phone),
      normalizePhone(contact.secondaryPhone),
    }..remove('');
    final email = contact.email.trim().toLowerCase();

    for (final existing in contacts) {
      if (existing.phones.any(
        (item) => phones.contains(normalizePhone(item.number)),
      )) {
        return true;
      }

      if (email.isNotEmpty) {
        final emailExists = existing.emails.any(
          (item) => item.address.trim().toLowerCase() == email,
        );

        if (emailExists) {
          return true;
        }
      }
    }

    return false;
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
    required String company,
    String email = '',
    String website = '',
    String address = '',
  }) {
    return Contact(
      name: Name(first: name.trim()),
      phones: [if (phone.trim().isNotEmpty) Phone(number: phone.trim())],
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
