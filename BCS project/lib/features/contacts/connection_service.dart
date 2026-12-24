import 'package:url_launcher/url_launcher.dart';

import 'contact_model.dart';

class ConnectionService {
  String createMessage(ContactModel contact, String senderName) {
    final signature = senderName.trim().isEmpty
        ? ''
        : '\n\nRegards,\n${senderName.trim()}';

    return 'Hello ${contact.name},\n\n'
        'It was a pleasure meeting you. '
        'I would love to stay connected and explore '
        'future business opportunities.'
        '$signature';
  }

  String formatWhatsAppNumber(String phone) {
    String number = phone.replaceAll(RegExp(r'\D'), '');

    if (!phone.trim().startsWith('+')) {
      if (number.length == 11 && number.startsWith('0')) {
        number = number.substring(1);
      }

      if (number.length == 10) {
        number = '91$number';
      }
    }

    return number;
  }

  Future<bool> openWhatsApp(ContactModel contact, String message) async {
    final number = formatWhatsAppNumber(contact.phone);

    if (number.length < 7 || number.length > 15) {
      return false;
    }

    final uri = Uri.https('wa.me', '/$number', {'text': message});

    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<bool> openEmail(ContactModel contact, String message) async {
    if (contact.email.trim().isEmpty) {
      return false;
    }

    final subject = Uri.encodeComponent('Great connecting with you');

    final body = Uri.encodeComponent(message);

    final uri = Uri(
      scheme: 'mailto',
      path: contact.email.trim(),
      query: 'subject=$subject&body=$body',
    );

    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<bool> openSms(ContactModel contact, String message) async {
    if (contact.phone.trim().isEmpty) {
      return false;
    }

    final uri = Uri(
      scheme: 'sms',
      path: contact.phone.trim(),
      query: 'body=${Uri.encodeComponent(message)}',
    );

    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<bool> makeCall(String phone) async {
    if (phone.trim().isEmpty) {
      return false;
    }

    final uri = Uri(scheme: 'tel', path: phone.trim());

    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
