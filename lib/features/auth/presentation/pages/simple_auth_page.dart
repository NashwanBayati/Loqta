import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';

class SimpleAuthPage extends StatefulWidget {
  const SimpleAuthPage({Key? key}) : super(key: key);

  @override
  State<SimpleAuthPage> createState() => _SimpleAuthPageState();
}

class _SimpleAuthPageState extends State<SimpleAuthPage> {
  bool _isLoginMode = true;
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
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

                    // Simple Form - Just Name
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Welcome Text
                            Text(
                              'أهلاً بك في LOQTA',
                              style: AppTextStyles.titleLarge.copyWith(
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.color,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _isLoginMode
                                  ? 'سجّل الدخول بحسابك'
                                  : 'أنشئ حساب جديد بسهولة',
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.color,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 20),

                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () {
                                      setState(() {
                                        _isLoginMode = true;
                                      });
                                    },
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: _isLoginMode
                                          ? AppColors.primary
                                          : null,
                                    ),
                                    child: Text(
                                      'تسجيل الدخول',
                                      style: TextStyle(
                                        color: _isLoginMode
                                            ? Colors.white
                                            : Theme.of(context)
                                                .textTheme
                                                .bodyMedium
                                                ?.color,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () {
                                      setState(() {
                                        _isLoginMode = false;
                                      });
                                    },
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: !_isLoginMode
                                          ? AppColors.primary
                                          : null,
                                    ),
                                    child: Text(
                                      'إنشاء حساب',
                                      style: TextStyle(
                                        color: !_isLoginMode
                                            ? Colors.white
                                            : Theme.of(context)
                                                .textTheme
                                                .bodyMedium
                                                ?.color,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 32),

                            if (!_isLoginMode) ...[
                              TextFormField(
                                controller: _nameController,
                                decoration: InputDecoration(
                                  labelText: 'الاسم',
                                  hintText: 'أدخل اسمك',
                                  prefixIcon: const Icon(Icons.person),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                validator: (value) {
                                  if (_isLoginMode) return null;
                                  if (value == null || value.trim().isEmpty) {
                                    return 'الرجاء إدخال الاسم';
                                  }
                                  if (value.trim().length < 2) {
                                    return 'الاسم قصير جداً';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 16),
                            ],

                            TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              decoration: InputDecoration(
                                labelText: 'البريد الإلكتروني',
                                hintText: 'example@email.com',
                                prefixIcon: const Icon(Icons.email_outlined),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'الرجاء إدخال البريد الإلكتروني';
                                }
                                if (!value.contains('@')) {
                                  return 'البريد الإلكتروني غير صحيح';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),

                            TextFormField(
                              controller: _passwordController,
                              obscureText: true,
                              decoration: InputDecoration(
                                labelText: 'كلمة المرور',
                                hintText: '******',
                                prefixIcon: const Icon(Icons.lock_outline),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'الرجاء إدخال كلمة المرور';
                                }
                                if (value.length < 6) {
                                  return 'كلمة المرور يجب أن تكون 6 أحرف على الأقل';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 32),

                            SizedBox(
                              height: 50,
                              child: ElevatedButton(
                                onPressed: authService.isLoading
                                    ? null
                                    : () => _handleSubmit(authService),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                ),
                                child: authService.isLoading
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Text(
                                        _isLoginMode
                                            ? 'تسجيل الدخول'
                                            : 'إنشاء الحساب',
                                        style: AppTextStyles.button,
                                      ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: authService.isLoading
                                  ? null
                                  : () {
                                      setState(() {
                                        _isLoginMode = !_isLoginMode;
                                      });
                                    },
                              child: Text(
                                _isLoginMode
                                    ? 'ليس لديك حساب؟ أنشئ حساب'
                                    : 'لديك حساب؟ سجّل الدخول',
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Divider(
                                    color: Theme.of(context).dividerColor,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10),
                                  child: Text(
                                    'أو',
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.color,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Divider(
                                    color: Theme.of(context).dividerColor,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            // Facebook-Login vorübergehend deaktiviert
                            // SizedBox(
                            //   height: 50,
                            //   child: OutlinedButton.icon(
                            //     onPressed: authService.isLoading
                            //         ? null
                            //         : () => _handleFacebookLogin(authService),
                            //     icon: const Icon(Icons.facebook, color: Colors.blue),
                            //     label: const Text('متابعة عبر Facebook'),
                            //     style: OutlinedButton.styleFrom(
                            //       side: const BorderSide(color: Colors.blue),
                            //     ),
                            //   ),
                            // ),
                          ],
                        ),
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
            style: AppTextStyles.bodyLarge.copyWith(
              color: Theme.of(context).textTheme.bodySmall?.color,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleSubmit(EnhancedAuthService authService) async {
    if (!_formKey.currentState!.validate()) return;

    if (_isLoginMode) {
      await authService.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
    } else {
      await authService.signUpWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        displayName: _nameController.text.trim(),
      );
    }

    if (!mounted) return;

    if (authService.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(authService.errorMessage ?? 'خطأ في الدخول'),
          backgroundColor: Colors.red,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isLoginMode ? 'تم تسجيل الدخول بنجاح' : 'تم إنشاء الحساب بنجاح',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  // Facebook-Login-Handler vorübergehend deaktiviert
  // Future<void> _handleFacebookLogin(EnhancedAuthService authService) async {
  //   await authService.signInWithFacebook();
  //
  //   if (!mounted) return;
  //
  //   if (authService.errorMessage != null) {
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       SnackBar(
  //         content: Text(authService.errorMessage ?? 'فشل تسجيل الدخول عبر Facebook'),
  //         backgroundColor: Colors.red,
  //       ),
  //     );
  //   } else {
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       const SnackBar(
  //         content: Text('تم تسجيل الدخول عبر Facebook بنجاح'),
  //         backgroundColor: AppColors.success,
  //       ),
  //     );
  //   }
  // }
}
