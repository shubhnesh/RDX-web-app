import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/router/app_router.dart';
import '../../core/errors/error_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/error_utils.dart';
import '../../core/utils/responsive.dart';
import '../../models/address_model.dart';
import '../../models/menu_item_model.dart';
import '../../providers/address_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/category_provider.dart';
import '../../providers/filter_provider.dart';
import '../../providers/offer_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/reward_provider.dart';
import '../../widgets/filter_chip.dart';
import '../../widgets/rdx_header.dart';
import '../../widgets/empty_state_message.dart';
import '../../widgets/rdx_search_bar.dart';
import '../../widgets/priority_bottom_sheet.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/fade_rise_in.dart';
import 'widgets/menu_item_card.dart';
import '../../widgets/screen_loading_shimmers.dart';

class MenuScreen extends ConsumerStatefulWidget {
  const MenuScreen({super.key});

  @override
  ConsumerState<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends ConsumerState<MenuScreen> {
  final _searchController = TextEditingController();
  int _filterRequestSequence = 0;
  final ValueNotifier<double> _headerBackgroundProgress = ValueNotifier(0);
  bool _isSchedulingEmptyPageLoad = false;
  bool _isSearchActive = false;
  bool _isSearchLoading = false;

  @override
  void initState() {
    super.initState();
    _isSearchActive = ref.read(searchQueryProvider).trim().isNotEmpty;
    if (ref.read(menuProvider)?.trim().isNotEmpty == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_reloadMenuPage(loadAll: true));
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _headerBackgroundProgress.dispose();
    super.dispose();
  }

  Future<void> _addToCart(MenuItemModel product) async {
    try {
      await ref.read(cartControllerProvider.notifier).addProduct(product);
    } catch (error, stackTrace) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not save your cart change: '
            '${ErrorHandler.handle(error, stackTrace: stackTrace, context: 'Menu', operation: 'add item to cart').message}',
          ),
        ),
      );
    }
  }

  void _submitSearch([String? value]) {
    final query = (value ?? _searchController.text).trim();
    _isSearchActive = query.isNotEmpty;
    _isSearchLoading = query.isNotEmpty;
    setState(() {});
    ref.read(searchQueryProvider.notifier).state = query;
    final hasQuickPick = ref.read(menuProvider)?.trim().isNotEmpty == true;
    unawaited(_runSearchReload(
      loadAll: query.isNotEmpty || hasQuickPick,
    ));
  }

  void _clearSearch() {
    _isSearchActive = false;
    _isSearchLoading = true;
    setState(() {});
    ref.read(searchQueryProvider.notifier).state = '';
    unawaited(_runSearchReload(
      loadAll: ref.read(menuProvider)?.trim().isNotEmpty == true,
    ));
  }

  Future<void> _runSearchReload({required bool loadAll}) async {
    try {
      await _reloadMenuPage(
        loadAll: loadAll,
        preserveItems: false,
      );
    } finally {
      if (mounted) {
        setState(() => _isSearchLoading = false);
      }
    }
  }

  void _onSearchChanged(String value) {
    if (value.trim().isNotEmpty && !_isSearchActive) {
      setState(() => _isSearchActive = true);
    }
  }

  Future<void> _reloadMenuPage({
    bool forceRefresh = false,
    bool loadAll = false,
    bool preserveItems = true,
  }) async {
    final pagination = ref.read(productsPaginationProvider.notifier);
    final filterResult = ref.read(menuFilterResultProvider);
    final filterIds = filterResult?.valueOrNull;
    if (filterIds == null) {
      await pagination.loadInitial(
        forceRefresh: forceRefresh,
        preserveItems: preserveItems,
      );
    } else {
      await pagination.loadInitial(
        forceRefresh: forceRefresh,
        preserveItems: preserveItems,
        filterIds: filterIds,
        filterType: ref.read(selectedFilterTypeProvider).name,
        filterValue: ref.read(selectedFilterValueProvider),
        sortOrder: ref.read(selectedMenuSortOrderProvider).name,
      );
    }

    if (loadAll && mounted) await pagination.loadAll();
  }

  void _loadMoreUntilProductsAreAvailable() {
    if (_isSchedulingEmptyPageLoad) return;
    _isSchedulingEmptyPageLoad = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _isSchedulingEmptyPageLoad = false;
      if (!mounted) return;
      final pageState = ref.read(productsPaginationProvider);
      if (!pageState.hasMore ||
          pageState.isLoading ||
          pageState.isLoadingMore ||
          pageState.error != null) {
        return;
      }
      await ref.read(productsPaginationProvider.notifier).loadMore();
    });
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification is ScrollUpdateNotification &&
        notification.metrics.axis == Axis.vertical &&
        notification.depth == 0) {
      final progress =
          (notification.metrics.pixels / context.h(56)).clamp(0.0, 1.0);
      if (progress != _headerBackgroundProgress.value) {
        _headerBackgroundProgress.value = progress;
      }
    }
    if (notification is ScrollUpdateNotification &&
        notification.metrics.axis == Axis.vertical &&
        notification.depth == 0 &&
        notification.metrics.extentAfter < context.h(500)) {
      final pageState = ref.read(productsPaginationProvider);
      if (pageState.hasMore &&
          !pageState.isLoading &&
          !pageState.isLoadingMore) {
        unawaited(
          ref.read(productsPaginationProvider.notifier).loadMore(),
        );
      }
    }
    return false;
  }

  Future<void> _openAddressSelector(BuildContext context) async {
    final address = await context.push<AddressModel>(
      AppRoutes.savedAddresses,
      extra: true,
    );
    if (address != null) {
      ref.read(selectedAddressProvider.notifier).state = address;
    }
  }

  List<String> _preparationFilterOptions(
    List<String> configuredOptions,
    List<MenuItemModel> products,
  ) {
    final options = <String>{};
    for (final option in configuredOptions) {
      final value = option.trim();
      if (value.isNotEmpty) options.add(value);
    }

    final productOptions = products
        .map((product) => product.preparation.trim())
        .where((preparation) => preparation.isNotEmpty)
        .toSet()
        .toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    options.addAll(productOptions);
    return options.toList();
  }

  // Future<bool> _applyMenuFilters({
  //   required MenuFilterType filterType,
  //   required String? filterValue,
  //   required MenuSortOrder sortOrder,
  // }) async {
  //   final requestSequence = ++_filterRequestSequence;
  //   final resultController = ref.read(menuFilterResultProvider.notifier);

  //   ref.read(selectedFilterTypeProvider.notifier).state = filterType;
  //   ref.read(selectedFilterValueProvider.notifier).state = filterValue;
  //   ref.read(selectedMenuSortOrderProvider.notifier).state = sortOrder;
  //   resultController.state = const AsyncLoading<List<String>>();

  //   try {
  //     final itemIds = await ref.read(productServiceProvider).filterMenuItemIds(
  //           filterType: filterType.name,
  //           filterValue: filterValue,
  //           sortOrder: sortOrder.name,
  //         );
  //     if (!mounted || requestSequence != _filterRequestSequence) return false;

  //     ref.read(menuProvider.notifier).state = null;
  //     resultController.state = AsyncData(itemIds);
  //     await ref.read(productsPaginationProvider.notifier).loadInitial(
  //           filterIds: itemIds,
  //           filterType: filterType.name,
  //           filterValue: filterValue,
  //           sortOrder: sortOrder.name,
  //         );
  //     return true;
  //   } catch (error, stackTrace) {
  //     if (!mounted || requestSequence != _filterRequestSequence) return false;
  //     final exception = ErrorHandler.handle(
  //       error,
  //       stackTrace: stackTrace,
  //       context: 'Menu',
  //       operation: 'apply menu filters',
  //     );
  //     resultController.state = AsyncError<List<String>>(exception, stackTrace);
  //     return false;
  //   }
  // }

  Future<bool> _applyMenuFilters({
    required MenuFilterType filterType,
    required String? filterValue,
    required MenuSortOrder sortOrder,
  }) async {
    final requestSequence = ++_filterRequestSequence;
    final resultController = ref.read(menuFilterResultProvider.notifier);
    final pagination = ref.read(productsPaginationProvider.notifier);

    ref.read(selectedFilterTypeProvider.notifier).state = filterType;
    ref.read(selectedFilterValueProvider.notifier).state = filterValue;
    ref.read(selectedMenuSortOrderProvider.notifier).state = sortOrder;

    // --- Instant UI from already-loaded catalog (no empty shimmer) ---
    final cachedCatalog =
        ref.read(productsProvider).asData?.value ?? const <MenuItemModel>[];
    final optimistic = localFilterProducts(
      source: cachedCatalog,
      filterType: filterType.name,
      filterValue: filterValue,
      sortOrder: sortOrder.name,
    );
    // if (optimistic.isNotEmpty) {
    //   // Seed pagination so the grid stays populated while the CF runs.
    //   final optimisticIds = optimistic.map((p) => p.id).toList();
    //   resultController.state = AsyncData(optimisticIds);
    //   // Push optimistic products into page state without waiting on network.
    //   await pagination.loadInitial(
    //     forceRefresh: false,
    //     preserveItems: false,
    //     filterIds: optimisticIds,
    //     filterType: filterType.name,
    //     filterValue: filterValue,
    //     sortOrder: sortOrder.name,
    //   );
    // } else {
    //   resultController.state = const AsyncLoading<List<String>>();
    // }

    final optimisticIds = optimistic.map((p) => p.id).toList();

    if (optimistic.isNotEmpty) {
      resultController.state = AsyncData(optimisticIds);
      pagination.seedLocal(
        items: optimistic,
        filterIds: optimisticIds,
        filterType: filterType.name,
        filterValue: filterValue,
        sortOrder: sortOrder.name,
      );
    } else {
      resultController.state = const AsyncLoading<List<String>>();
    }

    try {
      final itemIds = await ref.read(productServiceProvider).filterMenuItemIds(
            filterType: filterType.name,
            filterValue: filterValue,
            sortOrder: sortOrder.name,
          );
      if (!mounted || requestSequence != _filterRequestSequence) return false;

      ref.read(menuProvider.notifier).state = null;
      resultController.state = AsyncData(itemIds);

      // Only re-fetch if server order/IDs differ from what we already showed.
      final currentIds =
          ref.read(productsPaginationProvider).items.map((p) => p.id).toList();
      final sameOrder = currentIds.length == itemIds.length &&
          List.generate(itemIds.length, (i) => currentIds[i] == itemIds[i])
              .every((e) => e);

      if (!sameOrder) {
        await pagination.loadInitial(
          forceRefresh: false,
          preserveItems: true, // keep grid painted during swap
          filterIds: itemIds,
          filterType: filterType.name,
          filterValue: filterValue,
          sortOrder: sortOrder.name,
        );
      }
      return true;
    } catch (error, stackTrace) {
      if (!mounted || requestSequence != _filterRequestSequence) return false;
      final exception = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'Menu',
        operation: 'apply menu filters',
      );
      // Keep optimistic list if we had one; only hard-error when empty.
      if (optimistic.isEmpty) {
        resultController.state =
            AsyncError<List<String>>(exception, stackTrace);
      }
      return false;
    }
  }

  Future<void> _selectFilterValue(String? value) async {
    await _applyMenuFilters(
      filterType: ref.read(selectedFilterTypeProvider),
      filterValue: value,
      sortOrder: ref.read(selectedMenuSortOrderProvider),
    );
  }

  void _openFilterSheet(BuildContext context) {
    showPriorityBottomSheet<void>(
      context: context,
      ref: ref,
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(context.w(30)),
        ),
      ),
      builder: (sheetContext) => _FilterTypeSheet(
        onApply: (filterType, sortOrder) => _applyMenuFilters(
          filterType: filterType,
          filterValue: filterType == ref.read(selectedFilterTypeProvider)
              ? ref.read(selectedFilterValueProvider)
              : null,
          sortOrder: sortOrder,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(menuBrowseRequestProvider, (previous, browseRequest) {
      if (previous == null || browseRequest == previous) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _searchController.clear();
        unawaited(
          _reloadMenuPage(
            loadAll: ref.read(menuProvider)?.trim().isNotEmpty == true,
          ),
        );
      });
    });

    final filterType = ref.watch(selectedFilterTypeProvider);
    final filterValue = ref.watch(selectedFilterValueProvider);
    final quickPickFilter = ref.watch(menuProvider)?.trim();
    final sortOrder = ref.watch(selectedMenuSortOrderProvider);
    final pageState = ref.watch(productsPaginationProvider);
    final pageProducts = pageState.items;
    final allProductsAsync = pageState.error != null && pageProducts.isEmpty
        ? AsyncError<List<MenuItemModel>>(
            pageState.error!,
            StackTrace.current,
          )
        : AsyncData<List<MenuItemModel>>(pageProducts);
    final preparationsAsync = ref.watch(preparationsProvider);
    final configuredPreparationOptions = preparationsAsync.asData?.value
            .map((preparation) => preparation.name)
            .toList() ??
        const <String>[];
    final allProducts =
        allProductsAsync.asData?.value ?? const <MenuItemModel>[];
    final productPreparationOptions = allProducts
        .map((product) => product.preparation.trim())
        .where((preparation) => preparation.isNotEmpty)
        .toSet()
        .toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    final preparationOptions = _preparationFilterOptions(
      configuredPreparationOptions,
      allProducts,
    );
    final productTagOptions = allProducts
        .expand((product) => product.tags)
        .map((tag) => tag.trim())
        .where((tag) => tag.isNotEmpty)
        .toSet()
        .toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    final tagsAsync = ref.watch(tagsProvider);
    final AsyncValue<List<String>> preparationOptionsAsync =
        preparationsAsync.when<AsyncValue<List<String>>>(
      data: (_) => AsyncData<List<String>>(preparationOptions),
      loading: () => const AsyncLoading<List<String>>(),
      error: (error, stackTrace) => productPreparationOptions.isNotEmpty
          ? AsyncData<List<String>>(productPreparationOptions)
          : allProductsAsync.isLoading
              ? const AsyncLoading<List<String>>()
              : AsyncError<List<String>>(error, stackTrace),
    );
    final filterValueOptionsAsync = switch (filterType) {
      MenuFilterType.tag => tagsAsync.when<AsyncValue<List<String>>>(
          data: (tags) {
            final values = <String>{
              ...tags
                  .map((tag) => tag.name.trim())
                  .where((tag) => tag.isNotEmpty),
              ...productTagOptions,
            }.toList()
              ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
            return AsyncData<List<String>>(values);
          },
          loading: () => productTagOptions.isNotEmpty
              ? AsyncData<List<String>>(productTagOptions)
              : const AsyncLoading<List<String>>(),
          error: (error, stackTrace) => productTagOptions.isNotEmpty
              ? AsyncData<List<String>>(productTagOptions)
              : AsyncError<List<String>>(error, stackTrace),
        ),
      MenuFilterType.preparation => preparationOptionsAsync,
      _ => ref.watch(filterValueOptionsProvider),
    };
    final productsAsync = ref.watch(menuProductsProvider);
    final filterResult = ref.watch(menuFilterResultProvider);
    final hasNoProducts = (productsAsync.asData?.value.isEmpty ?? false) &&
        !pageState.hasMore &&
        !pageState.isLoading &&
        !pageState.isLoadingMore;
    if ((productsAsync.asData?.value.isEmpty ?? false) &&
        pageState.hasMore &&
        !pageState.isLoading &&
        !pageState.isLoadingMore &&
        pageState.error == null) {
      _loadMoreUntilProductsAreAvailable();
    }
    final hasFilterChips = filterType == MenuFilterType.category ||
        filterValueOptionsAsync.isLoading ||
        (filterValueOptionsAsync.asData?.value.isNotEmpty ?? false);
    final filterHeaderHeight = context.h(hasFilterChips ? 103 : 54);
    void retry() {
      unawaited(_reloadMenuPage(forceRefresh: true));
      ref.invalidate(categoriesProvider);
      ref.invalidate(tagsProvider);
      ref.invalidate(preparationsProvider);
      ref.invalidate(regionalitiesProvider);
      ref.invalidate(filterValueOptionsProvider);
      ref.invalidate(addressControllerProvider);
      ref.invalidate(rewardWalletProvider(0));
      ref.invalidate(serverCartOfferProgressProvider);
      if (filterResult?.hasError == true) {
        unawaited(
          _applyMenuFilters(
            filterType: filterType,
            filterValue: filterValue,
            sortOrder: sortOrder,
          ),
        );
      }
    }

    final screenError = screenErrorForValues(
      values: <AsyncValue<dynamic>>[
        allProductsAsync,
        filterValueOptionsAsync,
        productsAsync,
        if (filterResult != null) filterResult,
      ],
      onRetry: retry,
    );
    if (screenError != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: screenError,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: _onScrollNotification,
          child: SafeArea(
            bottom: false,
            child: CustomScrollView(
              physics: pageState.isLoading && pageState.items.isEmpty
                  ? const NeverScrollableScrollPhysics()
                  : null,
              slivers: [
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: context.h(56) + context.h(6),
                    child: ValueListenableBuilder<double>(
                      valueListenable: _headerBackgroundProgress,
                      builder: (context, progress, child) => Container(
                        decoration: BoxDecoration(
                          color: AppColors.backgroundDark.withValues(
                            alpha: progress,
                          ),
                          border: Border(
                            bottom: BorderSide(
                              color: AppColors.borderStrong.withValues(
                                alpha: progress,
                              ),
                            ),
                          ),
                        ),
                        child: child,
                      ),
                      child: _MenuHeaderData(
                        onAddressTap: () => _openAddressSelector(context),
                        onRewardsTap: () => context.push(AppRoutes.rewards),
                        onNotificationsTap: () =>
                            context.push(AppRoutes.notifications),
                        transparent: true,
                      ),
                    ),
                  ),
                ),
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _MenuSearchFilterHeaderDelegate(
                    height: filterHeaderHeight,
                    child: Container(
                      color: AppColors.background,
                      padding: EdgeInsets.fromLTRB(
                        context.screenGutter,
                        context.h(1),
                        context.screenGutter,
                        context.h(2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: RdxSearchBar(
                                  controller: _searchController,
                                  showClearButton: true,
                                  isSearchActive: _isSearchActive,
                                  onChanged: _onSearchChanged,
                                  onSubmitted: _submitSearch,
                                  onSearch: _submitSearch,
                                  onClear: _clearSearch,
                                ),
                              ),
                              SizedBox(width: context.w(8)),
                              Material(
                                color: Colors.transparent,
                                borderRadius:
                                    BorderRadius.circular(context.w(12)),
                                child: InkWell(
                                  onTap: () => _openFilterSheet(context),
                                  borderRadius:
                                      BorderRadius.circular(context.w(20)),
                                  child: Container(
                                    height: context.h(48),
                                    width: context.h(48),
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceLight,
                                      borderRadius:
                                          BorderRadius.circular(context.w(20)),
                                      border:
                                          Border.all(color: AppColors.border),
                                    ),
                                    alignment: Alignment.center,
                                    child: Icon(
                                      Icons.tune,
                                      color: filterType ==
                                                  MenuFilterType.category &&
                                              sortOrder == MenuSortOrder.none
                                          ? AppColors.textPrimary
                                          : AppColors.primaryRedDark,
                                      size: context.w(24),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (hasFilterChips) ...[
                            SizedBox(height: context.h(9)),
                            SizedBox(
                              height: context.h(40),
                              child: filterValueOptionsAsync.when(
                                loading: () => const MenuFilterLoadingShimmer(),
                                error: (err, _) => Text(
                                  'Could not load ${filterType.label.toLowerCase()}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.bodySmall(context)
                                      .copyWith(color: AppColors.textMuted),
                                ),
                                data: (options) {
                                  return Align(
                                    alignment: Alignment.centerLeft,
                                    child: SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (filterType ==
                                              MenuFilterType.category)
                                            Padding(
                                              padding: EdgeInsets.only(
                                                  right: context.w(8)),
                                              child: AppFilterChip(
                                                label: 'All',
                                                isSelected: filterValue ==
                                                        null &&
                                                    (quickPickFilter == null ||
                                                        quickPickFilter
                                                            .isEmpty),
                                                onTap: () =>
                                                    _selectFilterValue(null),
                                              ),
                                            ),
                                          if (filterType ==
                                                  MenuFilterType.category &&
                                              quickPickFilter != null &&
                                              quickPickFilter.isNotEmpty)
                                            Padding(
                                              padding: EdgeInsets.only(
                                                right: context.w(8),
                                              ),
                                              child: AppFilterChip(
                                                label: quickPickFilter,
                                                isSelected: true,
                                                onTap: () => _selectFilterValue(
                                                  filterValue,
                                                ),
                                              ),
                                            ),
                                          ...options
                                              .where((value) =>
                                                  filterType !=
                                                      MenuFilterType.category ||
                                                  quickPickFilter == null ||
                                                  value.toLowerCase() !=
                                                      quickPickFilter
                                                          .toLowerCase())
                                              .map((value) {
                                            final isSelected =
                                                filterValue == value;
                                            return Padding(
                                              padding: EdgeInsets.only(
                                                  right: context.w(8)),
                                              child: AppFilterChip(
                                                label: value,
                                                isSelected: isSelected,
                                                onTap: () =>
                                                    _selectFilterValue(value),
                                              ),
                                            );
                                          }),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                if (hasNoProducts)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Transform.translate(
                      offset: Offset(0, -context.h(40)),
                      child: const EmptyStateMessage(message: 'No items found'),
                    ),
                  )
                else ...[
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      context.screenGutter,
                      context.h(2),
                      context.screenGutter,
                      0,
                    ),
                    sliver: _buildMenuCatalogSliver(context, productsAsync),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.symmetric(
                      horizontal: context.screenGutter,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        children: [
                          FadeRiseSwitcher(
                            child: pageState.isLoadingMore
                                ? const MenuCatalogLoadingShimmer(
                                    key: ValueKey('menu-more-loading'),
                                    itemCount: 4,
                                  )
                                : const SizedBox.shrink(
                                    key: ValueKey('menu-more-idle'),
                                  ),
                          ),
                          if (!pageState.isLoadingMore &&
                              pageState.error != null &&
                              pageState.items.isNotEmpty)
                            TextButton(
                              onPressed: () => unawaited(
                                ref
                                    .read(productsPaginationProvider.notifier)
                                    .loadMore(),
                              ),
                              child: const Text(
                                  'Could not load more items. Retry'),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const _MenuOfferBottomSpacer(),
                ],
              ],
            ),
          ),
        ),
        _MenuDependencyErrorOverlay(onRetry: retry),
      ],
    );
  }

  Widget _buildMenuCatalogSliver(
    BuildContext context,
    AsyncValue<List<MenuItemModel>> productsAsync,
  ) {
    if (_isSearchLoading) {
      return const SliverToBoxAdapter(
        child: MenuCatalogLoadingShimmer(),
      );
    }

    return productsAsync.when<Widget>(
      loading: () => const SliverToBoxAdapter(
        child: MenuCatalogLoadingShimmer(),
      ),
      error: (error, _) => SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: context.h(60)),
          child: Column(
            children: [
              Text(
                'Could not load menu',
                style: AppTextStyles.bodyLarge(context),
              ),
              SizedBox(height: context.h(10)),
              Text(
                error.toString(),
                style: AppTextStyles.bodySmall(context)
                    .copyWith(color: AppColors.textMuted),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: context.h(20)),
              TextButton(
                onPressed: () => unawaited(_reloadMenuPage(forceRefresh: true)),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      // data: (products) {
      //   final rowCount = (products.length + 1) ~/ 2;
      //   return SliverList(
      //     delegate: SliverChildBuilderDelegate(
      //       (context, rowIndex) {
      //         final firstIndex = rowIndex * 2;
      //         final secondIndex = firstIndex + 1;
      //         final firstProduct = products[firstIndex];
      //         final secondProduct =
      //             secondIndex < products.length ? products[secondIndex] : null;

      //         return Padding(
      //           padding: EdgeInsets.only(bottom: context.h(8)),
      //           child: Row(
      //             crossAxisAlignment: CrossAxisAlignment.start,
      //             children: [
      //               Expanded(
      //                 child: FadeRiseIn(
      //                   key: ValueKey('menu-product-${firstProduct.id}'),
      //                   delay: Duration.zero,
      //                   child: MenuItemCard(
      //                     product: firstProduct,
      //                     onAdd: () => _addToCart(firstProduct),
      //                   ),
      //                 ),
      //               ),
      //               SizedBox(width: context.w(10)),
      //               Expanded(
      //                 child: secondProduct == null
      //                     ? const SizedBox.shrink()
      //                     : FadeRiseIn(
      //                         key: ValueKey('menu-product-${secondProduct.id}'),
      //                         delay: Duration.zero,
      //                         child: MenuItemCard(
      //                           product: secondProduct,
      //                           onAdd: () => _addToCart(secondProduct),
      //                         ),
      //                       ),
      //               ),
      //             ],
      //           ),
      //         );
      //       },
      //       childCount: rowCount,
      //     ),
      //   );
      // },
      data: (products) {
        final rowCount = (products.length + 1) ~/ 2;
        return SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, rowIndex) {
              final firstIndex = rowIndex * 2;
              final secondIndex = firstIndex + 1;
              final firstProduct = products[firstIndex];
              final secondProduct =
                  secondIndex < products.length ? products[secondIndex] : null;

              return Padding(
                key: ValueKey('menu-row-$rowIndex'),
                padding: EdgeInsets.only(bottom: context.h(8)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: MenuItemCard(
                        key: ValueKey('product-${firstProduct.id}'),
                        product: firstProduct,
                        onAdd: () => _addToCart(firstProduct),
                      ),
                    ),
                    SizedBox(width: context.w(10)),
                    Expanded(
                      child: secondProduct == null
                          ? const SizedBox.shrink()
                          : MenuItemCard(
                              key: ValueKey('product-${secondProduct.id}'),
                              product: secondProduct,
                              onAdd: () => _addToCart(secondProduct),
                            ),
                    ),
                  ],
                ),
              );
            },
            childCount: rowCount,
            addAutomaticKeepAlives: false,
            addRepaintBoundaries: true,
          ),
        );
      },
    );
  }
}

class _MenuHeaderData extends ConsumerWidget {
  final VoidCallback onAddressTap;
  final VoidCallback onRewardsTap;
  final VoidCallback onNotificationsTap;
  final bool transparent;

  const _MenuHeaderData({
    required this.onAddressTap,
    required this.onRewardsTap,
    required this.onNotificationsTap,
    required this.transparent,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final addressesAsync = ref.watch(addressControllerProvider);
    final addresses = addressesAsync.valueOrNull ?? const <AddressModel>[];
    final defaultAddress =
        addresses.where((address) => address.isDefault).firstOrNull;
    final selectedAddress = ref.watch(selectedAddressProvider) ??
        defaultAddress ??
        (addresses.isEmpty ? null : addresses.first);
    final rewardWallet = ref.watch(rewardWalletProvider(0));

    return RdxHeader(
      address: selectedAddress,
      rewardWallet: rewardWallet,
      onAddressTap: onAddressTap,
      onRewardsTap: onRewardsTap,
      onNotificationsTap: onNotificationsTap,
      transparent: transparent,
    );
  }
}

class _MenuOfferBottomSpacer extends ConsumerWidget {
  const _MenuOfferBottomSpacer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasCartOffer = ref.watch(
      cartProgressOfferProvider.select((offer) => offer != null),
    );

    return SliverToBoxAdapter(
      child: SizedBox(
        height: context.h(92) + (hasCartOffer ? context.h(60) : 0),
      ),
    );
  }
}

class _MenuDependencyErrorOverlay extends ConsumerWidget {
  final VoidCallback onRetry;

  const _MenuDependencyErrorOverlay({required this.onRetry});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final addressesFailure = ref.watch(
      addressControllerProvider.select(
        (value) => value.isScreenError ? value : null,
      ),
    );
    final rewardsFailure = ref.watch(
      rewardWalletProvider(0).select(
        (value) => value.isScreenError ? value : null,
      ),
    );
    final offerFailure = ref.watch(
      serverCartOfferProgressProvider.select(
        (value) => value.isScreenError ? value : null,
      ),
    );
    final failure = addressesFailure ?? rewardsFailure ?? offerFailure;
    if (failure == null) return const SizedBox.shrink();

    return Positioned.fill(
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: screenErrorView(
          failure.error!,
          stackTrace: failure.stackTrace,
          onRetry: onRetry,
        ),
      ),
    );
  }
}

class _MenuSearchFilterHeaderDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;

  const _MenuSearchFilterHeaderDelegate({
    required this.height,
    required this.child,
  });

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) =>
      child;

  @override
  bool shouldRebuild(covariant _MenuSearchFilterHeaderDelegate oldDelegate) =>
      height != oldDelegate.height || child != oldDelegate.child;
}

