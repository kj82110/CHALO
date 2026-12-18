import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/core/network/api_client.dart';
import 'package:chalo/providers/auth_provider.dart';
import 'package:chalo/widgets/app_button.dart';
import 'package:chalo/screens/home_dashboard_screen.dart';

class OtpVerificationScreen extends ConsumerStatefulWidget {
  final String contact;
  final bool isRegistration;
  final bool autoRequestOtp;

  const OtpVerificationScreen({
    super.key,
    required this.contact,
    this.isRegistration = false,
    this.autoRequestOtp = true,
  });

  @override
  ConsumerState<OtpVerificationScreen> createState() =>
      _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends ConsumerState<OtpVerificationScreen> {
  final TextEditingController _otpController =
      TextEditingController(text: '123456');
  bool _isLoading = false;
  late bool _isRequestingOtp;
  String? _errorMessage;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _isRequestingOtp = widget.autoRequestOtp;
    if (widget.autoRequestOtp) {
      _requestOtp(showBanner: false);
    }
  }

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _requestOtp({bool showBanner = true}) async {
    setState(() {
      _isRequestingOtp = true;
      _errorMessage = null;
      if (showBanner) _statusMessage = null;
    });

    try {
      final res = await ApiClient().dio.post('/auth/otp/request', data: {
        'phone_or_email': widget.contact,
        'otp_type': widget.isRegistration ? 'registration' : 'login',
      });
      if (!mounted) return;
      setState(() {
        _isRequestingOtp = false;
        if (showBanner) {
          _statusMessage =
              res.data['message']?.toString() ?? 'Verification code re-sent.';
        }
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _isRequestingOtp = false;
        _errorMessage = ApiClient.extractErrorMessage(
          e,
          'Could not send a verification code. Please try again.',
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isRequestingOtp = false;
        _errorMessage = 'Could not send a verification code. Please try again.';
      });
    }
  }

  Future<void> _verifyOtp() async {
    if (_isRequestingOtp) {
      setState(() => _errorMessage = 'Requesting OTP, please wait a moment...');
      return;
    }

    final code = _otpController.text.trim();
    if (code.length != 6 || int.tryParse(code) == null) {
      setState(() =>
          _errorMessage = 'Please enter a valid 6-digit numeric verification code');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await ApiClient().dio.post('/auth/otp/verify', data: {
        'phone_or_email': widget.contact,
        'otp_code': code,
        'otp_type': widget.isRegistration ? 'registration' : 'login',
      });

      if (res.data['verified'] == true) {
        await ref.read(authProvider.notifier).fetchCurrentUser();
        if (!mounted) return;
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const HomeDashboardScreen()),
          (route) => false,
        );
      } else {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _errorMessage = 'Verification failed. Please check the code.';
        });
      }
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = ApiClient.extractErrorMessage(
          e,
          'Could not verify the code. Please try again.',
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Unexpected error during OTP verification.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verify Phone')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Enter Verification Code',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                'We have dispatched a 6-digit code to ${widget.contact}.',
                style: const TextStyle(
                    fontSize: 14, color: AppColors.textSecondaryLight),
              ),
              const SizedBox(height: 24),

              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.accentLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: AppColors.accent.withValues(alpha: 0.4)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline,
                        color: AppColors.primary, size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Development Mode: Simulated OTP active. Pre-filled standard test code is 123456.',
                        style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              if (_isRequestingOtp) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
              ],
              if (_statusMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  _statusMessage!,
                  style: const TextStyle(
                    color: AppColors.success,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 24),

              TextField(
                controller: _otpController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 24,
                    letterSpacing: 8,
                    fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: '123456',
                  errorText: _errorMessage,
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _isRequestingOtp || _isLoading
                      ? null
                      : () => _requestOtp(showBanner: true),
                  child: const Text('Resend OTP'),
                ),
              ),
              const SizedBox(height: 20),

              AppButton(
                text: 'Verify & Proceed',
                isLoading: _isLoading,
                onPressed: _verifyOtp,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
