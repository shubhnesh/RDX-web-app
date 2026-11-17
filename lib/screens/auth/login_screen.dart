import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../core/router/app_router.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/custom_button.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phoneController = TextEditingController();
  bool _isRequestingOtp = false;

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  bool _validatePhoneRequirements() =>
      RegExp(r'^\d{10}$').hasMatch(_phoneController.text);

  Future<void> _continueWithPhone() async {
    if (!_validatePhoneRequirements()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid phone number')),
      );
      return;
    }
    final fullPhone = '+91${_phoneController.text}';
    setState(() => _isRequestingOtp = true);
    try {
      await ref.read(otpControllerProvider.notifier).sendOtp(fullPhone);
      if (!mounted) return;
      context.push(AppRoutes.otp, extra: fullPhone);
    } finally {
      if (mounted) setState(() => _isRequestingOtp = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final otpState = ref.watch(otpControllerProvider);
    final busy = otpState.isLoading || _isRequestingOtp;
    final canContinue = _validatePhoneRequirements() && !busy;

    return Scaffold(
      backgroundColor: AppColors.background,
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: context.defaultScreenPadding(
                  top: context.h(40), bottom: context.h(14)),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight -
                      context.h(80), // account for vertical padding
                ),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      // ─── Top content ───
                      SizedBox(height: context.h(40)),
                      SvgPicture.asset(
                        'assets/images/logo/rdx_logo_text.svg',
                        height: context.h(30),
                        fit: BoxFit.contain,
                      ),
                      SizedBox(height: context.h(10)),
                      Text('We Serve Passion',
                          style: AppTextStyles.body(context)),
                      SizedBox(height: context.h(50)),
                      Container(
                        padding: EdgeInsets.all(context.w(20)),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(context.w(30)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Log in',
                              style: AppTextStyles.h2(context),
                            ),
                            SizedBox(height: context.h(10)),
                            Text(
                              'Enter your mobile number to continue.',
                              style: AppTextStyles.bodySmall(context),
                            ),
                            SizedBox(height: context.h(30)),
                            Container(
                              height: context.h(70),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceLight,
                                borderRadius:
                                    BorderRadius.circular(context.w(20)),
                              ),
                              child: Row(
                                children: [
                                  Padding(
                                    padding: EdgeInsets.symmetric(
                                        horizontal: context.w(40)),
                                    child: Text(
                                      '+91',
                                      style: AppTextStyles.body(context),
                                    ),
                                  ),
                                  Container(
                                    width: context.w(1),
                                    height: context.h(40),
                                    color: AppColors.border,
                                  ),
                                  Expanded(
                                    child: Padding(
                                      padding: EdgeInsets.symmetric(
                                          horizontal: context.w(40)),
                                      child: TextField(
                                        controller: _phoneController,
                                        keyboardType: TextInputType.phone,
                                        maxLength: 10,
                                        inputFormatters: [
                                          FilteringTextInputFormatter
                                              .digitsOnly,
                                          LengthLimitingTextInputFormatter(10),
                                        ],
                                        onChanged: (_) => setState(() {}),
                                        style: AppTextStyles.body(context),
                                        decoration: InputDecoration(
                                          counterText: '',
                                          border: InputBorder.none,
                                          hintText: 'Mobile number',
                                          hintStyle: AppTextStyles.body(context)
                                              .copyWith(
                                                  color: AppColors.textMuted),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: context.h(20)),
                            CustomButton(
                              label: 'Login',
                              isLoading: busy,
                              isEnabled: canContinue,
                              disabledBackgroundColor:
                                  AppColors.surfaceElevated,
                              disabledTextColor: AppColors.textSecondary,
                              onPressed: _continueWithPhone,
                            ),
                          ],
                        ),
                      ),

                      // This Spacer pushes the terms text to the bottom
                      const Spacer(),

                      Padding(
                        padding: EdgeInsets.only(bottom: context.h(4)),
                        child: Text.rich(
                          TextSpan(
                            text: 'By continuing, you agree to our ',
                            style: AppTextStyles.bodySmall(context),
                            children: [
                              TextSpan(
                                text: 'Terms of Service',
                                style: AppTextStyles.bodySmallSemi(context)
                                    .copyWith(color: AppColors.primaryRed),
                              ),
                              const TextSpan(text: ' and '),
                              TextSpan(
                                text: 'Privacy Policy',
                                style: AppTextStyles.bodySmallSemi(context)
                                    .copyWith(color: AppColors.primaryRed),
                              ),
                            ],
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