/// Bottom sheet stages selections locally and only applies them on Done.
class _FilterTypeSheet extends ConsumerStatefulWidget {
  final Future<bool> Function(MenuFilterType, MenuSortOrder) onApply;

  const _FilterTypeSheet({required this.onApply});

  @override
  ConsumerState<_FilterTypeSheet> createState() => _FilterTypeSheetState();
}

class _FilterTypeSheetState extends ConsumerState<_FilterTypeSheet> {
  late MenuFilterType _filterType;
  late MenuSortOrder _sortOrder;
  bool _isApplying = false;

  @override
  void initState() {
    super.initState();
    _filterType = ref.read(selectedFilterTypeProvider);
    _sortOrder = ref.read(selectedMenuSortOrderProvider);
  }

  Future<void> _apply() async {
    setState(() => _isApplying = true);
    await widget.onApply(_filterType, _sortOrder);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Widget _option({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final context = this.context;
    return Padding(
      padding: EdgeInsets.only(bottom: context.h(7)),
      child: GestureDetector(
        onTap: _isApplying ? null : onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: context.h(38)),
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: context.w(8),
            vertical: context.h(7),
          ),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primaryRedDark.withValues(alpha: 0.12)
                : AppColors.surfaceLight,
            borderRadius: BorderRadius.circular(context.w(10)),
            border:
                isSelected ? Border.all(color: AppColors.primaryRedDark) : null,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: isSelected
                      ? AppTextStyles.bodySmallSemi(context)
                          .copyWith(color: AppColors.primaryRedDark)
                      : AppTextStyles.bodySmall(context)
                          .copyWith(color: AppColors.textPrimary),
                ),
              ),
              if (isSelected) ...[
                SizedBox(width: context.w(3)),
                Icon(
                  Icons.check,
                  color: AppColors.primaryRedDark,
                  size: context.w(15),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Filter by', style: AppTextStyles.bodyLarge(context)),
                    SizedBox(height: context.h(10)),
                    ...MenuFilterType.values.map((type) {
                      return _option(
                        label: type.label,
                        isSelected: _filterType == type,
                        onTap: () => setState(() => _filterType = type),
                      );
                    }),
                  ],
                ),
              ),
              SizedBox(width: context.w(10)),
              Container(
                width: 1,
                height: context.h(190),
                color: AppColors.border,
              ),
              SizedBox(width: context.w(10)),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sort by (prices)',
                      style: AppTextStyles.bodyLarge(context),
                    ),
                    SizedBox(height: context.h(10)),
                    ...MenuSortOrder.values.map((order) {
                      return _option(
                        label: order.label,
                        isSelected: _sortOrder == order,
                        onTap: () => setState(() => _sortOrder = order),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: context.h(8)),
          CustomButton(
            label: 'Done',
            onPressed: _apply,
            isLoading: _isApplying,
          ),
        ],
      ),
    );
  }
}
