import 'package:material_ui/material_ui.dart';

class CompanyLogo extends StatelessWidget {
  final double logoSize;
  final double fontSize;

  const CompanyLogo({
    super.key,
    this.logoSize = 55,
    this.fontSize = 18,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Image.asset(
          'assets/images/open_network_logo.png',
          height: logoSize,
          width: logoSize,
          fit: BoxFit.contain,
        ),

        const SizedBox(width: 12),

        Flexible(
          child: Text(
            'OPEN NETWORK™',
            style: TextStyle(
              color: Colors.white,
              fontSize: fontSize,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ],
    );
  }
}