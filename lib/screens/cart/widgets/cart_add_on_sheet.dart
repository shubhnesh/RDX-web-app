import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/errors/error_handler.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/text_styles.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/responsive.dart';
import '../../../models/cart_item_model.dart';
import '../../../models/product_model.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/product_provider.dart';
import '../../../services/product_shuffle_service.dart';
import '../../menu/widgets/menu_item_card.dart';
import '../../../widgets/empty_state_message.dart';
import '../../../widgets/fade_rise_in.dart';
import '../../../widgets/screen_loading_shimmers.dart';
import '../../../widgets/priority_bottom_sheet.dart';

void showCartAddOnSheet(BuildContext context, WidgetRef ref) {
  showPriorityBottomSheet<void>(
    context: context,
    ref: ref,
    isScrollControlled: true,
    useSafeArea: true,
    enableDrag: true,
    isDismissible: true,
    backgroundColor: AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(context.w(25)),
      ),
    ),
    builder: (_) => const CartAddOnSheet(),
  );
}

class CartAddOnSheet extends ConsumerStatefulWidget {
  final bool embedded;
  final VoidCallback? onClose;
  final ScrollController? scrollController;

  const CartAddOnSheet({
    super.key,
    this.embedded = false,
    this.onClose,
    this.scrollController,
  });

  @override
  ConsumerState<CartAddOnSheet> createState() => _CartAddOnSheetState();
}

class _CartAddOnSheetState extends ConsumerState<CartAddOnSheet> {
  late final ProductsPaginationController _productsController;
  late ProductsPageState _productsPage;
  void Function()? _removeProductsListener;
  bool _isSchedulingLoadMore = false;
  final ProductShuffleService _productShuffleService = ProductShuffleService();
  List<String> _shuffleOrder = const [];

  List<ProductModel> _orderedProducts(List<ProductModel> products) {
    if (_shuffleOrder.isEmpty) return products;

    final productsById = {for (final product in products) product.id: product};
    final orderedIds = _shuffleOrder.where(productsById.containsKey).toSet();
    return [
      for (final id in orderedIds) productsById[id]!,
      ...products.where((product) => !orderedIds.contains(product.id)),
    ];
  }

  void _shuffleProducts(List<ProductModel> products) {
    final shuffled = _productShuffleService.shuffle(
      products,
      previousOrder: _orderedProducts(products),
    );
    setState(() {
      _shuffleOrder = shuffled.map((product) => product.id).toList();
    });
  }

  @override
  void initState() {
    super.initState();
    _productsController =
        ProductsPaginationController(ref.read(productServiceProvider));
    _productsPage = const ProductsPageState(isLoading: true);
    _removeProductsListener = _productsController.addListener(
      (state) {
        if (!mounted) return;
        setState(() => _productsPage = state);
      },
      fireImmediately: false,
    );
  }

  @override
  void dispose() {
    _removeProductsListener?.call();
    _productsController.dispose();
    super.dispose();
  }

  void _loadMoreProducts() {
    unawaited(_productsController.loadMore());
  }

