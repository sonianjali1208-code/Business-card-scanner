import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/theme/app_colors.dart';
import 'contact_model.dart';
import 'connection_service.dart';

class ConnectSheet extends StatefulWidget {
  final ContactModel contact;

  const ConnectSheet({super.key, required this.contact});

  @override
  State<ConnectSheet> createState() => _ConnectSheetState();
}

class _ConnectSheetState extends State<ConnectSheet> {
  final ConnectionService service = ConnectionService();

  late final TextEditingController messageController;

  @override
  void initState() {
    super.initState();

    final senderName = FirebaseAuth.instance.currentUser?.displayName ?? '';

    messageController = TextEditingController(
      text: service.createMessage(widget.contact, senderName),
    );
  }

  @override
  void dispose() {
    messageController.dispose();
    super.dispose();
  }

  Future<void> openConnection(String type) async {
    final message = messageController.text.trim();

    if (message.isEmpty) {
      showMessage('Please enter a message.');
      return;
    }

    try {
      bool opened = false;

      switch (type) {
        case 'WhatsApp':
          opened = await service.openWhatsApp(widget.contact, message);
          break;

        case 'Email':
          opened = await service.openEmail(widget.contact, message);
          break;

        case 'SMS':
          opened = await service.openSms(widget.contact, message);
          break;
      }

      if (!mounted) return;

      if (!opened) {
        showMessage('Unable to open $type.');
      }
    } catch (e) {
      if (!mounted) return;

      showMessage('Unable to open $type. Please check your apps.');
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Widget connectionOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback? onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        gradient: AppColors.glassGradient,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: ListTile(
        enabled: onTap != null,
        leading: Icon(
          icon,
          color: onTap == null ? Colors.grey : color,
          size: 28,
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
        trailing: const Icon(
          Icons.arrow_forward_ios_rounded,
          color: AppColors.accent,
          size: 16,
        ),
        onTap: onTap,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final contact = widget.contact;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          22,
          16,
          22,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 45,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.white38,
                borderRadius: BorderRadius.circular(10),
              ),
            ),

            const SizedBox(height: 25),

            const Icon(
              Icons.check_circle_outline_rounded,
              color: AppColors.accent,
              size: 58,
            ),

            const SizedBox(height: 12),

            const Text(
              'Contact Saved!',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              'Connect with ${contact.name}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 16,
              ),
            ),

            const SizedBox(height: 22),

            TextField(
              controller: messageController,
              minLines: 4,
              maxLines: 8,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                labelText: 'Your Message',
                labelStyle: const TextStyle(color: AppColors.accent),
                filled: true,
                fillColor: const Color(0x12FFFFFF),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),

            const SizedBox(height: 24),

            connectionOption(
              icon: Icons.chat_outlined,
              title: 'WhatsApp',
              subtitle: contact.phone.isEmpty
                  ? 'Phone number unavailable'
                  : 'Send a WhatsApp message',
              color: const Color(0xFF25D366),
              onTap: contact.phone.isEmpty
                  ? null
                  : () => openConnection('WhatsApp'),
            ),

            connectionOption(
              icon: Icons.email_outlined,
              title: 'Email',
              subtitle: contact.email.isEmpty
                  ? 'Email unavailable'
                  : 'Send a professional email',
              color: AppColors.accent,
              onTap: contact.email.isEmpty
                  ? null
                  : () => openConnection('Email'),
            ),

            connectionOption(
              icon: Icons.sms_outlined,
              title: 'SMS',
              subtitle: contact.phone.isEmpty
                  ? 'Phone number unavailable'
                  : 'Send a text message',
              color: Colors.lightBlueAccent,
              onTap: contact.phone.isEmpty ? null : () => openConnection('SMS'),
            ),

            connectionOption(
              icon: Icons.public_rounded,
              title: 'Open Network',
              subtitle: 'Company integration coming soon',
              color: AppColors.accent,
              onTap: null,
            ),

            const SizedBox(height: 8),

            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text(
                'Skip for now',
                style: TextStyle(
                  color: AppColors.accent,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
