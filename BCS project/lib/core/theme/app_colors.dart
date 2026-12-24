import 'package:material_ui/material_ui.dart';

class AppColors {
  // Open Network Background
  static const Color background = Color(0xFF0C203B);
  static const Color surface = Color(0xFF142B49);

  // Brand Colours
  static const Color primary = Color(0xFFF5BF03);
  static const Color secondary = Color(0xFFFFC600);
  static const Color accent = Color(0xFFFFD54F);

  // Text Colours
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFBCC8D9);
  static const Color buttonText = Color(0xFF0C203B);

  // Glass Effect
  static const Color glass = Color(0x661E3958);
  static const Color glassBorder = Color(0x80536D88);

  // Soft Blue Glow
  static const Color glow = Color(0x334A90E2);

  // Status Colours
  static const Color success = Color(0xFF22C55E);
  static const Color error = Color(0xFFFF6464);

  // Golden Button Gradient
  static const LinearGradient primaryGradient =
      LinearGradient(
    colors: [
      Color(0xFFFFC800),
      Color(0xFFF5B800),
    ],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  // Navy Blue Background Gradient
  static const LinearGradient backgroundGradient =
      LinearGradient(
    colors: [
      Color(0xFF0C203B),
      Color(0xFF102A47),
      Color(0xFF091D35),
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Glass Card Gradient
  static const LinearGradient glassGradient =
      LinearGradient(
    colors: [
      Color(0x99304B69),
      Color(0x66142B49),
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}