  void _loadMoreUntilProductsAreAvailable() {
    if (_isSchedulingLoadMore) return;
    _isSchedulingLoadMore = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isSchedulingLoadMore = false;
      if (!mounted ||
          !_productsPage.hasMore ||
          _productsPage.isLoading ||
          _productsPage.isLoadingMore ||
          _productsPage.error != null) {
        return;
      }
      _loadMoreProducts();
    });
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification is ScrollUpdateNotification &&
        notification.metrics.axis == Axis.vertical &&
        notification.metrics.extentAfter < context.h(500) &&
        _productsPage.hasMore &&
        !_productsPage.isLoading &&
        !_productsPage.isLoadingMore) {
      _loadMoreProducts();
    }
    return false;
  }

  Future<void> _addProduct(BuildContext context, ProductModel product) async {
    try {
      await ref.read(cartControllerProvider.notifier).addProduct(product);
    } catch (error, stackTrace) {
      if (!context.mounted) return;
      final exception = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'Cart',
        operation: 'add recommended item',
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(exception.message)),
      );
    }
  }

  Widget _buildProducts(
    BuildContext context,
    List<CartItemModel> cart,
    ScrollController? scrollController,
  ) {
    if (_productsPage.isLoading && _productsPage.items.isEmpty) {
      return SingleChildScrollView(
        controller: scrollController,
        physics: const NeverScrollableScrollPhysics(),
        child: const MenuCatalogLoadingShimmer(),
      );
    }

    if (_productsPage.error != null && _productsPage.items.isEmpty) {
      return screenErrorView(
        StateError(_productsPage.error!),
        stackTrace: StackTrace.current,
        onRetry: () => unawaited(
          _productsController.loadInitial(forceRefresh: true),
        ),
      );
    }

    final cartItemsById = {
      for (final item in cart) item.product.id: item,
    };
    final cartPositionById = {
      for (var i = 0; i < cart.length; i++) cart[i].product.id: i,
    };
    final availableProducts = _productsPage.items
        .where(
          (product) => product.isAvailable && !product.isConfiguredExtra,
        )
        .toList()
      ..sort((a, b) {
        final aCartItem = cartItemsById[a.id];
        final bCartItem = cartItemsById[b.id];
        if (aCartItem != null || bCartItem != null) {
          if (aCartItem == null) return 1;
          if (bCartItem == null) return -1;

          final aSelectedAt = aCartItem.selectedAt;
          final bSelectedAt = bCartItem.selectedAt;
          if (aSelectedAt != null && bSelectedAt != null) {
            final selectionOrder = bSelectedAt.compareTo(aSelectedAt);
            if (selectionOrder != 0) return selectionOrder;
          } else if (aSelectedAt != null) {
            return -1;
          } else if (bSelectedAt != null) {
            return 1;
          }

          final cartOrder =
              cartPositionById[b.id]!.compareTo(cartPositionById[a.id]!);
          if (cartOrder != 0) return cartOrder;
        }

        final order = a.sortOrder.compareTo(b.sortOrder);
        return order != 0
            ? order
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    if (availableProducts.isEmpty) {
      if (_productsPage.hasMore &&
          !_productsPage.isLoadingMore &&
          _productsPage.error == null) {
        _loadMoreUntilProductsAreAvailable();
      }
      if (_productsPage.isLoadingMore || _productsPage.hasMore) {
        return SingleChildScrollView(
          controller: scrollController,
          physics: const NeverScrollableScrollPhysics(),
          child: const MenuCatalogLoadingShimmer(),
        );
      }
      return const EmptyStateMessage(
        message: 'No available items right now',
      );
    }

    final orderedProducts = _orderedProducts(availableProducts);

    return NotificationListener<ScrollNotification>(
      onNotification: _onScrollNotification,
      child: SingleChildScrollView(
        controller: scrollController,
        physics: _productsPage.isLoadingMore
            ? const NeverScrollableScrollPhysics()
            : null,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final spacing = context.w(10);
            final cardWidth = (constraints.maxWidth - spacing) / 2;

            return Column(
              children: [
                Wrap(
                  alignment: WrapAlignment.start,
                  crossAxisAlignment: WrapCrossAlignment.start,
                  spacing: spacing,
                  runSpacing: context.h(8),
                  children: [
                    for (var index = 0; index < orderedProducts.length; index++)
                      FadeRiseIn(
                        key: ValueKey(
                          'cart-addon-product-${orderedProducts[index].id}',
                        ),
                        delay: Duration(milliseconds: (index % 8) * 35),
                        child: SizedBox(
                          width: cardWidth,
                          child: MenuItemCard(
                            product: orderedProducts[index],
                            onAdd: () => unawaited(
                              _addProduct(context, orderedProducts[index]),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (_productsPage.isLoadingMore)
                  const MenuCatalogLoadingShimmer(
                    key: ValueKey('cart-addon-more-loading'),
                    itemCount: 4,
                  )
                else if (_productsPage.error != null)
                  TextButton(
                    onPressed: _loadMoreProducts,
                    child: const Text('Retry loading more'),
                  )
                else if (_productsPage.hasMore)
                  TextButton(
                    onPressed: _loadMoreProducts,
                    child: const Text('Load more'),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartControllerProvider);

    Widget content(ScrollController? scrollController) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              context.screenGutter,
              context.h(16),
              context.screenGutter,
              context.h(8),
            ),
            child: Row(
              children: [
                Text(
                  'Explore Menu',
                  style: AppTextStyles.bodyLargeSemi(context),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: _productsPage.items.length < 2
                      ? null
                      : () => _shuffleProducts(
                            _productsPage.items
                                .where((product) =>
                                    product.isAvailable &&
                                    !product.isConfiguredExtra)
                                .toList(),
                          ),
                  icon: Icon(Icons.shuffle_rounded, size: context.w(18)),
                  label: const Text('Shuffle'),
                ),
              ],
            ),
          ),
          // No close/cross button here.
          // The modal bottom sheet is dismissed by:
          // 1. tapping outside
          // 2. pulling down
          // 3. system back gesture/button

          Expanded(
            child: FadeRiseSwitcher(
              child: _buildProducts(
                context,
                cart,
                scrollController,
              ),
            ),
          ),
        ],
      );
    }

    // Existing standalone behavior remains available.
    if (widget.embedded) {
      return content(widget.scrollController);
    }

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.55,
      maxChildSize: 0.95,
      shouldCloseOnMinExtent: true,
      builder: (context, scrollController) {
        return content(scrollController);
      },
    );
  }
}
