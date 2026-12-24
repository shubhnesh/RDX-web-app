import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rdx_app/screens/home/widgets/promo_coupon_carousel.dart';
import 'package:rdx_app/screens/home/widgets/video_promo_carousel.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/errors/error_handler.dart';
import '../../core/utils/error_utils.dart';
import '../../core/utils/responsive.dart';
import '../../core/router/app_router.dart';
import '../../models/address_model.dart';
import '../../models/category_model.dart';
import '../../models/product_model.dart';
import '../../providers/address_provider.dart';
import '../../providers/category_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/coupon_provider.dart';
import '../../providers/filter_provider.dart';
import '../../providers/offer_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/reward_provider.dart';
import '../../providers/home_visibility_provider.dart';
import '../../widgets/rdx_header.dart';
import '../../widgets/empty_state_message.dart';
import '../../widgets/promo_style_card.dart';
import '../menu/widgets/menu_item_card.dart';
import '../../widgets/screen_loading_shimmers.dart';
import '../../widgets/priority_bottom_sheet.dart';
import '../../widgets/shimmer_skeleton.dart';
import '../../widgets/fade_rise_in.dart';

class _QuickPick {
  final String label;
  final String subCategoryId;
  final IconData icon;

  const _QuickPick({
    required this.label,
    required this.subCategoryId,
    required this.icon,
  });
}

class HomeTab extends ConsumerStatefulWidget {
  const HomeTab({super.key});

