import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/scanner_logo.dart';
import '../../shared/widgets/company_logo.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'auth_service.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final formKey = GlobalKey<FormState>();

  final passwordController = TextEditingController();

  final nameController = TextEditingController();
  final emailController = TextEditingController();

  final AuthService authService = AuthService();

  bool isLoading = false;

  bool hidePassword = true;
  bool hideConfirmPassword = true;

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
}
Future<void> registerUser() async {
  if (isLoading || !formKey.currentState!.validate()) {
    return;
  }

  setState(() {
    isLoading = true;
  });

  bool accountCreated = false;

  try {
    await authService.signUp(
      fullName: nameController.text,
      email: emailController.text,
      password: passwordController.text,
    );

    accountCreated = true;

    await authService.sendVerificationEmail();

    await authService.logout();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Account created! Please verify your email before logging in.',
        ),
        backgroundColor: Colors.green,
      ),
    );

    Navigator.pop(context);

  } on FirebaseAuthException catch (e) {
    String message;

    if (accountCreated) {
      message =
          'Account created, but verification setup was incomplete. '
          'Please try logging in.';
    } else {
      switch (e.code) {
        case 'email-already-in-use':
          message = 'This email is already registered.';
          break;

        case 'weak-password':
          message = 'Please enter a stronger password.';
          break;

        case 'invalid-email':
          message = 'Please enter a valid email address.';
          break;

        case 'network-request-failed':
          message = 'Please check your internet connection.';
          break;

        case 'too-many-requests':
          message = 'Too many attempts. Please try again later.';
          break;

        default:
          message = 'Registration could not be completed.';
      }
    }

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.error,
      ),
    );

  } catch (e) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Something went wrong. Please try again.'),
      ),
    );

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
                  const CompanyLogo(
                     logoSize: 45,
                     fontSize: 17,
                  ),

const SizedBox(height: 25),

                    const ScannerLogo(size: 150),

                    const SizedBox(height: 20),

                    const Text(
                      'Create Account',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),

                    const SizedBox(height: 8),

                    const Text(
                      'Start building your connections',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                      ),
                    ),

                    const SizedBox(height: 30),

                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: AppColors.glassGradient,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: AppColors.glassBorder,
                        ),
                      ),
                      child: Column(
                        children: [
                          
                        // Full Name
TextFormField(
  controller: nameController,
  textCapitalization: TextCapitalization.words,
  decoration: const InputDecoration(
    hintText: 'Full Name',
    prefixIcon: Icon(
      Icons.person_outline,
      color: AppColors.textPrimary,
    ),
  ),
  validator: (value) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter your full name';
    }
    return null;
  },
),


                          const SizedBox(height: 18),

                          // Email
                          TextFormField(
                            controller: emailController,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              hintText: 'Email Address',
                              prefixIcon: Icon(
                                Icons.email_outlined,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            validator: (value) {
                              if (value == null ||
                                  !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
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
                                tooltip: 'Show or hide password',
                                icon: Icon(
                                  hidePassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                                onPressed: () {
                                  setState(() {
                                    hidePassword = !hidePassword;
                                  });
                                },
                              ),
                            ),
                            validator: (value) {
                              if (value == null ||
                                  value.length < 8) {
                                return 'Minimum 8 characters required';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 18),

                          // Confirm Password
                          TextFormField(
                            obscureText: hideConfirmPassword,
                            decoration: InputDecoration(
                              hintText: 'Confirm Password',
                              prefixIcon: const Icon(
                                Icons.lock_outline,
                                color: AppColors.secondary,
                              ),
                              suffixIcon: IconButton(
                                tooltip: 'Show or hide password',
                                icon: Icon(
                                  hideConfirmPassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                                onPressed: () {
                                  setState(() {
                                    hideConfirmPassword =
                                        !hideConfirmPassword;
                                  });
                                },
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Confirm your password';
                              }

                              if (value != passwordController.text) {
                                return 'Passwords do not match';
                              }

                              return null;
                            },
                          ),

                          const SizedBox(height: 28),

                          // Create Account Button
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


onPressed: isLoading ? null : registerUser,

child: isLoading
    ? const SizedBox(
        height: 24,
        width: 24,
        child: CircularProgressIndicator(
          color: AppColors.buttonText,
          strokeWidth: 2.5,
        ),
      )
    : const Text('Create Account'),


                            ),
                          ),

                          const SizedBox(height: 16),

                          Wrap(
                            crossAxisAlignment:
                                WrapCrossAlignment.center,
                            alignment: WrapAlignment.center,
                            children: [
                              const Text(
                                'Already have an account?',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  Navigator.pop(context);
                                },
                                child: const Text(
                                  'Login',
                                  style: TextStyle(
                                    color: AppColors.accent,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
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