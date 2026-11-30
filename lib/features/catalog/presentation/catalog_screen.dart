import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../bloc/catalog_bloc.dart';
import '../bloc/catalog_event.dart';
import '../bloc/catalog_state.dart';
import '../data/catalog_repository.dart';
import '../models/category.dart';
import '../models/product.dart';

/// Matches the reference mockup's price color — amber, not the brand
/// green, so price stands out from the rest of a product card's text.
const _priceAmber = Color(0xFFB07A1E);

/// MA-115. Replaces `HomeScreen`'s placeholder body — see that screen for
/// the surrounding AppBar/logout chrome, which this widget doesn't own.
/// Built against the spec's functional requirements (FR-1–FR-8); the
/// reference mockup only shows the plain-browse state, so error/empty/
/// search/filter chrome is this widget's own extrapolation in the same
/// visual language (see MA-115 §11 Risk #3), not something the mockup
/// itself depicts.
class CatalogScreen extends StatefulWidget {
  const CatalogScreen({this.showAllByDefault = false, this.initialCategoryId, super.key});

  /// Land on the "All" pill rather than the first category (Home's "View
  /// All"). Ignored when [initialCategoryId] names a real category.
  final bool showAllByDefault;

  /// Land on this category (Home's category tiles).
  final String? initialCategoryId;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  @override
  void initState() {
    super.initState();
    // The only place that starts this bloc for the screen — a second
    // CatalogStarted from the parent would be cancelled by this one
    // (restartable), which is how "View All" used to land on the first
    // category instead of "All".
    context.read<CatalogBloc>().add(
          CatalogStarted(
            showAllByDefault: widget.showAllByDefault,
            initialCategoryId: widget.initialCategoryId,
          ),
        );
  }

  Future<void> _openFilterSheet(BuildContext context, CatalogState state) async {
    final result = await showModalBottomSheet<CatalogFilters>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => _FilterSheet(
        initial: state.filters,
        categories: state.categories,
      ),
    );
    if (result != null && context.mounted) {
      context.read<CatalogBloc>().add(FiltersApplied(result));
    }
  }

  Future<void> _openSortSheet(BuildContext context, CatalogSort? current) async {
    final selection = await showModalBottomSheet<_SortSelection>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => _SortSheet(current: current),
    );
    if (selection != null && selection.sort != current && context.mounted) {
      context.read<CatalogBloc>().add(SortChanged(selection.sort));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CatalogBloc, CatalogState>(
      builder: (context, state) {
        return Column(
          children: [
            _CategoryBar(state: state),
            _CatalogToolbar(
              state: state,
              onFilterTap: () => _openFilterSheet(context, state),
              onSortTap: () => _openSortSheet(context, state.sort),
            ),
            if (!state.filters.isEmpty) _ActiveFilterChips(state: state),
            Expanded(child: _CatalogBody(state: state)),
          ],
        );
      },
    );
  }
}

String _sortLabel(CatalogSort? sort) => switch (sort) {
      null => 'Relevance',
      CatalogSort.priceAsc => 'Price: Low to High',
      CatalogSort.priceDesc => 'Price: High to Low',
      CatalogSort.newest => 'Newest first',
    };

/// Short form for the toolbar button, so it never wraps on a phone.
String _sortShortLabel(CatalogSort? sort) => switch (sort) {
      null => 'Sort',
      CatalogSort.priceAsc => 'Price ↑',
      CatalogSort.priceDesc => 'Price ↓',
      CatalogSort.newest => 'Newest',
    };

/// Horizontal category rail — "All" first, then every real category. Uses
/// the full width; filter/sort live in [_CatalogToolbar] below it.
class _CategoryBar extends StatelessWidget {
  const _CategoryBar({required this.state});

  final CatalogState state;

  IconData _iconFor(String? iconName) => switch (iconName) {
        'milk' => Icons.local_drink,
        'curd' => Icons.icecream_outlined,
        'paneer' => Icons.layers,
        'ghee' => Icons.opacity,
        'veggies' => Icons.eco,
        _ => Icons.storefront,
      };

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const Key('category-bar'),
      height: 100,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
        children: [
          _CategoryPill(
            categoryKey: 'category-all',
            label: 'All',
            icon: Icons.apps,
            selected: state.showingAll,
            onTap: () => context.read<CatalogBloc>().add(const AllProductsSelected()),
          ),
          for (final category in state.categories)
            _CategoryPill(
              categoryKey: 'category-${category.id}',
              label: category.name,
              icon: _iconFor(category.iconName),
              selected: !state.showingAll && category.id == state.selectedCategoryId,
              onTap: () => context.read<CatalogBloc>().add(CategorySelected(category.id)),
            ),
        ],
      ),
    );
  }
}

