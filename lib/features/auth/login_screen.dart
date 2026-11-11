import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/utils/error_text.dart';
import '../../core/utils/validators.dart';
import '../../services/auth_service.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/decorative_background.dart';
import 'profile_select_screen.dart';
import 'widgets/auth_text_field.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _authService = AuthService();
  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _authError;

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
      _authError = null;
    });
    try {
      final result = await _authService.login(
        phone: _phone.text,
        password: _password.text,
      );
      if (!mounted) return;
      if (result.needsProfileSelection) {
        Navigator.pushNamed(
          context,
          AppRoutes.selectProfile,
          arguments: ProfileSelectArgs(
            selectionToken: result.selectionToken!,
            profiles: result.profiles,
          ),
        );
        return;
      }
      if (result.user != null) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.shell,
          (_) => false,
        );
        return;
      }
      setState(() => _authError = 'Телефон нөмірі немесе құпия сөз қате.');
    } catch (error) {
      if (mounted) setState(() => _authError = errorText(error));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: DecorativeBackground(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSizes.screenPadding),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppHeader(title: 'Кіру', showBack: Navigator.canPop(context)),
                const SizedBox(height: 24),
                Text(
                  'Кіру деректерін әкімші береді. Оқушының ата-анасы да осы '
                  'аккаунтпен кіреді. Бір нөмірде бірнеше профиль болса, '
                  'кіргеннен кейін керегін таңдайсыз.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 20),
                AuthTextField(
                  controller: _phone,
                  label: 'Телефон нөмірі',
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  validator: Validators.phone,
                ),
                const SizedBox(height: 16),
                AuthTextField(
                  controller: _password,
                  label: 'Құпия сөз',
                  icon: Icons.lock_outline,
                  obscureText: _obscurePassword,
                  validator: Validators.password,
                  suffix: IconButton(
                    tooltip: _obscurePassword
                        ? 'Құпия сөзді көрсету'
                        : 'Құпия сөзді жасыру',
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                if (_authError != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _authError!,
                    style: const TextStyle(color: AppColors.error),
                  ),
                ],
                const SizedBox(height: 24),
                AppButton(
                  text: 'Кіру',
                  isLoading: _isLoading,
                  onPressed: _login,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
