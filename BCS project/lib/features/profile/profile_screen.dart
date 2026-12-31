import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../auth/auth_service.dart';
import '../contacts/contacts_database.dart';
import 'profile_photo_editor.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.name,
    required this.photo,
    required this.radius,
  });
  final String name;
  final Uint8List? photo;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final initial = Center(
      child: Text(
        name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase(),
        style: TextStyle(
          fontSize: radius * .92,
          color: AppColors.buttonText,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
    return ClipOval(
      child: ColoredBox(
        color: AppColors.primary,
        child: SizedBox.square(
          dimension: radius * 2,
          child: photo == null
              ? initial
              : Image.memory(
                  photo!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => initial,
                ),
        ),
      ),
    );
  }
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.user});
  final User user;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with WidgetsBindingObserver {
  final _auth = AuthService();
  final _db = ContactsDatabase.instance;
  final _name = TextEditingController();
  final _address = TextEditingController();
  String? _pendingEmail;
  bool _refreshing = false;
  final _phone = TextEditingController();
  final _company = TextEditingController();
  final _role = TextEditingController();
  final _form = GlobalKey<FormState>();
  final _scroll = ScrollController();
  late final StreamSubscription<User?> _session;
  LocalProfile _saved = const LocalProfile();
  Uint8List? _photo;
  int _contacts = 0;
  int _scans = 0;
  bool _loading = true;
  bool _failed = false;
  bool _editing = false;
  bool _busy = false;
  String get _uid => widget.user.uid;
  bool get _active => mounted && _auth.currentUser?.uid == _uid;
  String get _displayName => (_auth.currentUser?.displayName ?? '').trim();
  String get _email => _auth.currentUser?.email ?? '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _session = _auth.authStateChanges.listen((user) {
      if (mounted && user?.uid != _uid) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    });
    _load();
    _refreshEmail(silent: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _pendingEmail != null) {
      _refreshEmail(silent: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _address.dispose();
    _session.cancel();
    for (final controller in [_name, _phone, _company, _role]) {
      controller.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await _db.getProfile(_uid);
      final contacts = await _db.getContactCount(_uid);
      final scans = await _db.getScanCount(_uid);
      if (!_active) return;
      setState(() {
        _saved = data;
        _contacts = contacts;
        _scans = scans;
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (!_active) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  void _message(String text) {
    if (!_active) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _edit() {
    _name.text = _displayName;
    _address.text = _email;
    _phone.text = _saved.phone;
    _company.text = _saved.company;
    _role.text = _saved.designation;
    _photo = _saved.photo;
    _scroll.jumpTo(0);
    setState(() => _editing = true);
  }

  void _cancel() {
    FocusScope.of(context).unfocus();
    setState(() {
      _editing = false;
      _photo = null;
    });
    _scroll.jumpTo(0);
  }

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            if (_photo != null)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Remove photo'),
                onTap: () {
                  setState(() => _photo = null);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
    if (source == null || !_active || !_editing) return;
    setState(() => _busy = true);
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 92,
        requestFullMetadata: false,
      );
      if (file == null || !_active) return;
      await _cropPhoto(await file.readAsBytes());
    } catch (_) {
      _message(
        'Could not open the photo. Check permissions or choose another image.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cropPhoto(Uint8List bytes) async {
    if (!mounted || !_active || !_editing) return;
    FocusScope.of(context).unfocus();
    final edited = await Navigator.push<Uint8List>(
      context,
      MaterialPageRoute(builder: (_) => ProfilePhotoEditor(bytes: bytes)),
    );
    if (edited != null && _active && _editing) {
      setState(() => _photo = edited);
    }
  }

  Future<bool> _confirmEmail(String address) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Change login email?'),
            content: Text(
              'Send a verification link to $address? Your login email stays $_email until you verify the new address.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Send link'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _refreshEmail({bool silent = false}) async {
    if (!_active || _refreshing || _busy) return;
    _refreshing = true;
    final before = _email;
    try {
      await _auth.currentUser!.reload();
      if (!_active) return;
      final changed = _email.toLowerCase() != before.toLowerCase();
      if (_editing && _address.text.trim() == before) _address.text = _email;
      setState(() {
        if (changed || _email.toLowerCase() == _pendingEmail?.toLowerCase()) {
          _pendingEmail = null;
        }
      });
      if (changed) {
        _message('Your login email is now $_email.');
      } else if (!silent) {
        _message('Open the link in your new inbox, then refresh again.');
      }
    } on FirebaseAuthException catch (e) {
      if ([
        'user-token-expired',
        'invalid-user-token',
        'requires-recent-login',
      ].contains(e.code)) {
        _message('Please log in again with your verified email.');
      } else if (!silent) {
        _message('Could not check your email. Try again.');
      }
    } catch (_) {
      if (!silent) _message('Could not check your email. Try again.');
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _save() async {
    if (_busy || !_active || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final name = _name.text.trim();
    final address = _address.text.trim();
    final changeEmail = address.toLowerCase() != _email.toLowerCase();
    if (changeEmail && !await _confirmEmail(address)) return;
    if (!_active || !_editing) return;
    final draft = LocalProfile(
      phone: _phone.text.trim(),
      company: _company.text.trim(),
      designation: _role.text.trim(),
      photo: _photo,
    );
    setState(() => _busy = true);
    var nameUpdated = false;
    try {
      if (name != _displayName) {
        await _auth.currentUser!.updateDisplayName(name);
        nameUpdated = true;
      }
      if (!_active) return;
      await _db.saveProfile(_uid, draft);
      if (!_active) return;
      _saved = draft;
      if (changeEmail) {
        try {
          await _auth.currentUser!.verifyBeforeUpdateEmail(address);
          if (!_active) return;
          _pendingEmail = address;
        } on FirebaseAuthException catch (e) {
          final reason = switch (e.code) {
            'requires-recent-login' =>
              'Log out, sign in again and retry the email change.',
            'invalid-email' => 'Check the new email address.',
            'email-already-in-use' => 'This email is already in use.',
            'too-many-requests' =>
              'Wait a while before requesting another link.',
            _ => 'Could not send the verification link. Please retry.',
          };
          _message('Other changes saved. $reason');
          return;
        } catch (_) {
          _message('Other changes saved. Try sending the email link again.');
          return;
        }
      }
      setState(() {
        _editing = false;
        _photo = null;
      });
      _scroll.jumpTo(0);
      _message(
        changeEmail
            ? 'Check $address for your verification link.'
            : 'Profile updated.',
      );
    } on FirebaseAuthException {
      _message(
        'Could not update your name. Check your connection and try again.',
      );
    } catch (_) {
      _message(
        nameUpdated
            ? 'Name updated. Retry to save your other details.'
            : 'Could not save your profile. Try again.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _accountAction({required bool logout}) async {
    if (!_active || _busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(logout ? 'Log out?' : 'Change password'),
        content: Text(
          logout
              ? 'Log out of this account on this phone?'
              : 'Send a password reset link to $_email? Open the link to choose your new password.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(logout ? 'Log out' : 'Send link'),
          ),
        ],
      ),
    );
    if (confirmed != true || !_active) return;
    setState(() => _busy = true);
    try {
      if (logout) {
        await _auth.logout();
      } else {
        await _auth.resetPassword(email: _email);
        _message('Check your inbox for the password reset link.');
      }
    } catch (_) {
      _message(
        logout
            ? 'Could not log out. Try again.'
            : 'Could not send the link. Please try again later.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _panel(List<Widget> children) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      gradient: AppColors.glassGradient,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: AppColors.glassBorder),
    ),
    child: Column(children: children),
  );

  Widget _stat(IconData icon, String label, int count) => Expanded(
    child: Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppColors.accent, size: 21),
            const SizedBox(width: 8),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$count',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 14),
        ),
      ],
    ),
  );

  Widget _detail(IconData icon, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        Icon(icon, color: AppColors.primary, size: 22),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value.isEmpty ? 'Not added' : value,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w500,
                  color: value.isEmpty
                      ? AppColors.textSecondary
                      : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _button(String label, IconData icon, VoidCallback action) => SizedBox(
    width: double.infinity,
    child: OutlinedButton.icon(
      onPressed: _busy ? null : action,
      icon: Icon(icon, size: 20),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        foregroundColor: AppColors.accent,
        side: const BorderSide(color: AppColors.accent, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
  );

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool last = false,
  }) {
    final phone = controller == _phone;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        readOnly: _busy,
        keyboardType: phone ? TextInputType.phone : TextInputType.text,
        textInputAction: last ? TextInputAction.done : TextInputAction.next,
        textCapitalization: phone
            ? TextCapitalization.none
            : TextCapitalization.words,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: AppColors.primary),
        ),
        validator: (value) {
          final text = value?.trim() ?? '';
          if (controller == _name && text.isEmpty) {
            return 'Enter your full name.';
          }
          if (phone && text.isNotEmpty) {
            final digits = text.replaceAll(RegExp(r'\D'), '').length;
            if (!RegExp(r'^\+?[0-9 ().-]+$').hasMatch(text) ||
                digits < 7 ||
                digits > 15) {
              return 'Enter a valid mobile number.';
            }
          }
          return null;
        },
      ),
    );
  }

  Widget _editor() => Form(
    key: _form,
    child: Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextButton.icon(
              onPressed: _busy ? null : _pickPhoto,
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(_photo == null ? 'Add photo' : 'Change photo'),
            ),
            if (_photo != null)
              TextButton.icon(
                onPressed: _busy ? null : () => _cropPhoto(_photo!),
                icon: const Icon(Icons.crop_rotate),
                label: const Text('Crop & Rotate'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _field(_name, 'Full name', Icons.person_outline),
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: TextFormField(
            controller: _address,
            readOnly: _busy,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Email address',
              helperText: 'Used for login. A new email needs verification.',
              helperMaxLines: 2,
              prefixIcon: Icon(Icons.email_outlined, color: AppColors.primary),
            ),
            validator: (value) =>
                RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                    .hasMatch(value?.trim() ?? '')
                ? null
                : 'Enter a valid email address.',
          ),
        ),
        _field(_phone, 'Mobile number', Icons.phone_outlined),
        _field(_company, 'Company', Icons.business_outlined),
        _field(_role, 'Designation', Icons.work_outline, last: true),
        const Text(
          'Your photo, mobile number, company and designation are saved on this device.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
        ),
        const SizedBox(height: 20),
        _button('Save changes', Icons.check_rounded, _save),
        TextButton(
          onPressed: _busy ? null : _cancel,
          child: const Text('Cancel'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final name = _displayName.isEmpty ? 'My account' : _displayName;
    return PopScope(
      canPop: !_busy && !_editing,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _editing && !_busy) _cancel();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_editing ? 'Edit profile' : 'My Profile'),
          leading: _editing
              ? IconButton(
                  tooltip: 'Cancel',
                  onPressed: _busy ? null : _cancel,
                  icon: const Icon(Icons.close),
                )
              : null,
          automaticallyImplyLeading: !_busy,
        ),
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: AppColors.backgroundGradient,
          ),
          child: SafeArea(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
                    children: [
                      SizedBox(
                        height: 4,
                        child: _busy ? const LinearProgressIndicator() : null,
                      ),
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.primary,
                              width: 1.5,
                            ),
                          ),
                          child: ProfileAvatar(
                            name: name,
                            photo: _editing ? _photo : _saved.photo,
                            radius: 46,
                          ),
                        ),
                      ),
                      if (_editing)
                        _editor()
                      else ...[
                        const SizedBox(height: 14),
                        Text(
                          name,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_auth.currentUser?.emailVerified == true) ...[
                              const Icon(
                                Icons.verified_rounded,
                                color: AppColors.accent,
                                size: 18,
                                semanticLabel: 'Verified email',
                              ),
                              const SizedBox(width: 6),
                            ],
                            Flexible(
                              child: Text(
                                _email,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_pendingEmail != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Verify $_pendingEmail to finish changing your login email.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppColors.accent),
                          ),
                          TextButton.icon(
                            onPressed: _busy ? null : () => _refreshEmail(),
                            icon: const Icon(Icons.refresh),
                            label: const Text('Check verification'),
                          ),
                        ],
                        const SizedBox(height: 22),
                        if (_failed)
                          _panel([
                            const Text(
                              'Could not load your profile on this phone.',
                            ),
                            TextButton(
                              onPressed: _busy
                                  ? null
                                  : () {
                                      setState(() => _loading = true);
                                      _load();
                                    },
                              child: const Text('Retry'),
                            ),
                          ])
                        else ...[
                          _panel([
                            Row(
                              children: [
                                _stat(
                                  Icons.contacts_outlined,
                                  'Saved contacts',
                                  _contacts,
                                ),
                                Container(
                                  width: 1,
                                  height: 44,
                                  color: AppColors.glassBorder,
                                ),
                                _stat(
                                  Icons.history_rounded,
                                  'Saved scans',
                                  _scans,
                                ),
                              ],
                            ),
                          ]),
                          const SizedBox(height: 18),
                          _panel([
                            _detail(
                              Icons.phone_outlined,
                              'Mobile number',
                              _saved.phone,
                            ),
                            const Divider(color: AppColors.glassBorder),
                            _detail(
                              Icons.business_outlined,
                              'Company',
                              _saved.company,
                            ),
                            const Divider(color: AppColors.glassBorder),
                            _detail(
                              Icons.work_outline,
                              'Designation',
                              _saved.designation,
                            ),
                            const SizedBox(height: 12),
                            _button('Edit profile', Icons.edit_outlined, _edit),
                          ]),
                        ],
                        const SizedBox(height: 16),
                        ListTile(
                          enabled: !_busy && _email.isNotEmpty,
                          leading: const Icon(
                            Icons.lock_outline,
                            color: AppColors.primary,
                          ),
                          title: const Text('Change password'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _accountAction(logout: false),
                        ),
                        ListTile(
                          enabled: !_busy,
                          leading: const Icon(
                            Icons.logout_rounded,
                            color: AppColors.error,
                          ),
                          title: const Text(
                            'Log out',
                            style: TextStyle(color: AppColors.error),
                          ),
                          onTap: () => _accountAction(logout: true),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