/// "Filter" and "Sort" pill buttons plus the result count, in one row under
/// the category rail.
class _CatalogToolbar extends StatelessWidget {
  const _CatalogToolbar({
    required this.state,
    required this.onFilterTap,
    required this.onSortTap,
  });

  final CatalogState state;
  final VoidCallback onFilterTap;
  final VoidCallback onSortTap;

  @override
  Widget build(BuildContext context) {
    final count = state.filters.activeCount;
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Row(
        children: [
          // Scrolls sideways instead of overflowing if both buttons (with an
          // active filter count and a sort label) don't fit a narrow screen.
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _ToolbarButton(
                    buttonKey: const Key('catalog-filter-toggle'),
                    icon: Icons.tune,
                    label: 'Filter',
                    active: count > 0,
                    tooltip: 'Filters ($count)',
                    trailing: count > 0
                        ? Container(
                            key: const Key('catalog-filter-count'),
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '$count',
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          )
                        : null,
                    onTap: onFilterTap,
                  ),
                  const SizedBox(width: 8),
                  _ToolbarButton(
                    buttonKey: const Key('catalog-sort-toggle'),
                    icon: Icons.swap_vert,
                    label: _sortShortLabel(state.sort),
                    active: state.sort != null,
                    tooltip: 'Sort: ${_sortLabel(state.sort)}',
                    trailing: const Icon(Icons.keyboard_arrow_down, size: 18),
                    onTap: onSortTap,
                  ),
                ],
              ),
            ),
          ),
          if (state.status == CatalogStatus.loaded) ...[
            const SizedBox(width: 8),
            Text(
              '${state.products.length} ${state.products.length == 1 ? 'item' : 'items'}',
              key: const Key('catalog-result-count'),
              maxLines: 1,
              style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey.shade600),
            ),
          ],
        ],
      ),
    );
  }
}

class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.active,
    required this.tooltip,
    required this.onTap,
    this.trailing,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final bool active;
  final String tooltip;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final foreground = active ? primary : Colors.grey.shade800;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? primary.withValues(alpha: 0.08) : Colors.white,
        shape: StadiumBorder(
          side: BorderSide(color: active ? primary : Colors.grey.shade300),
        ),
        child: InkWell(
          key: buttonKey,
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: IconTheme.merge(
              data: IconThemeData(color: foreground),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 18),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 13,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One removable chip per active filter, plus "Clear all".
class _ActiveFilterChips extends StatelessWidget {
  const _ActiveFilterChips({required this.state});

  final CatalogState state;

  @override
  Widget build(BuildContext context) {
    final filters = state.filters;
    final bloc = context.read<CatalogBloc>();
    void apply(CatalogFilters next) => bloc.add(FiltersApplied(next));

    CatalogFilters rebuild({
      List<String>? categoryIds,
      bool clearPrice = false,
      bool? vegOnly,
      bool? organicOnly,
    }) =>
        CatalogFilters(
          categoryIds: categoryIds ?? filters.categoryIds,
          minPrice: clearPrice ? null : filters.minPrice,
          maxPrice: clearPrice ? null : filters.maxPrice,
          vegOnly: vegOnly ?? filters.vegOnly,
          organicOnly: organicOnly ?? filters.organicOnly,
        );

    String categoryName(String id) {
      for (final c in state.categories) {
        if (c.id == id) return c.name;
      }
      return id;
    }

    final chips = <Widget>[
      for (final id in filters.categoryIds)
        _RemovableChip(
          chipKey: Key('active-filter-category-$id'),
          label: categoryName(id),
          onRemove: () => apply(rebuild(categoryIds: [...filters.categoryIds]..remove(id))),
        ),
      if (filters.minPrice != null || filters.maxPrice != null)
        _RemovableChip(
          chipKey: const Key('active-filter-price'),
          label: '₹${(filters.minPrice ?? 0).round()} – '
              '${filters.maxPrice == null ? '₹${_FilterSheetState.maxPrice.round()}+' : '₹${filters.maxPrice!.round()}'}',
          onRemove: () => apply(rebuild(clearPrice: true)),
        ),
      if (filters.vegOnly)
        _RemovableChip(
          chipKey: const Key('active-filter-veg'),
          label: 'Veg only',
          onRemove: () => apply(rebuild(vegOnly: false)),
        ),
      if (filters.organicOnly)
        _RemovableChip(
          chipKey: const Key('active-filter-organic'),
          label: 'Organic',
          onRemove: () => apply(rebuild(organicOnly: false)),
        ),
    ];

    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        children: [
          for (final chip in chips) Padding(padding: const EdgeInsets.only(right: 8), child: chip),
          TextButton(
            key: const Key('active-filters-clear-all'),
            onPressed: () => apply(const CatalogFilters()),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: const Text('Clear all'),
          ),
        ],
      ),
    );
  }
}

