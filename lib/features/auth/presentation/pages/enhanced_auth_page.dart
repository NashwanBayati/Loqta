import 'package:flutter/material.dart';
import 'forgot_password_page.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';

class EnhancedAuthPage extends StatefulWidget {
  const EnhancedAuthPage({Key? key}) : super(key: key);

  @override
  State<EnhancedAuthPage> createState() => _EnhancedAuthPageState();
}

class _EnhancedAuthPageState extends State<EnhancedAuthPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;

  // Login form
  final _loginEmailController = TextEditingController();
  final _loginPasswordController = TextEditingController();
  final _loginFormKey = GlobalKey<FormState>();

  // Signup form
  final _signupNameController = TextEditingController();
  final _signupEmailController = TextEditingController();
  final _signupPasswordController = TextEditingController();
  final _signupConfirmPasswordController = TextEditingController();
  final _signupFormKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _loginEmailController.dispose();
    _loginPasswordController.dispose();
    _signupNameController.dispose();
    _signupEmailController.dispose();
    _signupPasswordController.dispose();
    _signupConfirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.background,
        body: Consumer<EnhancedAuthService>(
          builder: (context, authService, child) {
            return SafeArea(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    // Header
                    _buildHeader(),

                    // Tab Bar
                    _buildTabBar(),

                    // Tab View Content
                    SizedBox(
                      height: MediaQuery.of(context).size.height * 0.6,
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          _buildLoginTab(authService),
                          _buildSignupTab(authService),
                        ],
                      ),
                    ),

                    // Error message
                    if (authService.errorMessage != null) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.error.withOpacity(0.1),
                            border: Border.all(color: AppColors.error),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            authService.errorMessage!,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.error,
                            ),
                            textAlign: TextAlign.right,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
      child: Column(
        children: [
          Text(
            'LOQTA',
            style: AppTextStyles.displaySmall.copyWith(
              color: Theme.of(context).textTheme.displaySmall?.color,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'لُگطة',
            style: AppTextStyles.titleLarge.copyWith(
              color: Theme.of(context).textTheme.bodyLarge?.color,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'منصة التسوق الموثوقة',
            style: AppTextStyles.bodyMedium.copyWith(
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.white.withValues(alpha: 0.08)
            : AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: TabBar(
        controller: _tabController,
        dividerColor: Colors.transparent,
        indicator: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFFD4AF37)
              : AppColors.primary,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        indicatorPadding: const EdgeInsets.all(4),
        labelColor: Theme.of(context).brightness == Brightness.dark
            ? Colors.black
            : AppColors.white,
        unselectedLabelColor: Theme.of(context).textTheme.bodyMedium?.color,
        labelStyle:
            AppTextStyles.labelLarge.copyWith(fontWeight: FontWeight.w700),
        unselectedLabelStyle:
            AppTextStyles.labelLarge.copyWith(fontWeight: FontWeight.w600),
        tabs: const [
          Tab(text: 'تسجيل الدخول'),
          Tab(text: 'إنشاء حساب'),
        ],
      ),
    );
  }

  Widget _buildLoginTab(EnhancedAuthService authService) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _loginFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Email or phone
            CustomTextField(
              label: 'البريد الإلكتروني',
              hint: 'أدخل البريد الإلكتروني',
              controller: _loginEmailController,
              keyboardType: TextInputType.emailAddress,
              prefixIcon: SvgPicture.asset(
                'assets/icons/Mail.svg',
                width: 20,
                height: 20,
                color: Theme.of(context).textTheme.bodySmall?.color,
              ),
              validator: (value) {
                if (!(value?.trim().contains('@') ?? false)) {
                  return 'أدخل بريداً إلكترونياً صحيحاً';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Password
            CustomTextField(
              label: 'كلمة المرور',
              hint: 'أدخل كلمة المرور',
              controller: _loginPasswordController,
              obscureText: !_isPasswordVisible,
              prefixIcon: SvgPicture.asset(
                'assets/icons/Lock.svg',
                width: 20,
                height: 20,
                color: Theme.of(context).textTheme.bodySmall?.color,
              ),
              suffixIcon: IconButton(
                icon: Icon(
                  _isPasswordVisible ? Icons.visibility : Icons.visibility_off,
                ),
                onPressed: () =>
                    setState(() => _isPasswordVisible = !_isPasswordVisible),
              ),
              validator: (value) {
                if (value?.isEmpty ?? true) return 'كلمة المرور مطلوبة';
                if (value!.length < 6) return 'كلمة المرور قصيرة جداً';
                return null;
              },
            ),
            const SizedBox(height: 8),

            // Forgot Password
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const ForgotPasswordPage()));
                },
                child: Text(
                  'هل نسيت كلمة المرور؟',
                  style: AppTextStyles.labelMedium
                      .copyWith(color: AppColors.primary),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Sign In Button
            CustomButton(
              text: 'تسجيل الدخول',
              isLoading: authService.isLoading,
              onPressed: () => _handleLogin(authService),
              isFullWidth: true,
            ),
            const SizedBox(height: 24),

            // Divider
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'أو',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: Theme.of(context).textTheme.bodySmall?.color,
                    ),
                  ),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 24),

            // Social Login Buttons
            _buildSocialLoginButtons(authService),
            const SizedBox(height: 12),

            // Continue as Guest
            CustomButton(
              text: 'متابعة كزائر',
              onPressed: authService.isLoading
                  ? null
                  : () async {
                      await authService.signInAnonymously();
                      if (!mounted) return;

                      // Wait for state propagation
                      await Future.delayed(const Duration(milliseconds: 300));

                      if (!mounted) return;

                      // Guest login should enter app directly.
                      if (authService.appUser != null &&
                          authService.errorMessage == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content:
                                Text('مرحباً بك في LOQTA | أهلاً بك في لُگطة'),
                          ),
                        );
                        // Navigate directly to discover/home for guest users.
                        if (mounted) {
                          Navigator.pushNamedAndRemoveUntil(
                            context,
                            '/home',
                            (route) => false,
                          );
                        }
                      } else if (authService.errorMessage != null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                                authService.errorMessage ?? 'خطأ في الدخول'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    },
              type: ButtonType.secondary,
              isFullWidth: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSignupTab(EnhancedAuthService authService) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _signupFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Name
            CustomTextField(
              label: 'الاسم الكامل',
              hint: 'أدخل اسمك الكامل',
              controller: _signupNameController,
              prefixIcon: SvgPicture.asset(
                'assets/icons/User Icon.svg',
                width: 20,
                height: 20,
                color: Theme.of(context).textTheme.bodySmall?.color,
              ),
              validator: (value) {
                if (value?.isEmpty ?? true) return 'الاسم مطلوب';
                if (value!.length < 3) return 'الاسم قصير جداً';
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Email
            CustomTextField(
              label: 'البريد الإلكتروني',
              hint: 'أدخل بريدك الإلكتروني',
              controller: _signupEmailController,
              keyboardType: TextInputType.emailAddress,
              prefixIcon: SvgPicture.asset(
                'assets/icons/Mail.svg',
                width: 20,
                height: 20,
                color: Theme.of(context).textTheme.bodySmall?.color,
              ),
              validator: (value) {
                if (value?.isEmpty ?? true) return 'البريد الإلكتروني مطلوب';
                if (!value!.contains('@')) return 'بريد غير صحيح';
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Password
            CustomTextField(
              label: 'كلمة المرور',
              hint: 'أدخل كلمة مرور قوية',
              controller: _signupPasswordController,
              obscureText: !_isPasswordVisible,
              prefixIcon: SvgPicture.asset(
                'assets/icons/Lock.svg',
                width: 20,
                height: 20,
                color: Theme.of(context).textTheme.bodySmall?.color,
              ),
              suffixIcon: IconButton(
                icon: Icon(
                  _isPasswordVisible ? Icons.visibility : Icons.visibility_off,
                ),
                onPressed: () =>
                    setState(() => _isPasswordVisible = !_isPasswordVisible),
              ),
              validator: (value) {
                if (value?.isEmpty ?? true) return 'كلمة المرور مطلوبة';
                if (value!.length < 6)
                  return 'كلمة المرور يجب أن تكون 6 أحرف على الأقل';
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Confirm Password
            CustomTextField(
              label: 'تأكيد كلمة المرور',
              hint: 'أعد إدخال كلمة المرور',
              controller: _signupConfirmPasswordController,
              obscureText: !_isConfirmPasswordVisible,
              prefixIcon: SvgPicture.asset(
                'assets/icons/Lock.svg',
                width: 20,
                height: 20,
                color: Theme.of(context).textTheme.bodySmall?.color,
              ),
              suffixIcon: IconButton(
                icon: Icon(
                  _isConfirmPasswordVisible
                      ? Icons.visibility
                      : Icons.visibility_off,
                ),
                onPressed: () => setState(() =>
                    _isConfirmPasswordVisible = !_isConfirmPasswordVisible),
              ),
              validator: (value) {
                if (value?.isEmpty ?? true) return 'تأكيد كلمة المرور مطلوب';
                if (value != _signupPasswordController.text) {
                  return 'كلمات المرور غير متطابقة';
                }
                return null;
              },
            ),
            const SizedBox(height: 24),

            // Sign Up Button
            CustomButton(
              text: 'إنشاء حساب',
              isLoading: authService.isLoading,
              onPressed: () => _handleSignup(authService),
              isFullWidth: true,
            ),
            const SizedBox(height: 16),

            // Terms
            Text(
              'بالتسجيل، توافق على شروط الخدمة وسياسة الخصوصية',
              style: AppTextStyles.bodySmall.copyWith(
                color: Theme.of(context).textTheme.bodySmall?.color,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSocialLoginButtons(EnhancedAuthService authService) {
    return Column(
      children: [
        // Google
        CustomButton(
          text: 'تسجيل الدخول عبر Google',
          onPressed: authService.isLoading
              ? null
              : () => _handleGoogleSignIn(authService),
          type: ButtonType.outline,
          isFullWidth: true,
          iconWidget: SvgPicture.asset(
            'assets/icons/google-icon.svg',
            width: 20,
            height: 20,
          ),
        ),
        // const SizedBox(height: 12),

        // // Facebook
        // CustomButton(
        // text: 'تسجيل الدخول عبر Facebook',
        // onPressed: authService.isLoading
        // ? null
        // : () => _handleFacebookSignIn(authService),
        // type: ButtonType.outline,
        // isFullWidth: true,
        // iconWidget: SvgPicture.asset(
        // 'assets/icons/facebook-2.svg',
        // width: 20,
        // height: 20,
        // ),
      ],
    );
  }

  Future<void> _handleLogin(EnhancedAuthService authService) async {
    if (!_loginFormKey.currentState!.validate()) return;

    final credential = await authService.signInWithEmailOrPhone(
      identifier: _loginEmailController.text.trim(),
      password: _loginPasswordController.text,
    );

    if (!mounted) return;

    if (credential != null) {
      // Force navigation after login succeeds
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          Navigator.pushNamedAndRemoveUntil(
            context,
            '/home',
            (route) => false,
          );
        }
      });
    } else if (authService.errorMessage != null) {
      // Error is already displayed in UI via Consumer builder
    }
  }

  Future<void> _handleSignup(EnhancedAuthService authService) async {
    if (!_signupFormKey.currentState!.validate()) return;

    final credential = await authService.signUpWithEmail(
      email: _signupEmailController.text.trim(),
      password: _signupPasswordController.text,
      displayName: _signupNameController.text.trim(),
    );

    if (!mounted) return;

    if (credential != null) {
      // Force navigation after signup succeeds
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          Navigator.pushNamedAndRemoveUntil(
            context,
            '/home',
            (route) => false,
          );
        }
      });
    } else if (authService.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(authService.errorMessage ?? 'خطأ في التسجيل'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _handleGoogleSignIn(EnhancedAuthService authService) async {
    await authService.signInWithGoogle();

    if (mounted && authService.isAuthenticated) {
      Navigator.pushNamedAndRemoveUntil(
        context,
        '/home',
        (route) => false,
      );
    } else if (mounted && authService.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              authService.errorMessage ?? 'خطأ في تسجيل الدخول عبر Google'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Future<void> _handleFacebookSignIn(EnhancedAuthService authService) async {
  // await authService.signInWithFacebook();

  // if (mounted && authService.isAuthenticated) {
  // Navigator.pushNamedAndRemoveUntil(
  // context,
  // '/home',
  // (route) => false,
  // );
  // }
  // }
}
