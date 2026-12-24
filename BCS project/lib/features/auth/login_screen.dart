import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_colors.dart';
import 'signup_screen.dart';
import '../../shared/widgets/scanner_logo.dart';
import '../../shared/widgets/company_logo.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'auth_service.dart';
import 'forgot_password_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool hidePassword = true;

  final formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();
final passwordController = TextEditingController();

final AuthService authService = AuthService();

bool isLoading = false;

@override
void dispose() {
  emailController.dispose();
  passwordController.dispose();
  super.dispose();
}

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> loginUser() async {
  if (isLoading || !formKey.currentState!.validate()) {
    return;
  }

  setState(() {
    isLoading = true;
  });

  try {
    final user = await authService.login(
      email: emailController.text,
      password: passwordController.text,
    );

    if (!user.emailVerified) {
      try {
        if (!mounted) return;

        final resend = await showDialog<bool>(
          context: context,
          builder: (context) {
            return AlertDialog(
              title: const Text('Verify your email'),
              content: const Text(
                'Please verify your email before logging in. '
                'Check your inbox or spam folder.',
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(context, false);
                  },
                  child: const Text('OK'),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.pop(context, true);
                  },
                  child: const Text('Resend Email'),
                ),
              ],
            );
          },
        );

        if (resend == true) {
          await authService.sendVerificationEmail();

          if (mounted) {
            showMessage('Verification email sent.');
          }
        }
      } finally {
        await authService.logout();
      }

      return;
    }

    if (!mounted) return;

    passwordController.clear();

    showMessage('Login successful!');

  } on FirebaseAuthException catch (e) {
    if (!mounted) return;

    switch (e.code) {
      case 'invalid-credential':
      case 'user-not-found':
      case 'wrong-password':
        showMessage('Incorrect email or password.');
        break;

      case 'invalid-email':
        showMessage('Please enter a valid email.');
        break;

      case 'user-disabled':
        showMessage('This account has been disabled.');
        break;

      case 'network-request-failed':
        showMessage('Please check your internet connection.');
        break;

      case 'too-many-requests':
        showMessage('Too many attempts. Please try again later.');
        break;

      default:
        showMessage('Login failed. Please try again.');
    }
  } catch (e) {
    if (mounted) {
      showMessage('Something went wrong. Please try again.');
    }
  } finally {
    if (mounted) {
      setState(() {
        isLoading = false;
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

        decoration: const BoxDecoration(
          gradient: AppColors.backgroundGradient,
        ),

        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: formKey,
                child: Column(
                  children: [
                    // Logo
                    const CompanyLogo(
                     logoSize: 50,
                     fontSize: 18,
                    ),

                    const SizedBox(height: 30),

                    const ScannerLogo(size: 180),


                    const SizedBox(height: 20),

                    const Text(
                      'Business Card Scanner',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),

                    const SizedBox(height: 40),

                    // Login card
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        gradient: AppColors.glassGradient,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: AppColors.glassBorder,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Welcome back',
                            style: TextStyle(
                              fontSize: 27,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),

                          const SizedBox(height: 6),

                          const Text(
                            'Sign in to manage your connections',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 14,
                            ),
                          ),

                          const SizedBox(height: 28),

                          // Email
                          TextFormField(
                            controller: emailController,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              hintText: 'Email address',
                              prefixIcon: Icon(
                                Icons.email_outlined,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            validator: (value) {
                              if (value == null ||
                                  value.trim().isEmpty) {
                                return 'Please enter your email';
                              }

                              if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                  .hasMatch(value.trim())) {
                                return 'Enter a valid email';
                              }

                              return null;
                            },
                          ),

                          const SizedBox(height: 18),

                          // Password
                          TextFormField(
                            controller: passwordController,
                            obscureText: hidePassword,
                            decoration: InputDecoration(
                              hintText: 'Password',
                              prefixIcon: const Icon(
                                Icons.lock_outline,
                                color: AppColors.secondary,
                              ),
                              suffixIcon: IconButton(
                                tooltip: hidePassword
                                    ? 'Show password'
                                    : 'Hide password',
                                icon: Icon(
                                  hidePassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  color: AppColors.textSecondary,
                                ),
                                onPressed: () {
                                  setState(() {
                                    hidePassword = !hidePassword;
                                  });
                                },
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your password';
                              }

                              return null;
                            },
                          ),

                          // Forgot Password
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(

onPressed: () {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) =>
          const ForgotPasswordScreen(),
    ),
  );
},


                              child: const Text(
                                'Forgot Password?',
                                style: TextStyle(
                                  color: AppColors.secondary,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 12),

                          // Login button
                          Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              gradient: AppColors.primaryGradient,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                elevation: 0,
                              ),


onPressed: isLoading ? null : loginUser,

child: isLoading
    ? const SizedBox(
        height: 24,
        width: 24,
        child: CircularProgressIndicator(
          color: AppColors.buttonText,
          strokeWidth: 2.5,
        ),
      )
    : const Text(
        'Log in',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),



                            ),
                          ),

                          const SizedBox(height: 20),

                          // Signup
                          Center(
                            child: Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment:
                                  WrapCrossAlignment.center,
                              children: [
                                const Text(
                                  "Don't have an account?",
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => const SignupScreen(),
    ),
  );
},
                                  child: const Text(
                                    'Sign Up',
                                    style: TextStyle(
                                      color: AppColors.accent,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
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
        ),
      ),
    );
  }
}