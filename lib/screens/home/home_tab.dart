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
import '../../core/utils/responsive.dart';
import '../../core/router/app_router.dart';
import '../../models/address_model.dart';
import '../../models/category_model.dart';
import '../../models/product_model.dart';
import '../../providers/address_provider.dart';
import '../../providers/category_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/coupon_provider.dart';
import '../../providers/offer_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/reward_provider.dart';
import '../../providers/home_visibility_provider.dart';
import '../../widgets/rdx_header.dart';
import '../../widgets/empty_state_message.dart';
import '../../widgets/promo_style_card.dart';
import '../cart/widgets/floating_cart.dart';
import '../../widgets/bottom_sheet_heading_spacing.dart';
import '../menu/widgets/menu_item_card.dart';
import '../../widgets/screen_loading_shimmers.dart';
import '../../widgets/priority_bottom_sheet.dart';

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

class HomeTab extends ConsumerWidget {
  const HomeTab({super.key});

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
    ref.read(menuProvider.notifier).state = pick.label;
    await Future<void>.delayed(const Duration(milliseconds: 160));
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
              child: Stack(
                children: [
                  Column(
                    children: [
                      Padding(
                        padding: EdgeInsets.only(
                          top: context.h(10),
                          bottom: context.h(8),
                        ),
                        child: Container(
                          height: context.h(4),
                          width: context.w(120),
                          decoration: BoxDecoration(
                            color: AppColors.textMuted,
                            borderRadius: BorderRadius.circular(context.w(4)),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: context.screenGutter,
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            pick.label,
                            style: AppTextStyles.h3(context),
                          ),
                        ),
                      ),
                      const BottomSheetHeadingSpacing(),
                      Expanded(
                        child: _QuickPickProducts(
                          pick: pick,
                          scrollController: scrollController,
                        ),
                      ),
                    ],
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: FloatingCart(
                      showOfferBanner: false,
                      onCartTap: () {
                        final navigator = Navigator.of(sheetContext);
                        navigator.pop();
                        Future.microtask(() {
                          if (navigator.mounted) {
                            FloatingCart.showCartSheet(navigator.context, ref);
                          }
                        });
                      },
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

  static const _allowedStarterSubs = ['momo', 'pizza', 'noodles', 'burger'];
  static const _allowedBeverageSubs = ['shake'];

  static List<_QuickPick> _buildQuickPicks(List<CategoryModel> categories) {
    final picks = <_QuickPick>[];

    CategoryModel? starters;
    CategoryModel? beverages;
    for (final c in categories) {
      final n = c.name.trim().toLowerCase();
      if (n == 'starters' || n == 'starter') starters = c;
      if (n == 'beverages' || n == 'beverage' || n == 'drinks') {
        beverages = c;
      }
    }

    if (starters != null) {
      for (final allowed in _allowedStarterSubs) {
        for (final s in starters.subcategories) {
          if (s.name.trim().toLowerCase() == allowed) {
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
    }

    if (beverages != null) {
      for (final allowed in _allowedBeverageSubs) {
        for (final s in beverages.subcategories) {
          if (s.name.trim().toLowerCase() == allowed) {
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
    }

    return picks;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(popularProductsProvider);
    final topSellingProductsAsync = ref.watch(topSellingProductsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final couponsAsync = ref.watch(couponsProvider);
    final offersAsync = ref.watch(offersProvider);
    final profileAsync = ref.watch(profileControllerProvider);
    final addressesAsync = ref.watch(addressControllerProvider);
    final rewardWalletAsync = ref.watch(rewardWalletProvider(0));
    final profile = profileAsync.valueOrNull;
    final selectedQuickPick = ref.watch(menuProvider);
    final hasCartOffer = ref.watch(cartProgressOfferProvider) != null;

    final isLoadingInitialData =
        (productsAsync.isLoading && !productsAsync.hasValue) ||
            (topSellingProductsAsync.isLoading &&
                !topSellingProductsAsync.hasValue) ||
            (categoriesAsync.isLoading && !categoriesAsync.hasValue) ||
            (couponsAsync.isLoading && !couponsAsync.hasValue) ||
            (offersAsync.isLoading && !offersAsync.hasValue) ||
            (profileAsync.isLoading && !profileAsync.hasValue) ||
            (addressesAsync.isLoading && !addressesAsync.hasValue) ||
            (rewardWalletAsync.isLoading && !rewardWalletAsync.hasValue);
    if (isLoadingInitialData) return const HomeScreenShimmer();

    final videoHeight = context.h(320);
    final overlap = context.h(28);
    final headerHeight = MediaQuery.paddingOf(context).top + context.h(56);

    return SafeArea(
      top: false,
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverPersistentHeader(
            pinned: true,
            delegate: _HomeHeroHeaderDelegate(
              maxExtent: videoHeight,
              minExtent: headerHeight + overlap,
              builder: (context, shrinkOffset) => _buildHomeHero(
                context,
                ref: ref,
                shrinkOffset: shrinkOffset,
                videoHeight: videoHeight,
                collapsedExtent: headerHeight + overlap,
                fullName: profile?.fullName,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Transform.translate(
              offset: Offset(0, -overlap),
              child: _buildQuickPicksSection(
                context,
                ref,
                categoriesAsync,
                selectedQuickPick,
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              context.screenGutter,
              0,
              context.screenGutter,
              context.h(72) + (hasCartOffer ? context.h(60) : 0),
            ),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildSectionHeader(
                  context,
                  'What\'s New',
                  icon: Icons.confirmation_number_rounded,
                ),
                SizedBox(height: context.h(14)),
                const PromoCouponCarousel(),
                SizedBox(height: context.h(28)),
                _buildSectionHeader(
                  context,
                  'Popular Right Now',
                  icon: Icons.star_rounded,
                ),
                SizedBox(height: context.h(14)),
                productsAsync.when(
                  data: (products) {
                    if (products.isEmpty) {
                      return Padding(
                        padding: EdgeInsets.symmetric(vertical: context.h(32)),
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
                  error: (e, _) => Padding(
                    padding: EdgeInsets.symmetric(vertical: context.h(40)),
                    child: Center(
                      child: Text(
                        'Something went wrong',
                        style: AppTextStyles.body(context),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: context.h(28)),
                _buildSectionHeader(
                  context,
                  'Top Selling This Week',
                  icon: Icons.trending_up_rounded,
                ),
                SizedBox(height: context.h(14)),
                topSellingProductsAsync.when(
                  data: (products) {
                    if (products.isEmpty) {
                      return Padding(
                        padding: EdgeInsets.symmetric(vertical: context.h(24)),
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
                  error: (error, _) => Padding(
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
                SizedBox(height: context.h(20)),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHomeHero(
    BuildContext context, {
    required WidgetRef ref,
    required double shrinkOffset,
    required double videoHeight,
    required double collapsedExtent,
    String? fullName,
  }) {
    final collapseRange = math.max(videoHeight - collapsedExtent, 1);
    final collapseProgress =
        (shrinkOffset / collapseRange).clamp(0.0, 1.0).toDouble();
    final addresses = ref.watch(addressControllerProvider).valueOrNull ??
        const <AddressModel>[];
    final defaultAddresses =
        addresses.where((address) => address.isDefault).toList();
    final selectedAddress = ref.watch(selectedAddressProvider) ??
        (defaultAddresses.isNotEmpty
            ? defaultAddresses.first
            : addresses.isEmpty
                ? null
                : addresses.first);
    final rewardWallet = ref.watch(rewardWalletProvider(0));
    final isHomeVisible = ref.watch(homeScreenVisibleProvider);

    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SizedBox(
            height: videoHeight,
            child: VideoPromoCarousel(
              isActive: collapseProgress < 1 && isHomeVisible,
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
            color: Colors.black.withValues(alpha: collapseProgress),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: context.screenGutter,
                ),
                child: RdxHeader(
                  address: selectedAddress,
                  rewardWallet: rewardWallet,
                  fullName: fullName,
                  onAddressTap: () => _openAddressSelector(context, ref),
                  onRewardsTap: () => context.push(AppRoutes.rewards),
                  onAccountTap: () => context.push(AppRoutes.profile),
                  transparent: true,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          right: context.screenGutter + context.w(8),
          top: videoHeight - context.h(12) - context.h(30) - context.h(10),
          child: IgnorePointer(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: context.w(70),
                  height: context.h(30),
                  child: SvgPicture.asset(
                    'assets/images/logo/rdx_logo_text.svg',
                    fit: BoxFit.contain,
                  ),
                ),
                Text(
                  'We Serve Passion',
                  style: AppTextStyles.overline(context)
                      .copyWith(color: AppColors.primaryRed),
                ),
              ],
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
    final topRadius = Radius.circular(context.w(60));
    final topCorners = BorderRadius.only(
      topLeft: topRadius,
      topRight: topRadius,
    );
    return ClipRRect(
      borderRadius: topCorners,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          context.w(8),
          context.h(42),
          context.w(8),
          context.h(4),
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
            ),
            SizedBox(height: context.h(14)),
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
    VoidCallback? onSeeAll,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Row(
            children: [
              Icon(
                icon,
                color: AppColors.primaryRed,
                size: context.w(26),
              ),
              SizedBox(width: context.w(8)),
              Flexible(
                child: Text(
                  title,
                  style: AppTextStyles.h3Bold(context),
                ),
              ),
            ],
          ),
        ),
        if (onSeeAll != null)
          InkWell(
            onTap: onSeeAll,
            borderRadius: BorderRadius.circular(context.w(8)),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: context.w(8),
                vertical: context.h(4),
              ),
              child: Text(
                'See All',
                style: AppTextStyles.bodySemi(context)
                    .copyWith(color: AppColors.primaryRed),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildMenuRow(
    BuildContext context,
    WidgetRef ref,
    List<_QuickPick> picks,
    String? selectedMenu,
  ) {
    if (picks.isEmpty) return const SizedBox.shrink();

    final gap = context.w(12);

    return LayoutBuilder(
      builder: (context, constraints) {
        final count = picks.length;
        // Equal width tiles that fully occupy the row
        final side = (constraints.maxWidth - gap * (count - 1)) / count;

        return Row(
          children: List.generate(count, (index) {
            final pick = picks[index];
            final isSelected = selectedMenu != null &&
                selectedMenu.toLowerCase() == pick.label.toLowerCase();

            return Padding(
              padding: EdgeInsets.only(right: index == count - 1 ? 0 : gap),
              child: SizedBox(
                width: side,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    _openQuickPickSheet(context, ref, pick);
                  },
                  child: Column(
                    children: [
                      Align(
                        alignment: Alignment.center,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: side * 0.88,
                          height: side * 0.88,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primaryRed.withValues(alpha: 0.14)
                                : AppColors.surface,
                            borderRadius: BorderRadius.circular(side * 0.25),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primaryRed.withValues(alpha: 0.55)
                                  : AppColors.border,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Container(
                            width: side * 0.52,
                            height: side * 0.52,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primaryRed
                                  : AppColors.surfaceLight,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Transform.rotate(
                              angle:
                                  pick.label.toLowerCase().contains('momo') ||
                                          pick.label
                                              .toLowerCase()
                                              .contains('dumpling')
                                      ? math.pi
                                      : 0,
                              child: Icon(
                                pick.icon,
                                color: AppColors.textPrimary,
                                size: side * 0.28,
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: context.h(6)),
                      Text(
                        pick.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: isSelected
                            ? AppTextStyles.bodySmallSemi(context)
                                .copyWith(color: AppColors.primaryRed)
                            : AppTextStyles.bodySmall(context),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        );
      },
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
  static const int _virtualStart = 10000;
  static const double _viewportFraction = 0.97;

  late final PageController _controller = PageController(
    initialPage: _virtualStart,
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
            itemBuilder: (context, index) {
              final product = products[index % products.length];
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
                    final page = _controller.hasClients
                        ? _controller.page ?? _virtualStart.toDouble()
                        : _virtualStart.toDouble();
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
              return (subCategoryId.isNotEmpty &&
                      product.subCategoryId.trim().toLowerCase() ==
                          subCategoryId) ||
                  product.subCategory.trim().toLowerCase() == label;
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

            return SingleChildScrollView(
              controller: scrollController,
              padding: EdgeInsets.fromLTRB(
                context.screenGutter,
                0,
                context.screenGutter,
                context.h(84),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final spacing = context.w(10);
                  final cardWidth = (constraints.maxWidth - spacing) / 2;

                  return Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: constraints.maxWidth,
                      child: Wrap(
                        alignment: WrapAlignment.start,
                        crossAxisAlignment: WrapCrossAlignment.start,
                        spacing: spacing,
                        runSpacing: context.h(8),
                        children: items.map((product) {
                          return SizedBox(
                            width: cardWidth,
                            child: MenuItemCard(
                              product: product,
                              onAdd: () => unawaited(
                                _addProductToCart(context, ref, product),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  );
                },
              ),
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
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not save your cart change: $error')),
    );
  }
}