  @override
  ConsumerState<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends ConsumerState<HomeTab> {
  static const int _sectionsPerPage = 2;
  static const int _totalSectionCount = 7;

  int _loadedSectionCount = _sectionsPerPage;
  bool _isLoadingSectionPage = false;

  void _exploreMenu({String? category}) {
    ref.read(menuProvider.notifier).state = category;
    ref.read(selectedFilterTypeProvider.notifier).state =
        MenuFilterType.category;
    ref.read(selectedFilterValueProvider.notifier).state = null;
    ref.read(selectedMenuSortOrderProvider.notifier).state = MenuSortOrder.none;
    ref.read(menuFilterResultProvider.notifier).state = null;
    ref.read(searchQueryProvider.notifier).state = '';
    ref.read(menuBrowseRequestProvider.notifier).state++;
    context.go(AppRoutes.menu);
  }

  bool _onHomeScroll(ScrollNotification notification) {
    if (notification is! ScrollUpdateNotification ||
        notification.metrics.axis != Axis.vertical ||
        notification.metrics.extentAfter >= context.h(200) ||
        _isLoadingSectionPage ||
        _loadedSectionCount >= _totalSectionCount) {
      return false;
    }

    _isLoadingSectionPage = true;
    setState(() {
      _loadedSectionCount =
          math.min(_loadedSectionCount + _sectionsPerPage, _totalSectionCount);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isLoadingSectionPage = false;
    });
    return false;
  }

  Future<void> _openAddressSelector(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final address = await context.push<AddressModel>(
      AppRoutes.savedAddresses,
      extra: true,
    );
    if (address != null) {
      ref.read(selectedAddressProvider.notifier).state = address;
    }
  }

  void _openQuickPickSheet(
    BuildContext context,
    WidgetRef ref,
    _QuickPick pick,
  ) async {
    // Highlight the tapped button immediately, then give the user a brief
    // moment to see it before the sheet slides up.
    ref.read(menuProvider.notifier).state = pick.label;
    await Future<void>.delayed(const Duration(milliseconds: 110));
    if (!context.mounted) return;

    showPriorityBottomSheet<void>(
      context: context,
      ref: ref,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          minChildSize: 0.35,
          maxChildSize: 0.92,
          snap: true,
          snapSizes: const [0.72, 0.92],
          shouldCloseOnMinExtent: true,
          builder: (context, scrollController) {
            return Material(
              color: AppColors.surface,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(context.w(25)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      context.w(10),
                      context.h(12),
                      context.w(10),
                      0,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        pick.label,
                        style: AppTextStyles.h3(context),
                      ),
                    ),
                  ),
                  SizedBox(height: context.h(14)),
                  Expanded(
                    child: _QuickPickProducts(
                      pick: pick,
                      scrollController: scrollController,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      if (context.mounted && ref.read(menuProvider) == pick.label) {
        ref.read(menuProvider.notifier).state = null;
      }
    });
  }

  static IconData _iconFor(String name) {
    final key = name.trim().toLowerCase();
    if (key.contains('pizza')) return Icons.local_pizza_rounded;
    if (key.contains('noodle') ||
        key.contains('ramen') ||
        key.contains('chow')) {
      return Icons.ramen_dining_rounded;
    }
    if (key.contains('momo') || key.contains('dumpling')) {
      return Icons.rice_bowl_rounded;
    }
    if (key.contains('burger') || key.contains('sandwich')) {
      return Icons.lunch_dining_rounded;
    }
    if (key.contains('roll')) return Icons.fastfood_rounded;
    if (key.contains('shake') ||
        key.contains('drink') ||
        key.contains('beverage') ||
        key.contains('coffee') ||
        key.contains('cafe') ||
        key.contains('mojito')) {
      return Icons.local_cafe_rounded;
    }
    if (key.contains('dessert') ||
        key.contains('ice') ||
        key.contains('sweet') ||
        key.contains('cake')) {
      return Icons.icecream_rounded;
    }
    if (key.contains('breakfast')) return Icons.free_breakfast_rounded;
    return Icons.restaurant_rounded;
  }

  static const _allowedStarterSubs = [
    'momo',
    'momos',
    'pizza',
    'pizzas',
    'noodle',
    'noodles',
    'burger',
    'burgers',
    'roll',
    'rolls',
  ];
  static const _allowedBeverageSubs = [
    'shake',
    'shakes',
    'mojito',
    'mojitos',
  ];

  /// Loose subcategory name match (handles plurals / partial names).
  static bool _subNameMatches(String name, String allowed) {
    final n = name.trim().toLowerCase();
    final a = allowed.trim().toLowerCase();
    if (n.isEmpty || a.isEmpty) return false;
    if (n == a) return true;
    if (n == '${a}s' || a == '${n}s') return true;
    if (n.startsWith(a) || a.startsWith(n)) return true;
    if (n.contains(a) || a.contains(n)) return true;
    return false;
  }

  static List<_QuickPick> _buildQuickPicks(List<CategoryModel> categories) {
    final picks = <_QuickPick>[];
    final seenIds = <String>{};
    final seenLabels = <String>{};

    CategoryModel? starters;
    CategoryModel? beverages;
    for (final c in categories) {
      final n = c.name.trim().toLowerCase();
      if (n == 'starters' || n == 'starter') starters = c;
      if (n == 'beverages' || n == 'beverage' || n == 'drinks') {
        beverages = c;
      }
    }

    void addFromCategory(
      CategoryModel? category,
      List<String> allowedNames,
    ) {
      if (category == null) return;
      for (final allowed in allowedNames) {
        for (final s in category.subcategories) {
          if (!_subNameMatches(s.name, allowed)) continue;
          final id = s.id.trim();
          final labelKey = s.name.trim().toLowerCase();
          if (id.isNotEmpty && seenIds.contains(id)) continue;
          if (seenLabels.contains(labelKey)) continue;
          if (id.isNotEmpty) seenIds.add(id);
          seenLabels.add(labelKey);
          picks.add(
            _QuickPick(
              label: s.name,
              subCategoryId: s.id,
              icon: _iconFor(s.name),
            ),
          );
          break;
        }
      }
    }

    addFromCategory(starters, _allowedStarterSubs);
    addFromCategory(beverages, _allowedBeverageSubs);

    // Include quick-pick subcategories even when they are nested under a
    // different parent category.
    for (final category in categories) {
      if (identical(category, starters) || identical(category, beverages)) {
        continue;
      }
      addFromCategory(category, _allowedStarterSubs);
      addFromCategory(category, _allowedBeverageSubs);
    }

    void addFallbackPick(String label) {
      if (picks.any((pick) => _subNameMatches(pick.label, label))) return;
      picks.add(
        _QuickPick(
          label: label,
          subCategoryId: '',
          icon: _iconFor(label),
        ),
      );
    }

    addFallbackPick('Roll');
    addFallbackPick('Mojito');

    return picks;
  }

  @override
  Widget build(BuildContext context) {
    final videoHeight = context.h(320);
    final overlap = context.h(6);
    final headerHeight = MediaQuery.paddingOf(context).top + context.h(56);
    final contentSections = <Widget>[
      FadeRiseIn(
        key: const ValueKey('whats-new-section'),
        delay: Duration.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader(
              context,
              'What\'s New',
              icon: Icons.confirmation_number_rounded,
              subtitle: 'Fresh offers and updates, just for you.',
            ),
            SizedBox(height: context.h(14)),
            const PromoCouponCarousel(),
            SizedBox(height: context.h(36)),
          ],
        ),
      ),
      FadeRiseIn(
        key: const ValueKey('popular-section'),
        delay: const Duration(milliseconds: 80),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader(
              context,
              'Popular Right Now',
              icon: Icons.star_rounded,
              subtitle: 'Tasty favorites loved by everyone.',
            ),
            SizedBox(height: context.h(14)),
            Consumer(
              builder: (context, ref, _) => FadeRiseSwitcher(
                child: ref.watch(popularProductsProvider).when(
                      data: (products) {
                        if (products.isEmpty) {
                          return Padding(
                            padding:
                                EdgeInsets.symmetric(vertical: context.h(32)),
                            child: Center(
                              child: Text(
                                'No popular items yet',
                                style: AppTextStyles.body(context)
                                    .copyWith(color: AppColors.textMuted),
                              ),
                            ),
                          );
                        }
                        return _buildProductList(context, products);
                      },
                      loading: () => const HomeProductCarouselLoadingShimmer(),
                      error: (_, __) => Padding(
                        padding: EdgeInsets.symmetric(vertical: context.h(40)),
                        child: Center(
                          child: Text(
                            'Something went wrong',
                            style: AppTextStyles.body(context),
                          ),
                        ),
                      ),
                    ),
              ),
            ),
            SizedBox(height: context.h(36)),
          ],
        ),
      ),
      FadeRiseIn(
        key: const ValueKey('top-selling-section'),
        delay: Duration.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader(
              context,
              'Top Selling This Week',
              icon: Icons.trending_up_rounded,
              subtitle: 'This week\'s most-loved dishes.',
            ),
            SizedBox(height: context.h(14)),
            Consumer(
              builder: (context, ref, _) => FadeRiseSwitcher(
                child: ref.watch(topSellingProductsProvider).when(
                      data: (products) {
                        if (products.isEmpty) {
                          return Padding(
                            padding:
                                EdgeInsets.symmetric(vertical: context.h(24)),
                            child: Center(
                              child: Text(
                                'Top sellers will appear after orders are placed.',
                                textAlign: TextAlign.center,
                                style: AppTextStyles.body(context)
                                    .copyWith(color: AppColors.textMuted),
                              ),
                            ),
                          );
                        }
                        return _buildTopSellingProducts(context, products);
                      },
                      loading: () => const HomeProductCarouselLoadingShimmer(),
                      error: (_, __) => Padding(
                        padding: EdgeInsets.symmetric(vertical: context.h(20)),
                        child: Center(
                          child: Column(
                            children: [
                              Text(
                                'Could not load top sellers.',
                                style: AppTextStyles.body(context),
                              ),
                              TextButton(
                                onPressed: () =>
                                    ref.invalidate(topSellingProductsProvider),
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
              ),
            ),
            SizedBox(height: context.h(36)),
          ],
        ),
      ),
      FadeRiseIn(
        key: const ValueKey('combos-section'),
        delay: const Duration(milliseconds: 160),
        child: Consumer(
          builder: (context, ref, _) => _buildCategoryProductsSection(
            context,
            productsAsync: ref.watch(productsProvider),
            title: 'Combo Cravings',
            subtitle: 'The perfect pairings for every craving.',
            categoryMatch: 'combo',
            icon: Icons.lunch_dining_rounded,
            onExplore: () => _exploreMenu(category: 'Combos'),
          ),
        ),
      ),
      FadeRiseIn(
        key: const ValueKey('shakes-section'),
        delay: const Duration(milliseconds: 80),
        child: Consumer(
          builder: (context, ref, _) => _buildCategoryProductsSection(
            context,
            productsAsync: ref.watch(productsProvider),
            title: 'Shakes',
            subtitle: 'Cool, creamy sips for every mood.',
            categoryMatch: 'shake',
            icon: Icons.local_cafe_rounded,
            onExplore: () => _exploreMenu(category: 'Shakes'),
          ),
        ),
      ),
      FadeRiseIn(
        key: const ValueKey('starters-section'),
        delay: const Duration(milliseconds: 160),
        child: Consumer(
          builder: (context, ref, _) => _buildCategoryProductsSection(
            context,
            productsAsync: ref.watch(productsProvider),
            title: 'Starters',
            subtitle: 'Kick off your meal with a delicious bite.',
            categoryMatch: 'starter',
            icon: Icons.restaurant_rounded,
            onExplore: () => _exploreMenu(category: 'Starters'),
          ),
        ),
      ),
    ];
    final visibleProductSectionCount =
        (_loadedSectionCount - 1).clamp(0, contentSections.length);
    final remainingSectionShimmers = math.min(
      _sectionsPerPage,
      _totalSectionCount - _loadedSectionCount,
    );

    return _HomeScreenGate(
      child: FadeRiseSwitcher(
        child: SafeArea(
          top: false,
          bottom: false,
          child: NotificationListener<ScrollNotification>(
            onNotification: _onHomeScroll,
            child: CustomScrollView(
              slivers: [
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _HomeHeroHeaderDelegate(
                    maxExtent: videoHeight,
                    minExtent: headerHeight + overlap,
                    builder: (context, shrinkOffset) => _buildHomeHero(
                      context,
                      shrinkOffset: shrinkOffset,
                      videoHeight: videoHeight,
                      collapsedExtent: headerHeight + overlap,
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: FadeRiseIn(
                    key: const ValueKey('quick-picks-section'),
                    delay: Duration.zero,
                    child: Transform.translate(
                      offset: Offset(0, -overlap),
                      child: Consumer(
                        builder: (context, ref, _) => _buildQuickPicksSection(
                          context,
                          ref,
                          ref.watch(categoriesProvider),
                          ref.watch(menuProvider),
                        ),
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.symmetric(
                    horizontal: context.screenGutter,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      ...contentSections.take(visibleProductSectionCount),
                      for (var index = 0;
                          index < remainingSectionShimmers;
                          index++)
                        _HomeSectionLoadingShimmer(
                          key: ValueKey('home-section-shimmer-$index'),
                        ),
                    ]),
                  ),
                ),
                Consumer(
                  builder: (context, ref, _) => SliverToBoxAdapter(
                    child: SizedBox(
                      height: context.h(72) +
                          (ref.watch(cartProgressOfferProvider) != null
                              ? context.h(60)
                              : 0),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHomeHero(
    BuildContext context, {
    required double shrinkOffset,
    required double videoHeight,
    required double collapsedExtent,
  }) {
    final collapseRange = math.max(videoHeight - collapsedExtent, 1);
    final collapseProgress =
        (shrinkOffset / collapseRange).clamp(0.0, 1.0).toDouble();

    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SizedBox(
            height: videoHeight,
            child: Consumer(
              builder: (context, ref, _) => VideoPromoCarousel(
                isActive: collapseProgress < 1 &&
                    ref.watch(homeScreenVisibleProvider),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: ColoredBox(
              color: Colors.black.withValues(alpha: collapseProgress),
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Container(
            height: collapsedExtent,
            decoration: BoxDecoration(
              color:
                  AppColors.backgroundDark.withValues(alpha: collapseProgress),
              border: Border(
                bottom: BorderSide(
                  color: AppColors.borderStrong.withValues(
                    alpha: collapseProgress,
                  ),
                ),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: context.screenGutter,
                ),
                child: Consumer(
                  builder: (context, ref, _) {
                    final addresses =
                        ref.watch(addressControllerProvider).valueOrNull ??
                            const <AddressModel>[];
                    final defaultAddresses = addresses
                        .where((address) => address.isDefault)
                        .toList();
                    final selectedAddress =
                        ref.watch(selectedAddressProvider) ??
                            (defaultAddresses.isNotEmpty
                                ? defaultAddresses.first
                                : addresses.isEmpty
                                    ? null
                                    : addresses.first);
                    final rewardWallet = ref.watch(rewardWalletProvider(0));

                    return RdxHeader(
                      address: selectedAddress,
                      rewardWallet: rewardWallet,
                      onAddressTap: () => _openAddressSelector(context, ref),
                      onRewardsTap: () => context.push(AppRoutes.rewards),
                      onNotificationsTap: () =>
                          context.push(AppRoutes.notifications),
                      transparent: true,
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        Positioned(
          right: context.screenGutter + context.w(8),
          top: videoHeight - context.h(12) - context.h(30) - context.h(2),
          child: IgnorePointer(
            child: Opacity(
              opacity: 0.16,
              child: SizedBox(
                width: context.w(58),
                height: context.h(24),
                child: SvgPicture.asset(
                  'assets/images/logo/rdx_logo_text.svg',
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickPicksSection(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<CategoryModel>> categoriesAsync,
    String? selectedQuickPick,
  ) {
    final topRadius = Radius.circular(context.w(40));
    final topCorners = BorderRadius.only(
      topLeft: topRadius,
      topRight: topRadius,
    );
    return ClipRRect(
      borderRadius: topCorners,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          context.w(8),
          context.h(36),
          context.w(8),
          context.h(28),
        ),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: topCorners,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildSectionHeader(
              context,
              'Quick Picks',
              icon: Icons.local_fire_department_rounded,
              subtitle: 'Choose a favorite to find more like it.',
            ),
            SizedBox(height: context.h(16)),
            categoriesAsync.when(
              data: (categories) {
                final picks = _buildQuickPicks(categories);
                if (picks.isEmpty) {
                  return Padding(
                    padding: EdgeInsets.symmetric(vertical: context.h(16)),
                    child: Text(
                      'No quick picks yet',
                      style: AppTextStyles.bodySmall(context)
                          .copyWith(color: AppColors.textMuted),
                    ),
                  );
                }
                return _buildMenuRow(
                  context,
                  ref,
                  picks,
                  selectedQuickPick,
                );
              },
              loading: () => const QuickPicksLoadingShimmer(),
              error: (_, __) => const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(
    BuildContext context,
    String title, {
    required IconData icon,
    VoidCallback? onExplore,
    String? subtitle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(context.w(6)),
                    decoration: BoxDecoration(
                      color: AppColors.primaryRedDark.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(context.w(10)),
                    ),
                    child: Icon(
                      icon,
                      color: AppColors.primaryRedDark,
                      size: context.w(20),
                    ),
                  ),
                  SizedBox(width: context.w(10)),
                  Flexible(
                    child: Text(
                      title,
                      style: AppTextStyles.h3Bold(context),
                    ),
                  ),
                ],
              ),
            ),
            if (onExplore != null)
              InkWell(
                onTap: onExplore,
                borderRadius: BorderRadius.circular(context.w(8)),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: context.w(8),
                    vertical: context.h(4),
                  ),
                  child: Text(
                    'Explore',
                    style: AppTextStyles.bodySemi(context)
                        .copyWith(color: AppColors.primaryRedDark),
                  ),
                ),
              ),
          ],
        ),
        if (subtitle != null && subtitle.trim().isNotEmpty) ...[
          SizedBox(height: context.h(5)),
          Padding(
            padding: EdgeInsets.only(left: context.w(42)),
            child: Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodySmall(context)
                  .copyWith(color: AppColors.textMuted),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCategoryProductsSection(
    BuildContext context, {
    required AsyncValue<List<ProductModel>> productsAsync,
    required String title,
    required String categoryMatch,
    required IconData icon,
    required VoidCallback onExplore,
    String? subtitle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(
          context,
          title,
          icon: icon,
          onExplore: onExplore,
          subtitle: subtitle,
        ),
        SizedBox(height: context.h(14)),
        productsAsync.when(
          data: (products) {
            final matchingProducts = _productsForCategory(
              products,
              categoryMatch,
            );
            if (matchingProducts.isEmpty) {
              return Padding(
                padding: EdgeInsets.symmetric(vertical: context.h(24)),
                child: Center(
                  child: Text(
                    'More $title coming soon',
                    style: AppTextStyles.body(context)
                        .copyWith(color: AppColors.textMuted),
                  ),
                ),
              );
            }
            return _CategoryProductsCarousel(products: matchingProducts);
          },
          loading: () => _HomeCategoryLoadingShimmer(
            height: context.h(330),
          ),
          error: (_, __) => Padding(
            padding: EdgeInsets.symmetric(vertical: context.h(24)),
            child: Center(
              child: Text(
                'Could not load $title.',
                style: AppTextStyles.body(context),
              ),
            ),
          ),
        ),
        SizedBox(height: context.h(36)),
      ],
    );
  }

  static List<ProductModel> _productsForCategory(
    List<ProductModel> products,
    String categoryMatch,
  ) {
    final matching = products.where((product) {
      if (!product.isAvailable || product.isConfiguredExtra || product.isDip) {
        return false;
      }
      return _subNameMatches(product.category, categoryMatch) ||
          _subNameMatches(product.subCategory, categoryMatch);
    }).toList()
      ..sort((a, b) {
        final byOrder = a.sortOrder.compareTo(b.sortOrder);
        return byOrder != 0
            ? byOrder
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    return matching.take(5).toList();
  }

  Widget _buildMenuRow(
    BuildContext context,
    WidgetRef ref,
    List<_QuickPick> picks,
    String? selectedMenu,
  ) {
    if (picks.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        const columnCount = 4;
        final gap = context.w(6);
        final tabWidth =
            (constraints.maxWidth - gap * (columnCount - 1)) / columnCount;

        return Wrap(
          spacing: gap,
          runSpacing: context.h(6),
          children: [
            for (final pick in picks)
              SizedBox(
                width: tabWidth,
                height: context.h(34),
                child: _buildQuickPickTab(
                  context,
                  ref,
                  pick,
                  selectedMenu,
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildQuickPickTab(
    BuildContext context,
    WidgetRef ref,
    _QuickPick pick,
    String? selectedMenu,
  ) {
    final isSelected = selectedMenu != null &&
        selectedMenu.toLowerCase() == pick.label.toLowerCase();

    return _PressableScale(
      onTap: () => _openQuickPickSheet(context, ref, pick),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        padding: EdgeInsets.symmetric(horizontal: context.w(5)),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryRedDark : AppColors.surface,
          borderRadius: BorderRadius.circular(context.w(24)),
          border: Border.all(
            color: isSelected ? AppColors.primaryRedDark : AppColors.border,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.primaryRedDark.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              left: 0,
              child: Icon(
                pick.icon,
                size: context.w(17),
                color: isSelected ? Colors.white : AppColors.textPrimary,
              ),
            ),
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: context.w(22)),
                child: Center(
                  child: Text(
                    pick.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodySmallSemi(context).copyWith(
                      color: isSelected ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductList(BuildContext context, List<ProductModel> products) {
    return _PopularProductsCarousel(products: products);
  }

  Widget _buildTopSellingProducts(
    BuildContext context,
    List<ProductModel> products,
  ) {
    return _TopSellingProducts(products: products);
  }
}

class _HomeScreenGate extends ConsumerWidget {
  const _HomeScreenGate({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allProductsAsync = ref.watch(productsProvider);
    final productsAsync = ref.watch(popularProductsProvider);
    final topSellingProductsAsync = ref.watch(topSellingProductsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final couponsAsync = ref.watch(couponsProvider);
    final offersAsync = ref.watch(offersProvider);
    final addressesAsync = ref.watch(addressControllerProvider);
    final rewardWalletAsync = ref.watch(rewardWalletProvider(0));
    final serverProgressAsync = ref.watch(serverCartOfferProgressProvider);

    // final isLoadingInitialData =
    // (productsAsync.isLoading && !productsAsync.hasValue) ||
    //     (topSellingProductsAsync.isLoading &&
    //         !topSellingProductsAsync.hasValue) ||
    //     (categoriesAsync.isLoading && !categoriesAsync.hasValue) ||
    //     (couponsAsync.isLoading && !couponsAsync.hasValue) ||
    //     (offersAsync.isLoading && !offersAsync.hasValue) ||
    //     (addressesAsync.isLoading && !addressesAsync.hasValue) ||
    //     (rewardWalletAsync.isLoading && !rewardWalletAsync.hasValue);
    final isLoadingInitialData =
        (productsAsync.isLoading && !productsAsync.hasValue) ||
            (categoriesAsync.isLoading && !categoriesAsync.hasValue);
    if (isLoadingInitialData) {
      return const FadeRiseSwitcher(
        child: HomeScreenShimmer(key: ValueKey('home-screen-loading')),
      );
    }

    final screenError = screenErrorForValues(
      values: <AsyncValue<dynamic>>[
        allProductsAsync,
        productsAsync,
        topSellingProductsAsync,
        categoriesAsync,
        couponsAsync,
        offersAsync,
        addressesAsync,
        rewardWalletAsync,
        serverProgressAsync,
      ],
      onRetry: () {
        ref.invalidate(productsProvider);
        ref.invalidate(topSellingProductsProvider);
        ref.invalidate(categoriesProvider);
        ref.invalidate(couponsProvider);
        ref.invalidate(offersProvider);
        ref.invalidate(addressControllerProvider);
        ref.invalidate(rewardWalletProvider(0));
        ref.invalidate(serverCartOfferProgressProvider);
      },
    );
    if (screenError != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: screenError,
      );
    }

    return child;
  }
}

class _HomeHeroHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _HomeHeroHeaderDelegate({
    required this.maxExtent,
    required this.minExtent,
    required this.builder,
  });

  @override
  final double maxExtent;

  @override
  final double minExtent;

  final Widget Function(BuildContext context, double shrinkOffset) builder;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return builder(context, shrinkOffset);
  }

  @override
  bool shouldRebuild(covariant _HomeHeroHeaderDelegate oldDelegate) =>
      oldDelegate.maxExtent != maxExtent ||
      oldDelegate.minExtent != minExtent ||
      oldDelegate.builder != builder;
}

class _PopularProductsCarousel extends StatefulWidget {
  final List<ProductModel> products;

  const _PopularProductsCarousel({required this.products});

  @override
  State<_PopularProductsCarousel> createState() =>
      _PopularProductsCarouselState();
}

class _PopularProductsCarouselState extends State<_PopularProductsCarousel> {
  static const double _viewportFraction = 0.97;

  late final PageController _controller = PageController(
    initialPage: 0,
    viewportFraction: _viewportFraction,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final products = widget.products.take(8).toList();
    if (products.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth =
            constraints.maxWidth * _viewportFraction - context.w(8);
        final cardHeight = cardWidth * 9 / 16;

        return SizedBox(
          height: cardHeight + 24,
          width: double.infinity,
          child: PageView.builder(
            controller: _controller,
            itemCount: products.length,
            itemBuilder: (context, index) {
              final product = products[index];
              final priceLabel =
                  '₹${product.displayPrice == product.displayPrice.roundToDouble() ? product.displayPrice.toInt() : product.displayPrice.toStringAsFixed(0)}';

              return Center(
                child: AnimatedBuilder(
                  animation: _controller,
                  child: SizedBox(
                    width: cardWidth,
                    height: cardHeight,
                    child: PromoStyleCard(
                      title: product.name,
                      imageUrl:
                          product.imageUrl.isNotEmpty ? product.imageUrl : null,
                      priceLabel: priceLabel,
                      tags: product.tags,
                      onTap: () => context.pushNamed(
                        'productDetail',
                        extra: product,
                      ),
                    ),
                  ),
                  builder: (context, child) {
                    final page =
                        _controller.hasClients ? _controller.page ?? 0.0 : 0.0;
                    final distance = (page - index).abs().clamp(0.0, 1.0);
                    final centerProgress = 1 - distance;
                    final scale = 0.88 + 0.12 * centerProgress;
                    final verticalOffset = 10 - 16 * centerProgress;

                    return Transform.translate(
                      offset: Offset(0, verticalOffset),
                      child: Transform.scale(
                        scale: scale,
                        child: child,
                      ),
                    );
                  },
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _TopSellingProducts extends ConsumerWidget {
  final List<ProductModel> products;

  const _TopSellingProducts({required this.products});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topProducts = products.take(5).toList();
    final cardWidth = MediaQuery.sizeOf(context).width < 500
        ? MediaQuery.sizeOf(context).width * 0.68
        : context.w(250);

    return SizedBox(
      height: context.h(330),
      child: ListView.separated(
        cacheExtent: 250,
        scrollDirection: Axis.horizontal,
        itemCount: topProducts.length,
        separatorBuilder: (_, __) => SizedBox(width: context.w(12)),
        itemBuilder: (context, index) {
          final product = topProducts[index];
          return SizedBox(
            width: cardWidth,
            child: MenuItemCard(
              product: product,
              showCartControl: false,
              onAdd: () => unawaited(
                _addProductToCart(context, ref, product),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CategoryProductsCarousel extends ConsumerWidget {
  const _CategoryProductsCarousel({required this.products});

  final List<ProductModel> products;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final cardWidth = screenWidth < 500 ? screenWidth * 0.68 : context.w(250);

    return SizedBox(
      height: context.h(330),
      child: ListView.separated(
        cacheExtent: 250,
        scrollDirection: Axis.horizontal,
        itemCount: products.length,
        separatorBuilder: (_, __) => SizedBox(width: context.w(12)),
        itemBuilder: (context, index) {
          final product = products[index];
          return SizedBox(
            width: cardWidth,
            child: MenuItemCard(
              product: product,
              showCartControl: false,
              onAdd: () => unawaited(
                _addProductToCart(context, ref, product),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HomeSectionLoadingShimmer extends StatelessWidget {
  const _HomeSectionLoadingShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: context.h(28)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Shimmer(
            child: Row(
              children: [
                ShimmerBox(
                  width: context.w(35),
                  height: context.w(35),
                  radius: context.w(10),
                ),
                SizedBox(width: context.w(10)),
                ShimmerBox(width: context.w(150), height: context.h(20)),
                const Spacer(),
                ShimmerBox(width: context.w(55), height: context.h(14)),
              ],
            ),
          ),
          SizedBox(height: context.h(14)),
          _HomeCategoryLoadingShimmer(height: context.h(330)),
        ],
      ),
    );
  }
}

class _HomeCategoryLoadingShimmer extends StatelessWidget {
  const _HomeCategoryLoadingShimmer({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: ShimmerBox(
          height: height,
          radius: context.w(16),
        ),
      ),
    );
  }
}

class _QuickPickProducts extends ConsumerWidget {
  final _QuickPick pick;
  final ScrollController scrollController;

  const _QuickPickProducts({
    required this.pick,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(productsProvider).when(
          loading: () => const MenuCatalogLoadingShimmer(),
          error: (_, __) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Could not load menu items',
                  style: AppTextStyles.body(context),
                ),
                TextButton(
                  onPressed: () => ref.invalidate(productsProvider),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
          data: (products) {
            final label = pick.label.trim().toLowerCase();
            final subCategoryId = pick.subCategoryId.trim().toLowerCase();
            final items = products.where((product) {
              if (!product.isAvailable || product.isConfiguredExtra) {
                return false;
              }
              final productSubId = product.subCategoryId.trim().toLowerCase();
              final productSubName = product.subCategory.trim().toLowerCase();
              if (subCategoryId.isNotEmpty && productSubId == subCategoryId) {
                return true;
              }
              if (productSubName == label) return true;
              // Loose match so "Pizza" / "Pizzas" / "Noodle" / "Noodles" still hit.
              return _HomeTabState._subNameMatches(productSubName, label);
            }).toList()
              ..sort((a, b) {
                final order = a.sortOrder.compareTo(b.sortOrder);
                return order != 0
                    ? order
                    : a.name.toLowerCase().compareTo(b.name.toLowerCase());
              });

            if (items.isEmpty) {
              return EmptyStateMessage(
                message: 'No available items in ${pick.label} right now',
              );
            }

            final spacing = context.w(10);
            final rowCount = (items.length + 1) ~/ 2;

            return ListView.builder(
              controller: scrollController,
              padding: EdgeInsets.fromLTRB(
                0,
                0,
                0,
                context.h(24),
              ),
              itemCount: rowCount,
              itemBuilder: (context, row) {
                final first = items[row * 2];
                final secondIndex = row * 2 + 1;
                final second =
                    secondIndex < items.length ? items[secondIndex] : null;

                return Padding(
                  padding: EdgeInsets.only(bottom: context.h(8)),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: MenuItemCard(
                          product: first,
                          onAdd: () => unawaited(
                            _addProductToCart(context, ref, first),
                          ),
                        ),
                      ),
                      SizedBox(width: spacing),
                      Expanded(
                        child: second == null
                            ? const SizedBox.shrink()
                            : MenuItemCard(
                                product: second,
                                onAdd: () => unawaited(
                                  _addProductToCart(context, ref, second),
                                ),
                              ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
  }
}

Future<void> _addProductToCart(
  BuildContext context,
  WidgetRef ref,
  ProductModel product,
) async {
  try {
    await ref.read(cartControllerProvider.notifier).addProduct(product);
  } catch (error, stackTrace) {
    if (!context.mounted) return;
    final exception = ErrorHandler.handle(
      error,
      stackTrace: stackTrace,
      context: 'Home',
      operation: 'add item to cart',
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(exception.message)),
    );
  }
}

/// Tap target with a subtle press-down scale.
class _PressableScale extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;

  const _PressableScale({required this.child, required this.onTap});

  @override
  State<_PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<_PressableScale> {
  bool _pressed = false;

  void _set(bool v) {
    if (_pressed != v) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1,
        duration: const Duration(milliseconds: 80),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