class _RemovableChip extends StatelessWidget {
  const _RemovableChip({required this.chipKey, required this.label, required this.onRemove});

  final Key chipKey;
  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return InputChip(
      key: chipKey,
      label: Text(label),
      labelStyle: TextStyle(color: primary, fontSize: 12, fontWeight: FontWeight.w600),
      backgroundColor: primary.withValues(alpha: 0.08),
      side: BorderSide(color: primary.withValues(alpha: 0.3)),
      shape: const StadiumBorder(),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      deleteIcon: const Icon(Icons.close, size: 16),
      deleteIconColor: primary,
      onDeleted: onRemove,
    );
  }
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
    required this.categoryKey,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String categoryKey;
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: Key(categoryKey),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(40),
        onTap: onTap,
        child: SizedBox(
          width: 68,
          child: Column(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: selected
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.primaryContainer,
                child: Icon(
                  icon,
                  color: selected ? Colors.white : Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CatalogBody extends StatelessWidget {
  const _CatalogBody({required this.state});

  final CatalogState state;

  @override
  Widget build(BuildContext context) {
    switch (state.status) {
      case CatalogStatus.initial:
      case CatalogStatus.loading:
        return const _LoadingSkeleton();
      case CatalogStatus.error:
        return _ErrorState(message: state.errorMessage);
      case CatalogStatus.empty:
        return state.searchQuery.isNotEmpty
            ? _SearchEmptyState(query: state.searchQuery)
            : const _CategoryEmptyState();
      case CatalogStatus.loaded:
        return _ProductGrid(products: state.products);
    }
  }
}

class _LoadingSkeleton extends StatelessWidget {
  const _LoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 3,
      itemBuilder: (context, index) => Container(
        height: 96,
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message ?? 'Something went wrong.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('catalog-retry-button'),
              onPressed: () => context.read<CatalogBloc>().add(const CatalogRetryRequested()),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryEmptyState extends StatelessWidget {
  const _CategoryEmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      key: Key('category-empty-state'),
      child: Text('No products in this category yet'),
    );
  }
}

class _SearchEmptyState extends StatelessWidget {
  const _SearchEmptyState({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const Key('search-empty-state'),
      child: Text("No products found for '$query'"),
    );
  }
}

class _ProductGrid extends StatelessWidget {
  const _ProductGrid({required this.products});

  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    // MA-115 §6 responsive table: single column under 600dp, 2-column grid
    // at/above it.
    final isTablet = MediaQuery.sizeOf(context).width >= 600;
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: products.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: isTablet ? 2 : 1,
        mainAxisExtent: 112,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemBuilder: (context, index) => _ProductCard(
        product: products[index],
        // MA-120 FR-1: out-of-stock products stay tappable (dimmed-but-not-
        // disabled, per MA-22's existing treatment) — the configuration
        // screen shows its own out-of-stock state (FR-6) rather than this
        // card blocking navigation to it.
        onTap: () => context.push('/product/${products[index].id}', extra: products[index]),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onTap});

  final Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final deemphasized = product.stockState == StockState.outOfStock;
    return Opacity(
      opacity: deemphasized ? 0.6 : 1,
      child: Material(
        key: Key('product-card-${product.id}'),
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 72,
                    height: 72,
                    child: product.imageUrl != null
                        ? Image.network(
                            product.imageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                _ProductImageFallback(product: product, theme: theme),
                          )
                        : _ProductImageFallback(product: product, theme: theme),
                  ),
                ),
                if (product.tag != null)
                  Positioned(
                    top: 4,
                    left: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        product.tag!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                if (product.subscriptionEligible)
                  Positioned(
                    bottom: 2,
                    right: 2,
                    child: Container(
                      key: Key('subscription-badge-${product.id}'),
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.autorenew, size: 14, color: theme.colorScheme.primary),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    product.name,
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(product.unit, style: theme.textTheme.bodySmall),
                  const SizedBox(height: 4),
                  Text(
                    '₹${product.price.toStringAsFixed(0)}',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(color: _priceAmber, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
            SizedBox(width: 84, child: _ProductAction(product: product)),
          ],
        ),
          ),
        ),
      ),
    );
  }
}

