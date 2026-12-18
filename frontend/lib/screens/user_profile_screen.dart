import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/core/l10n/app_strings.dart';
import 'package:chalo/core/network/api_client.dart';
import 'package:chalo/providers/auth_provider.dart';
import 'package:chalo/providers/language_provider.dart';
import 'package:chalo/providers/theme_provider.dart';
import 'package:chalo/widgets/server_config_dialog.dart';
import 'package:chalo/screens/login_signup_screen.dart';
import 'package:chalo/screens/vehicle_management_screen.dart';

class UserProfileScreen extends ConsumerStatefulWidget {
  const UserProfileScreen({super.key});

  @override
  ConsumerState<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends ConsumerState<UserProfileScreen> {
  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final user = authState.user;
    final currentTheme = ref.watch(themeProvider);
    final currentLang = ref.watch(languageProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: AppColors.error),
            onPressed: () async {
              await ref.read(authProvider.notifier).logout();
              if (context.mounted) {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginSignupScreen()),
                  (route) => false,
                );
              }
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // User Card Header
              Row(
                children: [
                  CircleAvatar(
                    radius: 36,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                    child: Text(
                      user?.fullName.isNotEmpty == true
                          ? user!.fullName[0]
                          : 'U',
                      style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(user?.fullName ?? 'User Name',
                                style: const TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.bold)),
                            if (user?.isVerified == true) ...[
                              const SizedBox(width: 6),
                              const Icon(Icons.verified,
                                  size: 18, color: AppColors.primary),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(user?.email ?? '',
                            style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondaryLight)),
                        const SizedBox(height: 2),
                        Text(
                            '${user?.city ?? "Phagwara"} • +91 ${user?.phone ?? ""}',
                            style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondaryLight)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Mode Switcher Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.activeMode == 'driver'
                              ? 'Driver Mode Active'
                              : 'Passenger Mode Active',
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user?.activeMode == 'driver'
                              ? 'You can publish rides & accept co-riders'
                              : 'Search and book affordable rides',
                          style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondaryLight),
                        ),
                      ],
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        minimumSize: const Size(90, 36),
                      ),
                      onPressed: () =>
                          ref.read(authProvider.notifier).switchMode(),
                      child: Text(
                        user?.activeMode == 'driver' ? 'Passenger' : 'Driver',
                        style:
                            const TextStyle(fontSize: 12, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Settings Sections
              const Text('Preferences & Settings',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),

              // Theme Switcher Tile
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.palette_outlined,
                    color: AppColors.primary),
                title: const Text('Theme Mode'),
                subtitle: Text(currentTheme.name.toUpperCase()),
                trailing: DropdownButton<ThemeMode>(
                  value: currentTheme,
                  underline: const SizedBox(),
                  items: const [
                    DropdownMenuItem(
                        value: ThemeMode.system, child: Text('System')),
                    DropdownMenuItem(
                        value: ThemeMode.light, child: Text('Light')),
                    DropdownMenuItem(
                        value: ThemeMode.dark, child: Text('Dark')),
                  ],
                  onChanged: (mode) {
                    if (mode != null) {
                      ref.read(themeProvider.notifier).setThemeMode(mode);
                      ref
                          .read(authProvider.notifier)
                          .updatePreferences(theme: mode.name);
                    }
                  },
                ),
              ),
              const Divider(),

              // Language Switcher Tile
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.translate, color: AppColors.primary),
                title: const Text('Language (भाषा)'),
                subtitle:
                    Text(currentLang == 'hi' ? 'हिन्दी (Hindi)' : 'English'),
                trailing: DropdownButton<String>(
                  value: currentLang,
                  underline: const SizedBox(),
                  items: const [
                    DropdownMenuItem(value: 'en', child: Text('English')),
                    DropdownMenuItem(
                        value: 'hi', child: Text('हिन्दी (Hindi)')),
                  ],
                  onChanged: (code) {
                    if (code != null) {
                      ref.read(languageProvider.notifier).setLanguage(code);
                      ref
                          .read(authProvider.notifier)
                          .updatePreferences(language: code);
                    }
                  },
                ),
              ),
              const Divider(),

              // Vehicle Management Tile
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.directions_car_outlined,
                    color: AppColors.primary),
                title: const Text('Vehicle & Driver Verification'),
                subtitle: const Text(
                    'Manage vehicles, RC documents & license status'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const VehicleManagementScreen()));
                },
              ),
              const Divider(),

              // Server Connection Tile
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.settings_ethernet,
                    color: AppColors.primary),
                title: const Text('Backend Server URL'),
                subtitle: Text(ApiClient().baseUrl,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await showServerConfigDialog(context);
                  if (mounted) setState(() {});
                },
              ),
              const Divider(),

              const SizedBox(height: 24),
              // Account Deletion
              Center(
                child: TextButton.icon(
                  icon: const Icon(Icons.delete_outline,
                      size: 18, color: AppColors.error),
                  label: Text(
                      '${AppStrings.get('cancel', currentLang)} / Deactivate Account',
                      style: const TextStyle(color: AppColors.error)),
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (dlgCtx) => AlertDialog(
                        title: const Text('Deactivate Account?'),
                        content: const Text(
                            'Your profile will be archived and any active rides cancelled.'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(dlgCtx),
                              child: const Text('Cancel')),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.error,
                                minimumSize: const Size(100, 40)),
                            onPressed: () async {
                              Navigator.pop(dlgCtx);
                              final ok = await ref
                                  .read(authProvider.notifier)
                                  .deactivateAccount();
                              if (!context.mounted) return;
                              if (ok) {
                                Navigator.pushAndRemoveUntil(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) =>
                                          const LoginSignupScreen()),
                                  (route) => false,
                                );
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content: Text(
                                          'Could not deactivate account.')),
                                );
                              }
                            },
                            child: const Text('Deactivate'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
