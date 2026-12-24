import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/scanner_logo.dart';
import '../../shared/widgets/company_logo.dart';


class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,

        decoration: const BoxDecoration(
          gradient: AppColors.backgroundGradient,
        ),

        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 1500),
            builder: (context, value, child) {
              return Opacity(
                opacity: value,
                child: child,
              );
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [

                const CompanyLogo(
                  logoSize: 60,
                  fontSize: 20,
                ),

const SizedBox(height: 60),
                
                const ScannerLogo(size: 240),

                const SizedBox(height: 30),

                const Text(
                  'Business Card Scanner',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),

                const SizedBox(height: 10),

                const Text(
                  'Scan. Save. Connect.',
                  style: TextStyle(
                    fontSize: 15,
                    color: AppColors.textSecondary,
                    letterSpacing: 2,
                  ),
                ),

                const SizedBox(height: 60),

                const CircularProgressIndicator(
                  color: AppColors.secondary,
                  strokeWidth: 3,
                ),

                const SizedBox(height: 40),

const Text(
  'Powered by Open Network',
  textAlign: TextAlign.center,
  style: TextStyle(
    color: AppColors.textSecondary,
    fontSize: 14,
    fontWeight: FontWeight.w500,
  ),
),
              ],
            ),
          ),
        ),
      ),
    );
  }
}