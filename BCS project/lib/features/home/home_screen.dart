import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/company_logo.dart';
import '../../shared/widgets/scanner_logo.dart';
import '../auth/auth_service.dart';
import '../scanner/image_service.dart';
import '../scanner/ocr_service.dart';
import '../scanner/card_parser.dart';
import '../scanner/review_screen.dart';
import '../contacts/my_contacts_screen.dart';
import '../scanner/ai_card_extractor.dart';
import '../scanner/card_model.dart';


class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AuthService authService = AuthService();

  int selectedIndex = 0;
  final ImageService imageService = ImageService();

  final OcrService ocrService = OcrService();
  final AiCardExtractor aiCardExtractor = AiCardExtractor();

  bool isScanning = false;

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
      });
    }
  }

  Future<void> scanCard({required bool fromCamera}) async {
    if (isScanning) return;

    setState(() {
      isScanning = true;
    });

    try {
      final image = fromCamera
          ? await imageService.captureCard()
          : await imageService.pickFromGallery();

      if (image == null || !mounted) return;

      final extractedText = await ocrService.extractText(image.path);

      if (!mounted) return;

      if (extractedText.isEmpty) {
        showMessage('No text detected. Please try a clearer image.');
        return;
      }

      final parsedCard = CardParser.parse(extractedText);

      AiCardExtraction? aiResult;
try {
  final result = await aiCardExtractor.extractFromText(extractedText);
  aiResult = result;
  debugPrint('GEMINI_AI_SUCCESS: ${result.people.length} people returned');
} catch (error) {
  debugPrint('GEMINI_AI_FAILED: $error');
  aiResult = null;
}

      final people =
          aiResult?.people
              .map(
                (person) => CardPerson(
                  name: person.name,
                  phone: person.phone,
                  designation: person.designation,
                ),
              )
              .toList() ??
          <CardPerson>[];

      final firstPerson = people.isNotEmpty ? people.first : null;

      final card = CardModel(
        name: firstPerson?.name.isNotEmpty == true
            ? firstPerson!.name
            : parsedCard.name,
        phone: firstPerson?.phone.isNotEmpty == true
            ? firstPerson!.phone
            : parsedCard.phone,
        designation: firstPerson?.designation.isNotEmpty == true
            ? firstPerson!.designation
            : parsedCard.designation,
        company: aiResult?.company.isNotEmpty == true
            ? aiResult!.company
            : parsedCard.company,
        email: aiResult?.email.isNotEmpty == true
            ? aiResult!.email
            : parsedCard.email,
        website: aiResult?.website.isNotEmpty == true
            ? aiResult!.website
            : parsedCard.website,
        address: aiResult?.address.isNotEmpty == true
            ? aiResult!.address
            : parsedCard.address,
        rawText: extractedText,
        people: people,
      );

          if (!mounted) return;

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ReviewScreen(card: card, imagePath: image.path),
        ),
      );
    } catch (e) {
      if (mounted) {
        showMessage('Unable to scan card. Check permissions and try again.');
      }
    } finally {
      if (mounted) {
        setState(() {
          isScanning = false;
        });
      }
    }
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
                    CircleAvatar(
                      radius: 25,
                      backgroundColor: AppColors.primary,
                      child: Text(
                        userName.characters.first.toUpperCase(),
                        style: const TextStyle(
                          color: AppColors.buttonText,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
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

                // Scan Card Button
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      elevation: 0,
                    ),
                    onPressed: isScanning
                        ? null
                        : () => scanCard(fromCamera: true),

                    icon: const Icon(Icons.camera_alt_outlined, size: 26),
                    label: const Text('Scan Business Card'),
                  ),
                ),

                const SizedBox(height: 15),

                // Gallery Button
                SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: AppColors.textSecondary),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),

                    onPressed: isScanning
                        ? null
                        : () => scanCard(fromCamera: false),

                    icon: const Icon(Icons.image_outlined, size: 26),
                    label: const Text(
                      'Import from Gallery',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 30),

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

                // Recent Scans
                const Text(
                  'Recent Scans',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),

                const SizedBox(height: 15),

                // Empty History
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(25),
                  decoration: BoxDecoration(
                    gradient: AppColors.glassGradient,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.glassBorder),
                  ),
                  child: const Column(
                    children: [
                      Icon(
                        Icons.contact_page_outlined,
                        size: 45,
                        color: AppColors.textSecondary,
                      ),

                      SizedBox(height: 12),

                      Text(
                        'No cards scanned yet',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      SizedBox(height: 6),

                      Text(
                        'Your scanned contacts will appear here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),

      // Bottom Navigation
      // Bottom Navigation
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: selectedIndex,
        backgroundColor: AppColors.surface,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textSecondary,
        type: BottomNavigationBarType.fixed,
        onTap: (index) {
          if (index == 0) {
            setState(() {
              selectedIndex = 0;
            });
          } else if (index == 1) {
            openMyContacts();
          } else if (index == 2) {
            showMessage('Scan history coming next');
          } else if (index == 3) {
            showMessage('Profile coming soon');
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
