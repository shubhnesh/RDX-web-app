import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import '../../core/errors/error_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/error_utils.dart';
import '../../core/utils/responsive.dart';
import '../../core/router/app_router.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../main/main_bottom_nav.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/rdx_header.dart';
import '../../widgets/screen_loading_shimmers.dart';

class SettingScreen extends ConsumerWidget {
  const SettingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(profileControllerProvider);
    if (profileAsync.isScreenError) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: screenErrorView(
          profileAsync.error!,
          stackTrace: profileAsync.stackTrace,
          onRetry: () => ref.read(profileControllerProvider.notifier).load(),
          onBack: () => context.go(AppRoutes.home),
        ),
      );
    }
    final profile = profileAsync.valueOrNull;
    final initial = RdxHeader.accountInitial(profile?.fullName);
    final gutter = context.screenGutter;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        leading: Padding(
          padding: EdgeInsets.only(left: gutter),
          child: AppBackButton(
            onTap: () => context.go(AppRoutes.home),
          ),
        ),
        title: Text('Settings', style: AppTextStyles.h3(context)),
        actions: [
          IconButton(
            onPressed: () => context.push(AppRoutes.notifications),
            tooltip: 'Notifications',
            icon: Icon(
              Icons.notifications_none,
              color: AppColors.textPrimary,
              size: context.w(28),
            ),
          ),
          SizedBox(width: gutter),
        ],
      ),
      body: profileAsync.isLoading
          ? const ProfileLoadingShimmer()
          : ListView(
              padding: context.defaultScreenPadding(
                top: context.h(12),
                bottom: MainBottomNav.contentClearance(context),
              ),
              children: [
                // Profile header card
                Container(
                  padding: EdgeInsets.all(context.w(16)),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(context.w(14)),
                  ),
                  child: InkWell(
                    onTap: () => context.push(AppRoutes.personalInfo),
                    borderRadius: BorderRadius.circular(context.w(14)),
                    child: Row(
                      children: [
                        SizedBox(
                          height: context.h(56),
                          width: context.h(56),
                          child: DecoratedBox(
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.surfaceLight,
                            ),
                            child: Center(
                              child: initial == null
                                  ? Icon(
                                      Icons.person,
                                      color: AppColors.textPrimary,
                                      size: context.h(28),
                                    )
                                  : Text(
                                      initial,
                                      style: TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: context.w(32),
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                        SizedBox(width: context.w(14)),
                        Expanded(
                          child: Text(
                            profile?.fullName.isNotEmpty == true
                                ? profile!.fullName
                                : 'Guest',
                            style: AppTextStyles.h3(context),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right,
                          color: AppColors.textMuted,
                          size: context.w(22),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: context.h(28)),
                Text(
                  'ACCOUNT SETTINGS',
                  style: AppTextStyles.bodySmallSemi(context)
                      .copyWith(letterSpacing: 0.8),
                ),
                SizedBox(height: context.h(12)),
                _settingsTile(
                  context,
                  Icons.credit_card,
                  'Payment Methods',
                  () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Payment methods coming soon')),
                    );
                  },
                ),
                SizedBox(height: context.h(10)),
                _settingsTile(
                  context,
                  Icons.near_me_outlined,
                  'Saved Addresses',
                  () => context.push(AppRoutes.savedAddresses),
                ),
                SizedBox(height: context.h(28)),
                Text(
                  'APP SETTINGS',
                  style: AppTextStyles.bodySmallSemi(context)
                      .copyWith(letterSpacing: 0.8),
                ),
                SizedBox(height: context.h(12)),
                // Theme option temporarily disabled
                // _settingsTile(
                //   context,
                //   Icons.palette_outlined,
                //   'Theme',
                //   () => context.push(AppRoutes.themeSettings),
                // ),
                // SizedBox(height: context.h(10)),
                _settingsTile(
                  context,
                  Icons.language_rounded,
                  'Language',
                  () => context.push(AppRoutes.languageSettings),
                ),
                SizedBox(height: context.h(28)),
                Text(
                  'REWARDS & REFERRALS',
                  style: AppTextStyles.bodySmallSemi(context)
                      .copyWith(letterSpacing: 0.8),
                ),
                SizedBox(height: context.h(12)),
                _settingsTile(
                  context,
                  Icons.stars_outlined,
                  'Rewards',
                  () => context.push(AppRoutes.rewards),
                ),
                SizedBox(height: context.h(10)),
                _settingsTile(
                  context,
                  Icons.card_giftcard_outlined,
                  'Refer & Earn',
                  () => context.push(AppRoutes.referrals),
                ),
                SizedBox(height: context.h(28)),
                Text(
                  'HELP & SUPPORT',
                  style: AppTextStyles.bodySmallSemi(context)
                      .copyWith(letterSpacing: 0.8),
                ),
                SizedBox(height: context.h(12)),
                _settingsTile(
                  context,
                  Icons.help_outline,
                  'Support',
                  () => context.push(AppRoutes.helpCenter),
                ),
                SizedBox(height: context.h(10)),
                _settingsTile(
                  context,
                  Icons.shield_outlined,
                  'Legal',
                  () => context.push(AppRoutes.legal),
                ),
                SizedBox(height: context.h(28)),
                CustomButton(
                  label: 'Sign Out',
                  type: CustomButtonType.tertiary,
                  onPressed: () async {
                    final confirmed = await showConfirmationDialog(
                      context,
                      title: 'Sign out',
                      message: 'Are you sure you want to sign out?',
                      confirmLabel: 'Sign out',
                    );
                    if (!confirmed || !context.mounted) return;

                    try {
                      await ref.read(authServiceProvider).signOut();
                      if (context.mounted) context.go(AppRoutes.login);
                    } catch (error, stackTrace) {
                      if (!context.mounted) return;
                      final exception = ErrorHandler.handle(
                        error,
                        stackTrace: stackTrace,
                        context: 'Settings',
                        operation: 'sign out',
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(exception.message),
                        ),
                      );
                    }
                  },
                ),
                SizedBox(height: context.h(28)),
                const _Footer(),
                // SizedBox(height: context.h(16)),
                // Center(
                //   child: Text(
                //     'App Version 4.12.0-b',
                //     style: AppTextStyles.bodySmall(context).copyWith(//       color: AppColors.textMuted, //),
                //   ),
                // ),
              ],
            ),
    );
  }

  Widget _settingsTile(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
            horizontal: context.w(14), vertical: context.h(14)),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(context.w(12)),
        ),
        child: Row(
          children: [
            Container(
              height: context.h(40),
              width: context.h(40),
              decoration: BoxDecoration(
                color: AppColors.surfaceLight,
                borderRadius: BorderRadius.circular(context.w(10)),
              ),
              child:
                  Icon(icon, color: AppColors.textPrimary, size: context.w(24)),
            ),
            SizedBox(width: context.w(12)),
            Expanded(
              child: Text(label, style: AppTextStyles.bodyLarge(context)),
            ),
            Icon(
              Icons.chevron_right,
              color: AppColors.textMuted,
              size: context.w(22),
            ),
          ],
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: context.w(70),
          height: context.h(30),
          child: SvgPicture.asset(
            'assets/images/logo/rdx_logo_text.svg',
            fit: BoxFit.contain,
            colorFilter: const ColorFilter.mode(
              AppColors.textMuted,
              BlendMode.srcIn,
            ),
          ),
        ),
        SizedBox(height: context.h(4)),
        Text(
          'We Serve Passion',
          style: AppTextStyles.bodySmall(context)
              .copyWith(color: AppColors.textMuted),
        ),
        SizedBox(height: context.h(10)),
        Text(
          '© ${DateTime.now().year} RDX. All rights reserved.',
          style: AppTextStyles.caption(context)
              .copyWith(color: AppColors.textMuted),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
