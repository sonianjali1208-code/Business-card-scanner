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

    final phone = normalizePhone(contact.phone);
    final email = contact.email.trim().toLowerCase();

    for (final existing in contacts) {
      if (phone.isNotEmpty) {
        final phoneExists = existing.phones.any(
          (item) => normalizePhone(item.number) == phone,
        );

        if (phoneExists) {
          return true;
        }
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

  // Save to original phone contacts
  Future<String> saveToDevice(ContactModel contact) async {
    final newContact = Contact(
      name: Name(first: contact.name.trim()),

      phones: [
        if (contact.phone.trim().isNotEmpty)
          Phone(number: contact.phone.trim()),
      ],

      emails: [
        if (contact.email.trim().isNotEmpty)
          Email(address: contact.email.trim()),
      ],

      organizations: [
        if (contact.company.trim().isNotEmpty ||
            contact.designation.trim().isNotEmpty)
          Organization(
            name: contact.company.trim(),
            jobTitle: contact.designation.trim(),
          ),
      ],

      websites: [
        if (contact.website.trim().isNotEmpty)
          Website(url: contact.website.trim()),
      ],

      addresses: [
        if (contact.address.trim().isNotEmpty)
          Address(street: contact.address.trim()),
      ],
    );

    return FlutterContacts.create(newContact);
  }
}
