import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chalo/core/l10n/app_strings.dart';
import 'package:chalo/core/network/api_client.dart';
import 'package:chalo/models/ride_model.dart';
import 'package:chalo/models/user_model.dart';
import 'package:chalo/providers/language_provider.dart';
import 'package:chalo/providers/theme_provider.dart';
import 'package:chalo/screens/home_dashboard_screen.dart';
import 'package:chalo/screens/login_signup_screen.dart';
import 'package:chalo/screens/notifications_screen.dart';
import 'package:chalo/screens/onboarding_screen.dart';
import 'package:chalo/screens/otp_verification_screen.dart';
import 'package:chalo/widgets/ride_card.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('ApiClient normalizes base URLs cleanly', () {
    expect(ApiClient.normalizeApiUrl('http://127.0.0.1:8000'),
        'http://127.0.0.1:8000/api');
    expect(ApiClient.normalizeApiUrl('192.168.1.10:8000/api/'),
        'http://192.168.1.10:8000/api');
    expect(ApiClient.normalizeApiUrl('http://chalo-eqmx. onrender. com/api'),
        'https://chalo-eqmx.onrender.com/api');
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

  testWidgets('RideCard displays driver, vehicle, demo badge and price',
      (WidgetTester tester) async {
    final sampleRide = RideModel(
      id: 10,
      driverId: 2,
      vehicleId: 1,
      pickupTitle: 'LPU Campus (Main Gate)',
      pickupLatitude: 31.2554,
      pickupLongitude: 75.7049,
      destinationTitle: 'Jalandhar Bus Stand',
      destinationLatitude: 31.3218,
      destinationLongitude: 75.5792,
      departureTime: DateTime(2026, 12, 25, 9, 30),
      estimatedDistanceKm: 17.5,
      estimatedDurationMinutes: 28,
      totalSeats: 4,
      availableSeats: 3,
      pricePerSeatPaise: 6000,
      bookingMode: 'instant',
      status: 'published',
      isDemo: true,
      driver: UserModel(
        id: 2,
        email: 'vikram@chalo.app',
        phone: '9876511111',
        fullName: 'Vikram Singh',
        role: 'driver',
        isActive: true,
        isVerified: true,
      ),
      vehicle: VehicleSummaryModel(
        id: 1,
        make: 'Maruti',
        model: 'Swift Dzire',
        color: 'Silver',
        licensePlate: 'PB08AB1234',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RideCard(ride: sampleRide, onTap: () {}),
        ),
      ),
    );

    expect(find.text('LPU Campus (Main Gate)'), findsOneWidget);
    expect(find.text('Jalandhar Bus Stand'), findsOneWidget);
    expect(find.text('Vikram Singh'), findsOneWidget);
    expect(find.text('Maruti Swift Dzire • PB08AB1234'), findsOneWidget);
    expect(find.text('Demo Route'), findsOneWidget);
    expect(find.text('₹60'), findsOneWidget);
  });

  testWidgets('HomeDashboardScreen renders search card and quick actions',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: HomeDashboardScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('Where are you heading today?'), findsOneWidget);
    expect(find.text('Find a Ride'), findsOneWidget);
    expect(find.text('Offer a Ride'), findsOneWidget);
    expect(find.text('My Rides'), findsWidgets);
    expect(find.text('Messages'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('NotificationsScreen renders filter chips and mark-all-read UI',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: NotificationsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Notifications'), findsOneWidget);
    expect(find.textContaining('All ('), findsOneWidget);
    expect(find.textContaining('Unread ('), findsOneWidget);
  });
}
