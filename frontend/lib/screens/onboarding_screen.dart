import 'package:flutter/material.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/widgets/app_button.dart';
import 'package:chalo/screens/login_signup_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _currentIndex = 0;

  final List<Map<String, dynamic>> _slides = [
    {
      'title': 'Smart Route Matching',
      'subtitle': 'Find drivers already heading your way. Overlapping corridors mean zero detours and lower travel expenses.',
      'icon': Icons.alt_route_rounded,
    },
    {
      'title': 'Transparent Cost Sharing',
      'subtitle': 'Fair, formula-based expense splitting. No surge markups, just honest fuel and toll contributions.',
      'icon': Icons.local_gas_station_rounded,
    },
    {
      'title': 'Safety & Women-Only Rides',
      'subtitle': 'Verified driver profiles, SOS emergency alerts, and dedicated women-only ride filters for peace of mind.',
      'icon': Icons.verified_user_rounded,
    },
  ];

  void _finish() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginSignupScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              Align(
                alignment: Alignment.topRight,
                child: TextButton(
                  onPressed: _finish,
                  child: const Text('Skip', style: TextStyle(color: AppColors.textSecondaryLight)),
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _slides.length,
                  onPageChanged: (idx) => setState(() => _currentIndex = idx),
                  itemBuilder: (_, idx) {
                    final slide = _slides[idx];
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 140,
                          height: 140,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.08),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(slide['icon'], size: 70, color: AppColors.primary),
                        ),
                        const SizedBox(height: 36),
                        Text(
                          slide['title'],
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          slide['subtitle'],
                          style: const TextStyle(fontSize: 15, color: AppColors.textSecondaryLight, height: 1.4),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  _slides.length,
                  (idx) => AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: _currentIndex == idx ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _currentIndex == idx ? AppColors.primary : AppColors.dividerLight,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 32),
              AppButton(
                text: _currentIndex == _slides.length - 1 ? 'Get Started' : 'Next',
                onPressed: () {
                  if (_currentIndex < _slides.length - 1) {
                    _controller.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.ease);
                  } else {
                    _finish();
                  }
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
