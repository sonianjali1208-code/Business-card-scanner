import 'dart:ui' show ImageFilter;
import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_colors.dart';

class ScannerLogo extends StatelessWidget {
  final double size;

  const ScannerLogo({
    super.key,
    this.size = 180,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 0.8,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Background Glow
          Container(
            width: size * 0.75,
            height: size * 0.55,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x334A90E2),
                  blurRadius: 45,
                  spreadRadius: 8,
                ),
              ],
            ),
          ),

          // Back Glass Card
          Transform.rotate(
            angle: -0.22,
            child: _glassCard(),
          ),

          // Front Glass Card
          Transform.rotate(
            angle: 0.12,
            child: _glassCard(),
          ),

          // Golden Scanner Frame
          Icon(
            Icons.crop_free_rounded,
            size: size * 0.58,
            color: AppColors.primary,
          ),

          // Business Card Icon
          Icon(
            Icons.badge_outlined,
            size: size * 0.29,
            color: Colors.white,
          ),
        ],
      ),
    );
  }

  Widget _glassCard() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: 5,
          sigmaY: 5,
        ),
        child: Container(
          width: size * 0.80,
          height: size * 0.48,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const LinearGradient(
              colors: [
                Color(0x667A9CC5),
                Color(0x33466A92),
                Color(0x22142B49),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: const Color(0x77B5D4F5),
              width: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}