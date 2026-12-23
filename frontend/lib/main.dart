import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chalo/core/network/api_client.dart';
import 'package:chalo/core/services/push_notification_service.dart';
import 'package:chalo/core/theme/app_theme.dart';
import 'package:chalo/providers/theme_provider.dart';
import 'package:chalo/screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiClient().loadSavedBaseUrl();
  await PushNotificationService().initialize();
  runApp(const ProviderScope(child: ChaloApp()));
}

class ChaloApp extends ConsumerWidget {
  const ChaloApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeProvider);

    return MaterialApp(
      title: 'CHALO',
      navigatorKey: PushNotificationService.navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      home: const SplashScreen(),
    );
  }
}
