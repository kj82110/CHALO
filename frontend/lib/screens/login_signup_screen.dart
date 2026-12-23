import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/core/l10n/app_strings.dart';
import 'package:chalo/core/network/api_client.dart';
import 'package:chalo/providers/auth_provider.dart';
import 'package:chalo/providers/language_provider.dart';
import 'package:chalo/widgets/app_button.dart';
import 'package:chalo/widgets/server_config_dialog.dart';
import 'package:chalo/screens/home_dashboard_screen.dart';
import 'package:chalo/screens/otp_verification_screen.dart';

class LoginSignupScreen extends ConsumerStatefulWidget {
  const LoginSignupScreen({super.key});

  @override
  ConsumerState<LoginSignupScreen> createState() => _LoginSignupScreenState();
}

class _LoginSignupScreenState extends ConsumerState<LoginSignupScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _activeTab = 0;

  // Login controllers
  final _loginIdController = TextEditingController();
  final _loginPasswordController = TextEditingController();

  // Signup controllers
  final _signupNameController = TextEditingController();
  final _signupEmailController = TextEditingController();
  final _signupPhoneController = TextEditingController();
  final _signupPasswordController = TextEditingController();
  final _signupCityController = TextEditingController(text: 'Phagwara');

  bool _obscureLoginPassword = true;
  bool _obscureSignupPassword = true;
  String? _localError;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.index != _activeTab && mounted) {
        setState(() {
          _activeTab = _tabController.index;
          _localError = null;
        });
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _loginIdController.dispose();
    _loginPasswordController.dispose();
    _signupNameController.dispose();
    _signupEmailController.dispose();
    _signupPhoneController.dispose();
    _signupPasswordController.dispose();
    _signupCityController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final emailOrPhone = _loginIdController.text.trim();
    final password = _loginPasswordController.text;

    if (emailOrPhone.isEmpty || password.isEmpty) {
      setState(() => _localError = 'Please enter both email/phone and password.');
      return;
    }

    setState(() => _localError = null);
    final success =
        await ref.read(authProvider.notifier).login(emailOrPhone, password);
    if (success && mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomeDashboardScreen()),
      );
    }
  }

  Future<void> _handleSignup() async {
    final name = _signupNameController.text.trim();
    final email = _signupEmailController.text.trim();
    final phone = _signupPhoneController.text.trim();
    final password = _signupPasswordController.text;
    final city = _signupCityController.text.trim();

    if (name.length < 2) {
      setState(() => _localError = 'Please enter your full name.');
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _localError = 'Please enter a valid email address.');
      return;
    }
    if (phone.length < 10 || phone.length > 15 || !RegExp(r'^\d+$').hasMatch(phone)) {
      setState(() =>
          _localError = 'Please enter a valid numeric phone number (10-15 digits).');
      return;
    }
    if (password.length < 6) {
      setState(
          () => _localError = 'Password must be at least 6 characters long.');
      return;
    }

    setState(() => _localError = null);
    final success = await ref.read(authProvider.notifier).signup(
          email: email,
          phone: phone,
          password: password,
          fullName: name,
          city: city.isNotEmpty ? city : 'Phagwara',
        );

    if (success && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              OtpVerificationScreen(contact: phone, isRegistration: true),
        ),
      );
    }
  }

  void _quickFill(String email, String pass) {
    _loginIdController.text = email;
    _loginPasswordController.text = pass;
    _tabController.animateTo(0);
    setState(() {
      _activeTab = 0;
      _localError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final lang = ref.watch(languageProvider);
    final displayError = _localError ?? authState.errorMessage;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              // Brand logo, title & server config button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.25),
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.asset(
                            'assets/images/chalo_logo.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        AppStrings.get('app_name', lang),
                        style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                            color: AppColors.primary,
                            letterSpacing: 1.5),
                      ),
                    ],
                  ),
                  IconButton(
                    tooltip: 'Backend Server Settings',
                    icon: const Icon(Icons.settings_ethernet,
                        color: AppColors.primary),
                    onPressed: () async {
                      await showServerConfigDialog(context);
                      if (mounted) setState(() {});
                    },
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Server: ${ApiClient().baseUrl}',
                style: const TextStyle(
                    fontSize: 11, color: AppColors.textSecondaryLight),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 20),

              TabBar(
                controller: _tabController,
                indicatorColor: AppColors.primary,
                labelColor: AppColors.primary,
                unselectedLabelColor: AppColors.textSecondaryLight,
                labelStyle:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                tabs: [
                  Tab(text: AppStrings.get('login', lang)),
                  Tab(text: AppStrings.get('signup', lang)),
                ],
              ),
              const SizedBox(height: 24),

              if (displayError != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: AppColors.error.withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    displayError,
                    style:
                        const TextStyle(color: AppColors.error, fontSize: 13),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              if (_activeTab == 0)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _loginIdController,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Email or Phone',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _loginPasswordController,
                      obscureText: _obscureLoginPassword,
                      onSubmitted: (_) => _handleLogin(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(_obscureLoginPassword
                              ? Icons.visibility_off
                              : Icons.visibility),
                          onPressed: () => setState(() =>
                              _obscureLoginPassword = !_obscureLoginPassword),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    AppButton(
                      text: AppStrings.get('login', lang),
                      isLoading: authState.isLoading,
                      onPressed: _handleLogin,
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Quick Development Logins:',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textSecondaryLight),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ActionChip(
                          label: const Text('Passenger (Kavya)',
                              style: TextStyle(fontSize: 12)),
                          onPressed: () => _quickFill(
                              'kavya.passenger@chalo.app', 'ChaloPass@2026'),
                        ),
                        ActionChip(
                          label: const Text('Driver (Vikram)',
                              style: TextStyle(fontSize: 12)),
                          onPressed: () => _quickFill(
                              'vikram.driver@chalo.app', 'ChaloPass@2026'),
                        ),
                        ActionChip(
                          label: const Text('Admin',
                              style: TextStyle(fontSize: 12)),
                          onPressed: () => _quickFill(
                              'admin@chalo.app', 'ChaloAdmin@2026'),
                        ),
                      ],
                    ),
                  ],
                )
              else
                Column(
                  children: [
                    TextField(
                      controller: _signupNameController,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: AppStrings.get('full_name', lang),
                        prefixIcon: const Icon(Icons.badge_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _signupEmailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: AppStrings.get('email', lang),
                        prefixIcon: const Icon(Icons.email_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _signupPhoneController,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Phone Number (10 digits)',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _signupCityController,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: AppStrings.get('city', lang),
                        prefixIcon: const Icon(Icons.location_city_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _signupPasswordController,
                      obscureText: _obscureSignupPassword,
                      onSubmitted: (_) => _handleSignup(),
                      decoration: InputDecoration(
                        labelText: 'Password (min. 6 chars)',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(_obscureSignupPassword
                              ? Icons.visibility_off
                              : Icons.visibility),
                          onPressed: () => setState(() =>
                              _obscureSignupPassword = !_obscureSignupPassword),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    AppButton(
                      text: 'Create Account',
                      isLoading: authState.isLoading,
                      onPressed: _handleSignup,
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