/// The backend has no real product-image pipeline yet (`imageUrl` is
/// always null in seeded data — see catalog service's own README), so
/// this bundles the same photos the reference mockups use, keyed by
/// product id (see assets/images/README.md). Falls back to the old grey
/// placeholder icon for any product id that isn't one of the ones
/// bundled — a new product added on the backend degrades gracefully
/// rather than crashing on a missing asset.
class _ProductImageFallback extends StatelessWidget {
  const _ProductImageFallback({required this.product, required this.theme});

  final Product product;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/products/${product.id}.jpg',
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => Container(
        color: theme.colorScheme.primaryContainer,
        child: Icon(Icons.image_outlined, color: theme.colorScheme.primary),
      ),
    );
  }
}

class _ProductAction extends StatelessWidget {
  const _ProductAction({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    switch (product.stockState) {
      case StockState.outOfStock:
        return Text(
          'Out of Stock',
          key: Key('out-of-stock-${product.id}'),
          style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12),
        );
      case StockState.availableFrom:
        final date = product.availableFrom;
        return Text(
          date == null ? 'Available soon' : 'Available from ${DateFormat.yMMMd().format(date)}',
          key: Key('available-from-${product.id}'),
          textAlign: TextAlign.end,
          style: Theme.of(context).textTheme.bodySmall,
        );
      case StockState.inStock:
        return FilledButton(
          // MA-23: Add opens the same product-configuration screen the
          // card's own onTap (above) does — quantity/frequency/date are
          // chosen there, not inline on this row.
          onPressed: () => context.push('/product/${product.id}', extra: product),
          style: FilledButton.styleFrom(minimumSize: const Size(64, 36)),
          child: const Text('Add'),
        );
    }
  }
}

/// Wraps the sort sheet's result so "Relevance" (a `null` sort) can be told
/// apart from the sheet being dismissed (a `null` result).
class _SortSelection {
  const _SortSelection(this.sort);

  final CatalogSort? sort;
}

class _SortSheet extends StatelessWidget {
  const _SortSheet({required this.current});

  final CatalogSort? current;

  static const _options = <CatalogSort?>[
    null,
    CatalogSort.priceAsc,
    CatalogSort.priceDesc,
    CatalogSort.newest,
  ];

