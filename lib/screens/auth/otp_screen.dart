import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  // Inline error shown under the boxes (replaces the snackbar for bad codes).
  String? _errorText;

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

  // "+919876543210" -> "+91 98765 43210"
  String get _prettyPhone {
    final p = widget.phoneNumber;
    if (p.length == 13 && p.startsWith('+91')) {
      return '+91 ${p.substring(3, 8)} ${p.substring(8)}';
    }
    return p;
  }

  // Fires automatically the instant the 6th digit is entered.
  Future<void> _verify(String smsCode) async {
    if (_isVerifying || smsCode.length < 6) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _isVerifying = true;
      _errorText = null;
    });

    try {
      final success =
          await ref.read(otpControllerProvider.notifier).verifyOtp(smsCode);

      if (!mounted) return;
      if (!success) {
        HapticFeedback.mediumImpact();
        final error = ref.read(otpControllerProvider).error;
        _otpController.clear();
        setState(() {
          _isVerifying = false;
          _errorText = error?.toString() ?? 'Invalid code. Please try again.';
        });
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

  void _resend() {
    HapticFeedback.selectionClick();
    _otpController.clear();
    setState(() => _errorText = null);
    ref.read(otpControllerProvider.notifier).sendOtp(widget.phoneNumber);
    _startTimer();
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
    final fieldWidth = ((availableWidth - (spacing * 5)) / 6).clamp(
      context.w(58),
      context.w(68),
    );
    final fieldHeight = fieldWidth * 1.15;
    final hasError = _errorText != null;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Padding(
            padding: context.defaultScreenPadding(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AppBackButton(),
                SizedBox(height: context.h(32)),

                // ─── Icon badge ───
                Container(
                  height: context.w(64),
                  width: context.w(64),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primaryRed.withAlpha(30),
                    border:
                        Border.all(color: AppColors.primaryRed.withAlpha(90)),
                  ),
                  child: Icon(
                    Icons.sms_outlined,
                    color: AppColors.primaryRed,
                    size: context.w(28),
                  ),
                ),
                SizedBox(height: context.h(24)),

                Text('Verify Your Number', style: AppTextStyles.h1(context)),
                SizedBox(height: context.h(10)),
                Text("We've sent a 6-digit verification code to",
                    style: AppTextStyles.body(context)),
                SizedBox(height: context.h(8)),
                Row(
                  children: [
                    Text(_prettyPhone,
                        style: AppTextStyles.bodyLarge(context)
                            .copyWith(color: AppColors.primaryRed)),
                    SizedBox(width: context.w(10)),
                    GestureDetector(
                      onTap: _isVerifying ? null : () => context.pop(),
                      child: Icon(
                        Icons.edit_outlined,
                        size: context.w(18),
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: context.h(36)),

                // ─── OTP boxes ───
                PinCodeTextField(
                  appContext: context,
                  length: 6,
                  controller: _otpController,
                  keyboardType: TextInputType.number,
                  animationType: AnimationType.scale,
                  animationDuration: const Duration(milliseconds: 150),
                  autoFocus: true,
                  autoDisposeControllers: false,
                  enablePinAutofill: true,
                  enabled: !_isVerifying,
                  cursorColor: AppColors.primaryRed,
                  textStyle: AppTextStyles.h3(context),
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  pinTheme: PinTheme(
                    shape: PinCodeFieldShape.box,
                    borderRadius: BorderRadius.circular(context.w(14)),
                    fieldHeight: fieldHeight,
                    fieldWidth: fieldWidth,
                    fieldOuterPadding: EdgeInsets.zero,
                    borderWidth: 1.4,
                    activeColor: AppColors.primaryRed,
                    selectedColor: AppColors.primaryRed,
                    inactiveColor:
                        hasError ? AppColors.primaryRed : AppColors.border,
                    activeFillColor: AppColors.surfaceLight,
                    selectedFillColor: AppColors.surfaceLight,
                    inactiveFillColor: AppColors.surface,
                  ),
                  enableActiveFill: true,
                  onCompleted: _verify,
                  onChanged: (_) {
                    if (_errorText != null) setState(() => _errorText = null);
                  },
                ),

                // ─── Inline error ───
                AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  alignment: Alignment.topLeft,
                  child: hasError
                      ? Padding(
                          padding: EdgeInsets.only(top: context.h(4)),
                          child: Text(
                            _errorText!,
                            style: AppTextStyles.overline(context)
                                .copyWith(color: AppColors.primaryRed),
                          ),
                        )
                      : const SizedBox(width: double.infinity),
                ),
                SizedBox(height: context.h(24)),

                // ─── Resend ───
                Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: _secondsLeft > 0
                        ? Container(
                            key: const ValueKey('timer'),
                            padding: EdgeInsets.symmetric(
                                horizontal: context.w(18),
                                vertical: context.h(10)),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius:
                                  BorderRadius.circular(context.w(30)),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Text(
                              'Resend code in 00:${_secondsLeft.toString().padLeft(2, '0')}',
                              style: AppTextStyles.bodySmall(context),
                            ),
                          )
                        : GestureDetector(
                            key: const ValueKey('resend'),
                            onTap: _isVerifying ? null : _resend,
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: context.w(22),
                                  vertical: context.h(10)),
                              decoration: BoxDecoration(
                                color: AppColors.primaryRed.withAlpha(30),
                                borderRadius:
                                    BorderRadius.circular(context.w(30)),
                                border: Border.all(
                                    color: AppColors.primaryRed.withAlpha(120)),
                              ),
                              child: Text(
                                'Resend OTP',
                                style: AppTextStyles.bodyLarge(context)
                                    .copyWith(color: AppColors.primaryRed),
                              ),
                            ),
                          ),
                  ),
                ),
                SizedBox(height: context.h(30)),

                // ─── Verifying loader ───
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: _isVerifying
                      ? Center(
                          key: const ValueKey('loading'),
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
                        )
                      : const SizedBox(
                          key: ValueKey('idle'), width: double.infinity),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}