import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/company_logo.dart';
import '../../shared/widgets/scanner_logo.dart';
import '../auth/auth_service.dart';
import '../contacts/contacts_database.dart';
import '../profile/profile_screen.dart';
import '../history/history_screen.dart';
import '../scanner/image_service.dart';
import '../scanner/card_image_editor.dart';
import '../scanner/ocr_service.dart';
import '../scanner/card_scan_service.dart';
import '../scanner/review_screen.dart';
import '../contacts/my_contacts_screen.dart';
import '../scanner/ai_card_extractor.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AuthService authService = AuthService();

  int selectedIndex = 0;
  int recentRevision = 0;
  final ImageService imageService = ImageService();

  final OcrService ocrService = OcrService();
  final AiCardExtractor aiCardExtractor = AiCardExtractor();

  bool isScanning = false;
  bool checkingGemini = false;

  Future<void> checkGemini() async {
    if (!AiCardExtractor.enabled || checkingGemini || isScanning) return;
    setState(() => checkingGemini = true);
    String result;
    try {
      final ok = await aiCardExtractor.verify();
      result = ok
          ? 'Verified. Gemini matched both names and emails on the sample card.'
          : 'Gemini responded, but the sample names and emails did not match.';
    } catch (error) {
      final reason = await AiCardExtractor.verificationFailure(error);
      result = 'Check failed. $reason. You can still scan locally.';
    }
    if (!mounted) return;
    setState(() => checkingGemini = false);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Gemini check'),
        content: Text('$result\n\nModel: ${AiCardExtractor.modelName}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  LocalProfile? _profile;
  int _profileRequest = 0;

  @override
  void initState() {
    super.initState();
    _refreshProfile();
  }

  Future<void> _refreshProfile() async {
    final uid = authService.currentUser?.uid;
    final request = ++_profileRequest;
    if (uid == null) return;
    try {
      final data = await ContactsDatabase.instance.getProfile(uid);
      if (mounted &&
          request == _profileRequest &&
          authService.currentUser?.uid == uid) {
        setState(() => _profile = data);
      }
    } catch (_) {
      // Keep the initial visible if the local photo is unavailable.
      if (mounted && request == _profileRequest) {
        setState(() => _profile = null);
      }
    }
  }

  Future<void> openProfile() async {
    final user = authService.currentUser;
    if (isScanning || selectedIndex != 0 || user == null) return;
    setState(() => selectedIndex = 3);
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProfileScreen(user: user)),
    );
    if (!mounted) return;
    setState(() => selectedIndex = 0);
    await _refreshProfile();
  }

  String get userName {
    final name = authService.currentUser?.displayName;

    if (name == null || name.trim().isEmpty) {
      return 'User';
    }

    return name.trim().split(' ').first;
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> logoutUser() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Logout'),
          content: const Text('Are you sure you want to logout?'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context, true);
              },
              child: const Text(
                'Logout',
                style: TextStyle(color: AppColors.error),
              ),
            ),
          ],
        );
      },
    );

    if (confirm != true || !mounted) return;

    try {
      await authService.logout();
    } catch (e) {
      if (mounted) {
        showMessage('Unable to logout. Please try again.');
      }
    }
  }

  Future<void> openHistory() async {
    if (isScanning) return;
    setState(() => selectedIndex = 2);
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const HistoryScreen()),
    );
    if (!mounted) return;
    setState(() {
      selectedIndex = 0;
      recentRevision++;
    });
  }

  Future<void> openMyContacts() async {
    setState(() {
      selectedIndex = 1;
    });

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const MyContactsScreen()),
    );

    if (mounted) {
      setState(() {
        selectedIndex = 0;
        recentRevision++;
      });
    }
  }

  Future<void> scanCard({required bool fromCamera}) async {
    if (isScanning) return;
    Directory? editDirectory;
    File? editedFile;

    setState(() {
      isScanning = true;
    });

    try {
      final image = fromCamera
          ? await imageService.captureCard()
          : await imageService.pickFromGallery();

      if (image == null || !mounted) return;

      final edit = await Navigator.push<CardEdit>(
        context,
        MaterialPageRoute(
          builder: (_) => CardImageEditor(imagePath: image.path),
        ),
      );
      if (!mounted || edit == null) return;

      // OCR and Review must use the same photo. Only edited copies are temporary.
      var scanPath = image.path;
      final bytes = edit.png;
      if (bytes != null) {
        editDirectory = await Directory.systemTemp.createTemp('card_scan_');
        editedFile = File('${editDirectory.path}/card.png');
        await editedFile.writeAsBytes(bytes, flush: true);
        scanPath = editedFile.path;
      }
      if (!mounted) return;
      final extractedText = await ocrService.extractText(scanPath);

      if (!mounted) return;

      if (extractedText.isEmpty) {
        showMessage('No text detected. Please try a clearer image.');
        return;
      }

      final allowCloud =
          AiCardExtractor.enabled &&
          await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Use Gemini for this card?'),
                  content: const Text(
                    'Gemini sends the scanned text, including contact details, '
                    'to Google. Only continue if you have permission to share it.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Send to Gemini'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Keep on device'),
                    ),
                  ],
                ),
              ) ==
              true;
      if (!mounted) return;
      final result = await CardScanService(aiCardExtractor)
          .parse(extractedText, allowCloud: allowCloud);
      if (!mounted) return;

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ReviewScreen(
            card: result.card,
            imagePath: scanPath,
            scanStatus: result.status,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        showMessage('Unable to scan card. Check permissions and try again.');
      }
    } finally {
      if (editDirectory != null) {
        try {
          if (editedFile != null) {
            await FileImage(editedFile).evict();
            if (await editedFile.exists()) await editedFile.delete();
          }
          await editDirectory.delete();
        } on FileSystemException {
          debugPrint('Could not clear the temporary card image.');
        }
      }
      if (mounted) {
        setState(() {
          isScanning = false;
          recentRevision++;
        });
      }
    }
  }

  Widget _scanButton({required bool fromCamera}) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: AppColors.textPrimary,
          iconColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary, width: 1.5),
          minimumSize: const Size(0, 55),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        onPressed: isScanning ? null : () => scanCard(fromCamera: fromCamera),
        icon: Icon(
          fromCamera ? Icons.camera_alt_outlined : Icons.image_outlined,
          size: 26,
        ),
        label: Text(fromCamera ? 'Scan Business Card' : 'Import from Gallery'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Company Branding

                Row(
                  children: [
                    const Expanded(
                      child: CompanyLogo(logoSize: 48, fontSize: 18),
                    ),

                    IconButton(
                      onPressed: logoutUser,
                      tooltip: 'Logout',
                      icon: const Icon(
                        Icons.logout_rounded,
                        color: AppColors.primary,
                        size: 26,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 30),

                // User Greeting
                Row(
                  children: [
                    Tooltip(
                      message: 'Open profile',
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: isScanning ? null : openProfile,
                        child: ProfileAvatar(
                          name: userName,
                          photo: _profile?.photo,
                          radius: 25,
                        ),
                      ),
                    ),

                    const SizedBox(width: 15),

                    Expanded(
                      child: Text(
                        'Hi, $userName',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 25),

                // Glass Scanner Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  decoration: BoxDecoration(
                    gradient: AppColors.glassGradient,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: AppColors.glassBorder),
                  ),
                  child: const Column(
                    children: [
                      ScannerLogo(size: 190),

                      SizedBox(height: 10),

                      Text(
                        'Scan. Save. Connect.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 16,
                          letterSpacing: 1,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 25),

                _scanButton(fromCamera: true),

                const SizedBox(height: 15),

                _scanButton(fromCamera: false),

                if (AiCardExtractor.enabled)
                  Center(
                    child: TextButton.icon(
                      onPressed: checkingGemini || isScanning
                          ? null
                          : checkGemini,
                      icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                      label: Text(
                        checkingGemini ? 'Checking Gemini…' : 'Check Gemini',
                      ),
                    ),
                  ),
                const SizedBox(height: 12),

                if (isScanning)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Column(
                        children: [
                          CircularProgressIndicator(color: AppColors.primary),

                          SizedBox(height: 12),

                          Text(
                            'Scanning business card...',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ),

                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Recent Scans',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: isScanning ? null : openHistory,
                      child: const Text('View all'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                IgnorePointer(
                  ignoring: isScanning,
                  child: ScanList(key: ValueKey(recentRevision), recent: true),
                ),
              ],
            ),
          ),
        ),
      ),

      // Bottom Navigation
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: selectedIndex,
        backgroundColor: AppColors.surface,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textSecondary,
        type: BottomNavigationBarType.fixed,
        onTap: isScanning
            ? null
            : (index) {
                if (index == 0) {
                  setState(() {
                    selectedIndex = 0;
                  });
                } else if (index == 1) {
                  openMyContacts();
                } else if (index == 2) {
                  openHistory();
                } else if (index == 3) {
                  openProfile();
                }
              },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.contacts_outlined),
            label: 'My Contacts',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.history_rounded),
            label: 'History',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