  static IconData _icon(CatalogSort? sort) => switch (sort) {
        null => Icons.auto_awesome_outlined,
        CatalogSort.priceAsc => Icons.trending_up,
        CatalogSort.priceDesc => Icons.trending_down,
        CatalogSort.newest => Icons.fiber_new_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
        child: Column(
          key: const Key('catalog-sort-sheet'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Sort by',
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            for (final option in _options)
              Builder(
                builder: (context) {
                  final selected = option == current;
                  return ListTile(
                    key: Key('catalog-sort-${option?.name ?? 'relevance'}'),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    selected: selected,
                    selectedTileColor: primary.withValues(alpha: 0.08),
                    selectedColor: primary,
                    leading: Icon(_icon(option)),
                    title: Text(
                      _sortLabel(option),
                      style: TextStyle(fontWeight: selected ? FontWeight.w600 : FontWeight.w400),
                    ),
                    trailing: selected ? Icon(Icons.check_circle, color: primary) : null,
                    onTap: () => Navigator.of(context).pop(_SortSelection(option)),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial, required this.categories});

  final CatalogFilters initial;
  final List<Category> categories;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late Set<String> _categoryIds;
  late bool _vegOnly;
  late bool _organicOnly;
  late RangeValues _priceRange;

  static const maxPrice = 500.0;

  @override
  void initState() {
    super.initState();
    _categoryIds = widget.initial.categoryIds.toSet();
    _vegOnly = widget.initial.vegOnly;
    _organicOnly = widget.initial.organicOnly;
    _priceRange = RangeValues(
      widget.initial.minPrice ?? 0,
      widget.initial.maxPrice ?? maxPrice,
    );
  }

  bool get _isPristine =>
      _categoryIds.isEmpty &&
      !_vegOnly &&
      !_organicOnly &&
      _priceRange.start == 0 &&
      _priceRange.end == maxPrice;

  void _clearAll() => setState(() {
        _categoryIds = {};
        _vegOnly = false;
        _organicOnly = false;
        _priceRange = const RangeValues(0, maxPrice);
      });

  String _priceText(double value) =>
      value >= maxPrice ? '₹${maxPrice.round()}+' : '₹${value.round()}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.8;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        key: const Key('catalog-filter-sheet'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Filters',
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton(
                  key: const Key('catalog-filter-clear'),
                  onPressed: _isPristine ? null : _clearAll,
                  child: const Text('Clear all'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.categories.isNotEmpty) ...[
                    const _FilterSectionTitle('Category'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final category in widget.categories)
                          _SheetChip(
                            chipKey: Key('filter-category-${category.id}'),
                            label: category.name,
                            selected: _categoryIds.contains(category.id),
                            onSelected: (selected) => setState(() {
                              if (selected) {
                                _categoryIds.add(category.id);
                              } else {
                                _categoryIds.remove(category.id);
                              }
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                  Row(
                    children: [
                      const Expanded(child: _FilterSectionTitle('Price range')),
                      Text(
                        '${_priceText(_priceRange.start)} – ${_priceText(_priceRange.end)}',
                        key: const Key('filter-price-label'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  RangeSlider(
                    key: const Key('filter-price-slider'),
                    min: 0,
                    max: maxPrice,
                    divisions: 50,
                    values: _priceRange,
                    labels: RangeLabels(_priceText(_priceRange.start), _priceText(_priceRange.end)),
                    onChanged: (values) => setState(() => _priceRange = values),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('₹0', style: theme.textTheme.bodySmall),
                        Text(_priceText(maxPrice), style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const _FilterSectionTitle('Preferences'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _SheetChip(
                        chipKey: const Key('filter-veg'),
                        label: 'Veg only',
                        icon: Icons.eco_outlined,
                        selected: _vegOnly,
                        onSelected: (value) => setState(() => _vegOnly = value),
                      ),
                      _SheetChip(
                        chipKey: const Key('filter-organic'),
                        label: 'Organic',
                        icon: Icons.spa_outlined,
                        selected: _organicOnly,
                        onSelected: (value) => setState(() => _organicOnly = value),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Colors.grey.shade200)),
              ),
              child: FilledButton(
                key: const Key('catalog-filter-apply'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () => Navigator.of(context).pop(
                  CatalogFilters(
                    categoryIds: _categoryIds.toList(),
                    minPrice: _priceRange.start > 0 ? _priceRange.start : null,
                    maxPrice: _priceRange.end < maxPrice ? _priceRange.end : null,
                    vegOnly: _vegOnly,
                    organicOnly: _organicOnly,
                  ),
                ),
                child: const Text('Show results'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterSectionTitle extends StatelessWidget {
  const _FilterSectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _SheetChip extends StatelessWidget {
  const _SheetChip({
    required this.chipKey,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.icon,
  });

  final Key chipKey;
  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return FilterChip(
      key: chipKey,
      label: Text(label),
      avatar: icon == null || selected ? null : Icon(icon, size: 18),
      selected: selected,
      onSelected: onSelected,
      showCheckmark: true,
      checkmarkColor: primary,
      selectedColor: primary.withValues(alpha: 0.12),
      backgroundColor: Colors.white,
      side: BorderSide(color: selected ? primary : Colors.grey.shade300),
      shape: const StadiumBorder(),
      labelStyle: TextStyle(
        color: selected ? primary : Colors.grey.shade800,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
      ),
    );
  }
}
