import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chalo/core/l10n/app_strings.dart';
import 'package:chalo/core/network/api_client.dart';
import 'package:chalo/providers/language_provider.dart';
import 'package:chalo/providers/theme_provider.dart';
import 'package:chalo/screens/login_signup_screen.dart';
import 'package:chalo/screens/onboarding_screen.dart';
import 'package:chalo/screens/otp_verification_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('ApiClient normalizes base URLs cleanly', () {
    expect(ApiClient.normalizeApiUrl('http://127.0.0.1:8000'),
        'http://127.0.0.1:8000/api');
    expect(ApiClient.normalizeApiUrl('192.168.1.10:8000/api/'),
        'http://192.168.1.10:8000/api');
  });

  test('AppStrings resolves English and Hindi translations', () {
    expect(AppStrings.get('home', 'en'), 'Home');
    expect(AppStrings.get('home', 'hi'), 'होम');
  });

  testWidgets('OnboardingScreen advances through 3 slides to Get Started',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: OnboardingScreen()),
      ),
    );

    expect(find.text('Smart Route Matching'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Transparent Cost Sharing'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Safety & Women-Only Rides'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
  });

  testWidgets('LoginSignupScreen validates empty login and switches to Sign Up',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: LoginSignupScreen()),
      ),
    );

    expect(find.text('CHALO'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Log In'));
    await tester.pump();
    expect(find.text('Please enter both email/phone and password.'),
        findsOneWidget);

    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('City'), findsOneWidget);
  });

  testWidgets('OtpVerificationScreen renders pre-filled dev code and Resend OTP',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: OtpVerificationScreen(
            contact: '9876543210',
            isRegistration: true,
            autoRequestOtp: false,
          ),
        ),
      ),
    );

    expect(find.text('Enter Verification Code'), findsOneWidget);
    expect(find.text('Resend OTP'), findsOneWidget);
    expect(find.text('123456'), findsWidgets);
  });

  test('Theme and Language providers update state cleanly', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container.read(themeProvider.notifier).setThemeMode(ThemeMode.dark);
    expect(container.read(themeProvider), ThemeMode.dark);

    await container.read(languageProvider.notifier).setLanguage('hi');
    expect(container.read(languageProvider), 'hi');
  });
}
