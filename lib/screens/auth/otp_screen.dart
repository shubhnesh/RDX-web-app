import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../core/router/app_router.dart';
import '../../providers/auth_provider.dart';
import '../../providers/bootstrap_provider.dart';
import '../../services/first_login_setup_service.dart';
import '../../services/referral_service.dart';
import '../../services/user_service.dart';
import '../../widgets/app_back_button.dart';

class OtpScreen extends ConsumerStatefulWidget {
  final String phoneNumber;
  const OtpScreen({super.key, required this.phoneNumber});

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  final _otpController = TextEditingController();
  Timer? _timer;
  int _secondsLeft = 30;

  // Drives the loader. Only ever set to true from _verify(), which is only
  // ever called once all 6 digits are entered (onCompleted below) — so the
  // loader can never appear while the boxes are still being filled.
  bool _isVerifying = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _secondsLeft = 30;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsLeft == 0) {
        timer.cancel();
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  // Fires automatically the instant the 6th digit is entered.
  Future<void> _verify(String smsCode) async {
    if (_isVerifying || smsCode.length < 6) return;
    setState(() => _isVerifying = true);

    try {
      final success =
          await ref.read(otpControllerProvider.notifier).verifyOtp(smsCode);

      if (!mounted) return;
      if (!success) {
        setState(() => _isVerifying = false);
        final error = ref.read(otpControllerProvider).error;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error ?? 'Invalid code. Please try again.')),
        );
        _otpController.clear();
        setState(() {});
        return;
      }

      await UserService().ensureUserDoc();
      if (!mounted) return;

      try {
        final referralOverview = await ReferralService().getOverview(
          forceRefresh: true,
        );
        if (referralOverview.opportunityOpen) {
          if (!mounted) return;
          context.go(AppRoutes.firstLoginReferral);
          return;
        }
      } catch (error) {
        debugPrint(
            '[Referral] Could not check first-login opportunity: $error');
      }

      if (await FirstLoginSetupService.shouldShowProfileSetup) {
        if (!mounted) return;
        context.go(AppRoutes.firstLoginSetup);
        return;
      }
      // Theme selection screen disabled for first-time login
      // if (!await FirstLoginSetupService.isThemeModeSelected) {
      //   if (!mounted) return;
      //   context.go(AppRoutes.firstLoginTheme);
      //   return;
      // }

      if (!mounted) return;
      final bootstrapFuture = ref.read(appBootstrapProvider.future);
      context.go(AppRoutes.home);
      unawaited(
          bootstrapFuture.catchError((Object error, StackTrace stackTrace) {
        debugPrint('App bootstrap after OTP sign-in failed: $error');
      }));
    } catch (error, stackTrace) {
      debugPrint('Could not continue after OTP verification: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      setState(() => _isVerifying = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not finish signing in. Please try again.'),
        ),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Compute a pin-box width that always fits 6 boxes + spacing on any
    // screen, instead of a fixed size that can overflow narrow devices.
    final horizontalPadding = context.screenGutter; // matches page padding
    final spacing = context.w(3);
    final availableWidth = MediaQuery.sizeOf(context).width -
        (horizontalPadding * 2) -
        (spacing * 4);
    // final fieldWidth = (availableWidth / 6).clamp(context.w(38), context.w(52));
    final fieldWidth = ((availableWidth - (spacing * 5)) / 6).clamp(
      context.w(58),
      context.w(68),
    );
    final fieldHeight = fieldWidth * 1.15;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: context.defaultScreenPadding(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AppBackButton(),
              SizedBox(height: context.h(40)),
              Text('Verify Your Number', style: AppTextStyles.h1(context)),
              SizedBox(height: context.h(10)),
              Text("We've sent a 6-digit verification code to",
                  style: AppTextStyles.body(context)),
              SizedBox(height: context.h(10)),
              Text(widget.phoneNumber,
                  style: AppTextStyles.bodyLarge(context)
                      .copyWith(color: AppColors.primaryRed)),
              SizedBox(height: context.h(40)),
              PinCodeTextField(
                appContext: context,
                length: 6,
                controller: _otpController,
                keyboardType: TextInputType.number,
                animationType: AnimationType.fade,
                autoFocus: true,
                autoDisposeControllers: false,
                enablePinAutofill: true,
                textStyle: AppTextStyles.h3(context),
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                // mainAxisAlignment: MainAxisAlignment.center,
                pinTheme: PinTheme(
                  shape: PinCodeFieldShape.box,
                  borderRadius: BorderRadius.circular(context.w(10)),
                  fieldHeight: fieldHeight,
                  fieldWidth: fieldWidth,
                  fieldOuterPadding: EdgeInsets.zero,
                  borderWidth: 1.4,
                  activeColor: AppColors.primaryRed,
                  selectedColor: AppColors.primaryRed,
                  inactiveColor: AppColors.border,
                  activeFillColor: AppColors.surface,
                  selectedFillColor: AppColors.surface,
                  inactiveFillColor: AppColors.surface,
                ),
                enableActiveFill: true,
                onCompleted: _verify,
                onChanged: (_) {},
              ),
              SizedBox(height: context.h(10)),
              Center(
                child: _secondsLeft > 0
                    ? Text(
                        'RESEND CODE IN  00:${_secondsLeft.toString().padLeft(2, '0')}',
                        style: AppTextStyles.body(context))
                    : GestureDetector(
                        onTap: () {
                          _otpController.clear();
                          ref
                              .read(otpControllerProvider.notifier)
                              .sendOtp(widget.phoneNumber);
                          _startTimer();
                        },
                        child: Text('RESEND OTP',
                            style: AppTextStyles.bodyLarge(context)
                                .copyWith(color: AppColors.primaryRed)),
                      ),
              ),
              SizedBox(height: context.h(30)),
              if (_isVerifying)
                Center(
                  child: Column(
                    children: [
                      SizedBox(
                        height: context.h(30),
                        width: context.h(30),
                        child: const CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: AppColors.primaryRed,
                        ),
                      ),
                      SizedBox(height: context.h(10)),
                      Text(
                        'Verifying...',
                        style: AppTextStyles.bodySmall(context),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
