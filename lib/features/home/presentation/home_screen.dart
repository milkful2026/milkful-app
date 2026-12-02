import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_event.dart';
import '../../auth/bloc/auth_state.dart';
import '../../catalog/bloc/catalog_bloc.dart';
import '../../catalog/bloc/catalog_event.dart';
import '../../catalog/bloc/catalog_state.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../catalog/models/category.dart';
import '../../catalog/models/product.dart';
import '../../catalog/presentation/widgets/promo_banner.dart';
import '../../onboarding/bloc/registration_bloc.dart';
import '../../onboarding/data/registration_repository.dart';
import '../../subscriptions/data/subscription_repository.dart';
import '../../subscriptions/models/subscription_view.dart';
import '../../auth/data/profile_repository.dart';
import '../../cart/data/cart_repository.dart';
import '../../wallet/data/wallet_balance_repository.dart';
import '../bloc/cart_count_cubit.dart';
import '../bloc/home_header_cubit.dart';
import '../bloc/home_subscriptions_cubit.dart';
import '../../onboarding/bloc/registration_event.dart';
import '../../onboarding/bloc/registration_state.dart';

/// MA-1's spec explicitly puts a real Home (catalog, cart, subscriptions)
/// out of scope; MA-21 adds the role-aware indicator (FR-4) and a logout
/// entry point (FR-5) on top of the placeholder MA-1 left here; MA-115
/// added the real catalog.
///
/// This screen has since absorbed what used to be three separate
/// onboarding steps:
/// - **Name**: no longer collected from the user at all — the old dedicated
///   screen, and later the inline Home-screen prompt that replaced it, are
///   both gone. Registration now submits automatically as soon as
///   serviceability is confirmed (see registration_bloc.dart's
///   `_submitRegistration`), with a placeholder name the UI never shows.
/// - **Consent**: no longer a gated step at all — Terms & Privacy
///   acceptance is implicit (Welcome screen's own "by continuing you
///   agree..." footer), so registration always submits with both marked
///   accepted.
/// - **Delivery slot**: gone as a choice — Freshoza delivers mornings
///   only. [_DeliveryCalendar] below shows the next 7 days of the
///   customer's subscription deliveries instead.
///
/// Body layout now follows the Freshoza landing-page reference mockup
/// (location header, search entry, promo banner, categories, bestsellers,
/// bento deals grid) rather than embedding [CatalogScreen] directly — the
/// full browse/search/filter/sort experience [CatalogScreen] already
/// provides now lives one tap away, at `/catalog` (see [CatalogPage]),
/// reached via "View All", a category tile, or the search bar.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final CatalogBloc _catalogBloc;
  late final HomeSubscriptionsCubit _subscriptionsCubit;
  late final HomeHeaderCubit _headerCubit;
  late final CartCountCubit _cartCountCubit;
  GoRouter? _router;
  bool _wasOnHome = true;

  @override
  void initState() {
    super.initState();
    // CatalogRepository & co. are app-wide (main.dart); only these
    // screen-scoped blocs/cubits live here, so their state doesn't outlive
    // Home the way the repositories/HTTP client should.
    _catalogBloc = CatalogBloc(repository: context.read())..add(const CatalogStarted());
    _subscriptionsCubit = HomeSubscriptionsCubit(
      repository: context.read<SubscriptionRepository>(),
      catalogRepository: context.read<CatalogRepository>(),
    )..load();
    _headerCubit = HomeHeaderCubit(
      profiles: context.read<ProfileRepository>(),
      wallet: context.read<WalletBalanceRepository>(),
      registration: context.read<RegistrationRepository>(),
    )..load();
    _cartCountCubit = CartCountCubit(repository: context.read<CartRepository>())..load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final router = GoRouter.maybeOf(context);
    if (router != _router) {
      _router?.routerDelegate.removeListener(_onRouteChanged);
      _router = router?..routerDelegate.addListener(_onRouteChanged);
    }
  }

  /// Pages pushed on top of Home (product, cart, catalog, wallet top-up…)
  /// change the cart, wallet and subscriptions — refresh them the moment
  /// Home is back on top.
  void _onRouteChanged() {
    final router = _router;
    if (router == null || !mounted) return;
    final onHome = router.state.uri.path == '/home';
    if (onHome && !_wasOnHome) {
      _cartCountCubit.load();
      _headerCubit.refreshWallet();
      _subscriptionsCubit.load();
    }
    _wasOnHome = onHome;
  }

  @override
  void dispose() {
    _router?.routerDelegate.removeListener(_onRouteChanged);
    _catalogBloc.close();
    _subscriptionsCubit.close();
    _headerCubit.close();
    _cartCountCubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _catalogBloc),
        // Drives each product card's "Daily Subscription" toggle and the
        // delivery calendar.
        BlocProvider.value(value: _subscriptionsCubit),
        BlocProvider.value(value: _headerCubit),
        BlocProvider.value(value: _cartCountCubit),
      ],
      child: BlocListener<RegistrationBloc, RegistrationState>(
        listenWhen: (previous, current) => previous.phase != current.phase,
        listener: (context, state) {
          if (state.phase == RegistrationPhase.submitFailed) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.errorMessage ?? 'Something went wrong. Please try again.'),
                action: SnackBarAction(
                  label: 'Retry',
                  onPressed: () =>
                      context.read<RegistrationBloc>().add(const RegistrationRetryRequested()),
                ),
              ),
            );
            return;
          }
          if (state.phase != RegistrationPhase.success) return;
          // AuthBloc's own profile lookup was skipped at OTP-verify time
          // (the profile didn't exist yet) — refresh it now so the rest of
          // Home picks up the real accountType, and reload the header now
          // that the address exists.
          context.read<AuthBloc>().add(const ProfileRefreshRequested());
          _headerCubit.load();
          final zoneId = state.draft.zoneId;
          if (zoneId != null) {
            context.read<RegistrationBloc>().add(DeliverySlotsRequested(zoneId));
          }
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_walletMessage(state.result?.walletStatus))),
          );
        },
        child: Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                const _LandingHeader(),
                Expanded(
                  child: BlocBuilder<CatalogBloc, CatalogState>(
                    builder: (context, catalogState) {
                      return SingleChildScrollView(
                        padding: const EdgeInsets.only(bottom: 96),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            BlocBuilder<AuthBloc, AuthState>(
                              builder: (context, state) {
                                final accountType =
                                    state is AuthAuthenticated ? state.accountType : null;
                                if (accountType != 'B2B') return const SizedBox.shrink();
                                return const Padding(
                                  padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Chip(label: Text('B2B account')),
                                  ),
                                );
                              },
                            ),
                            _SearchEntry(onTap: () => context.push('/catalog')),
                            PromoBanner(onShopNow: () => context.push('/catalog')),
                            const _DeliveryCalendar(),
                            _CategoriesSection(
                              categories: catalogState.categories,
                              onViewAll: () => context.push('/catalog'),
                              onCategoryTap: (category) =>
                                  context.push('/catalog?category=${Uri.encodeQueryComponent(category.id)}'),
                            ),
                            _BestsellersSection(products: catalogState.products),
                            _PureMilkSection(categories: catalogState.categories),
                            const _MorningFreshnessSection(),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: const _HomeBottomNav(),
          floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
          floatingActionButton: const _CartBar(),
        ),
      ),
    );
  }

  String _walletMessage(String? walletStatus) => switch (walletStatus) {
        'PENDING' => 'Welcome to Freshoza! Your wallet is being set up.',
        'FAILED' => 'Welcome to Freshoza! Wallet setup incomplete — contact support if this persists.',
        _ => 'Welcome to Freshoza! Your wallet is ready.',
      };
}

/// Fixed (non-scrolling) top bar: the profile avatar (opens the Menu), the
/// morning delivery window with the default address under it, and the
/// wallet balance (opens the Wallet).
class _LandingHeader extends StatelessWidget {
  const _LandingHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final header = context.watch<HomeHeaderCubit>().state;
    final draftCity = context.select<RegistrationBloc, String?>((b) => b.state.draft.address?.city);
    final address = header.profile?.defaultAddress;
    final addressText = address != null
        ? [...address.lines, address.city].where((s) => s.trim().isNotEmpty).join(', ')
        : (draftCity == null || draftCity.isEmpty ? 'Set your delivery address' : draftCity);
    final window = header.slot?.timeWindow ?? '6-8 AM';

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 16, offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Open menu',
            child: InkWell(
              key: const Key('home-menu-button'),
              customBorder: const CircleBorder(),
              onTap: () => context.push('/menu'),
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
                  border: Border.all(color: theme.colorScheme.primary, width: 1.5),
                ),
                child: Icon(Icons.person, color: theme.colorScheme.primary, size: 28),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(Icons.wb_sunny_outlined, size: 16, color: theme.colorScheme.primary),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        window,
                        key: const Key('home-header-window'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF1F2A2E),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 1),
                Text(
                  addressText,
                  key: const Key('home-header-address'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey.shade700),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _WalletBadge(balance: header.walletBalance),
        ],
      ),
    );
  }
}

/// Wallet icon sitting on a dark balance pill; opens the Wallet.
class _WalletBadge extends StatelessWidget {
  const _WalletBadge({required this.balance});

  final int? balance;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final label = balance == null ? '₹ --' : '₹${NumberFormat.decimalPattern('en_IN').format(balance)}';
    return Semantics(
      button: true,
      label: 'Wallet balance $label',
      excludeSemantics: true,
      child: InkWell(
        key: const Key('home-wallet'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.go('/wallet'),
        child: SizedBox(
          width: 76,
          height: 52,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Positioned(
                bottom: 0,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 68),
                  padding: const EdgeInsets.fromLTRB(10, 12, 10, 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F2A2E),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: primary.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    label,
                    key: const Key('home-wallet-balance'),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              Container(
                width: 30,
                height: 26,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.account_balance_wallet, color: primary, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Floating "Cart · N items  ›" bar at the bottom centre, shown while the
/// cart has items.
class _CartBar extends StatelessWidget {
  const _CartBar();

  @override
  Widget build(BuildContext context) {
    final count = context.watch<CartCountCubit>().state;
    if (count == 0) return const SizedBox.shrink();
    final primary = Theme.of(context).colorScheme.primary;
    return Semantics(
      button: true,
      label: 'Cart, $count ${count == 1 ? 'item' : 'items'}',
      excludeSemantics: true,
      child: Material(
        color: const Color(0xFF1F2A2E),
        elevation: 6,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: const Key('cart-fab'),
          borderRadius: BorderRadius.circular(14),
          onTap: () => context.push('/cart'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Cart',
                      style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '$count ${count == 1 ? 'item' : 'items'}',
                      key: const Key('cart-bar-count'),
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(width: 18),
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: primary, borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.chevron_right, color: Colors.white, size: 28),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tapping in opens the full search/browse experience at `/catalog`
/// ([CatalogPage]) instead of filtering in place — Home's landing sections
/// (bestsellers, bento deals) aren't a search results surface, and
/// [CatalogScreen] already owns the real category rail/filter/sort chrome
/// that a results view needs.
class _SearchEntry extends StatelessWidget {
  const _SearchEntry({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        elevation: 1,
        child: InkWell(
          key: const Key('home-search-entry'),
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Icon(Icons.search, color: Colors.grey.shade500),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Search fresh organic milk, ghee...',
                    style: TextStyle(color: Colors.grey.shade500),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Next 7 days of the customer's subscription deliveries — a date strip
/// with a status dot per day (scheduled / paused / skipped) and, below it,
/// what's coming on the selected day, or an "ADD" prompt when nothing is.
/// Tomorrow is selected by default: today's delivery has already gone out
/// (or is past cut-off) by the time anyone looks. Freshoza delivers in a
/// single morning slot, so there's no slot choice here — just the window.
class _DeliveryCalendar extends StatefulWidget {
  const _DeliveryCalendar();

  @override
  State<_DeliveryCalendar> createState() => _DeliveryCalendarState();
}

class _DeliveryCalendarState extends State<_DeliveryCalendar> {
  static const _days = 7;
  int _selected = 1;

  Future<void> _openCatalog() async {
    final cubit = context.read<HomeSubscriptionsCubit>();
    await context.push('/catalog');
    await cubit.load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subscriptions = context.watch<HomeSubscriptionsCubit>().state;
    final slot = context.select<HomeHeaderCubit, DeliverySlot?>((cubit) => cubit.state.slot) ??
        context.select<RegistrationBloc, DeliverySlot?>(
          (bloc) => bloc.state.availableSlots.defaultSlot,
        );
    final now = DateTime.now();
    final days = [for (var i = 0; i < _days; i++) DateTime(now.year, now.month, now.day + i)];

    List<(SubscriptionView, DayDelivery)> entriesFor(DateTime day) => [
          for (final s in subscriptions)
            if (s.deliveryOn(day) case final d when d != DayDelivery.none) (s, d),
        ];

    final selectedDay = days[_selected];
    return Container(
      key: const Key('delivery-calendar'),
      margin: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 16, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.wb_sunny_outlined, color: theme.colorScheme.primary, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Your deliveries',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'Morning delivery · ${slot?.timeWindow ?? '6-8 AM'}',
                      key: const Key('delivery-calendar-window'),
                      style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
              TextButton(
                key: const Key('delivery-calendar-manage'),
                onPressed: () => context.go('/subscriptions'),
                child: const Text('Manage'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            key: const Key('delivery-date-strip'),
            height: 78,
            child: Row(
              children: [
                for (var i = 0; i < days.length; i++)
                  Expanded(
                    child: _DayCell(
                      key: Key('delivery-day-$i'),
                      date: days[i],
                      isToday: i == 0,
                      selected: i == _selected,
                      status: _dayStatus(entriesFor(days[i])),
                      onTap: () => setState(() => _selected = i),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _DayDetails(
            relativeLabel: switch (_selected) {
              0 => 'today',
              1 => 'tomorrow',
              _ => DateFormat('EEE, d MMM').format(selectedDay),
            },
            isRelative: _selected <= 1,
            entries: entriesFor(selectedDay),
            onAdd: _openCatalog,
            onManage: () => context.go('/subscriptions'),
          ),
        ],
      ),
    );
  }

  /// One dot per day: scheduled wins over paused, paused over skipped.
  DayDelivery _dayStatus(List<(SubscriptionView, DayDelivery)> entries) {
    final statuses = {for (final e in entries) e.$2};
    for (final s in const [DayDelivery.scheduled, DayDelivery.paused, DayDelivery.skipped]) {
      if (statuses.contains(s)) return s;
    }
    return DayDelivery.none;
  }
}

Color _deliveryColor(DayDelivery status, ThemeData theme) => switch (status) {
      DayDelivery.scheduled => theme.colorScheme.primary,
      DayDelivery.paused => const Color(0xFFD89614),
      DayDelivery.skipped => Colors.grey.shade500,
      DayDelivery.none => Colors.transparent,
    };

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.isToday,
    required this.selected,
    required this.status,
    required this.onTap,
    super.key,
  });

  final DateTime date;
  final bool isToday;
  final bool selected;
  final DayDelivery status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final statusText = switch (status) {
      DayDelivery.scheduled => 'delivery scheduled',
      DayDelivery.paused => 'paused',
      DayDelivery.skipped => 'skipped',
      DayDelivery.none => 'no delivery',
    };
    return Semantics(
      button: true,
      selected: selected,
      label: '${DateFormat('EEEE d MMMM').format(date)}, $statusText',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              isToday ? 'Today' : DateFormat('EEE').format(date),
              maxLines: 1,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? primary : Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 4),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? primary : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? primary
                      : isToday
                          ? primary.withValues(alpha: 0.5)
                          : Colors.grey.shade300,
                ),
              ),
              child: Text(
                '${date.day}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: selected ? Colors.white : Colors.black87,
                  decoration: status == DayDelivery.skipped ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
            const SizedBox(height: 5),
            Container(
              key: status == DayDelivery.none ? null : Key('delivery-dot-${status.name}'),
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: _deliveryColor(status, theme),
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayDetails extends StatelessWidget {
  const _DayDetails({
    required this.relativeLabel,
    required this.isRelative,
    required this.entries,
    required this.onAdd,
    required this.onManage,
  });

  /// "today" / "tomorrow" / "Wed, 3 Dec".
  final String relativeLabel;

  /// Whether [relativeLabel] is "today"/"tomorrow" (reads "for tomorrow")
  /// rather than a date (reads "on Wed, 3 Dec").
  final bool isRelative;
  final List<(SubscriptionView, DayDelivery)> entries;
  final VoidCallback onAdd;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final when = isRelative ? 'for $relativeLabel' : 'on $relativeLabel';
    if (entries.isEmpty) {
      return Container(
        key: const Key('delivery-day-empty'),
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'No deliveries $when',
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Add a product or start a subscription',
                    style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              key: const Key('delivery-calendar-add'),
              onPressed: onAdd,
              style: FilledButton.styleFrom(
                minimumSize: const Size(64, 36),
                padding: const EdgeInsets.symmetric(horizontal: 18),
              ),
              child: const Text('ADD'),
            ),
          ],
        ),
      );
    }
    return Column(
      key: const Key('delivery-day-items'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 6),
          child: Text(
            'Deliveries $when',
            style: theme.textTheme.labelLarge?.copyWith(color: Colors.grey.shade700),
          ),
        ),
        for (final (subscription, status) in entries)
          InkWell(
            key: Key('delivery-item-${subscription.id}'),
            borderRadius: BorderRadius.circular(12),
            onTap: onManage,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Image.asset(
                        'assets/images/products/${subscription.productId}.jpg',
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          color: theme.colorScheme.primaryContainer,
                          child: Icon(Icons.local_drink, color: theme.colorScheme.primary, size: 20),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subscription.productName ?? 'Subscription item',
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Qty ${subscription.quantity} · ${subscription.schedule.label()}',
                          style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey.shade600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _DeliveryStatusPill(status: status),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _DeliveryStatusPill extends StatelessWidget {
  const _DeliveryStatusPill({required this.status});

  final DayDelivery status;

  @override
  Widget build(BuildContext context) {
    final color = _deliveryColor(status, Theme.of(context));
    final label = switch (status) {
      DayDelivery.scheduled => 'Scheduled',
      DayDelivery.paused => 'Paused',
      DayDelivery.skipped => 'Skipped',
      DayDelivery.none => '',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// First 4 real categories, mirroring the mockup's fixed 4-across grid —
/// "View All" opens the full catalog with "All" selected; a tile opens it
/// with that category selected.
class _CategoriesSection extends StatelessWidget {
  const _CategoriesSection({
    required this.categories,
    required this.onViewAll,
    required this.onCategoryTap,
  });

  final List<Category> categories;
  final VoidCallback onViewAll;
  final ValueChanged<Category> onCategoryTap;

  @override
  Widget build(BuildContext context) {
    final shown = categories.take(4).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Categories',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              TextButton(
                key: const Key('categories-view-all'),
                onPressed: onViewAll,
                child: const Text('View All'),
              ),
            ],
          ),
          if (shown.isNotEmpty)
            Row(
              children: [
                for (final category in shown)
                  _CategoryTile(category: category, onTap: () => onCategoryTap(category)),
              ],
            ),
        ],
      ),
    );
  }
}

/// Mirrors `CatalogScreen`'s own icon-name → [IconData] mapping — kept as a
/// separate copy rather than a shared export since the two live in
/// different features and this is the full extent of the duplication.
IconData _categoryIcon(String? iconName) => switch (iconName) {
      'milk' => Icons.local_drink,
      'curd' => Icons.icecream_outlined,
      'paneer' => Icons.layers,
      'ghee' => Icons.opacity,
      'veggies' => Icons.eco,
      _ => Icons.storefront,
    };

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category, required this.onTap});

  final Category category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Expanded(
      child: InkWell(
        key: Key('category-tile-${category.id}'),
        borderRadius: BorderRadius.circular(40),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: primary.withValues(alpha: 0.1),
                child: Icon(_categoryIcon(category.iconName), color: primary),
              ),
              const SizedBox(height: 6),
              Text(
                category.name,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Real product data (whatever's currently loaded for the default
/// category) presented as "Bestsellers" — this backend has no dedicated
/// bestseller/merchandising concept of its own, so this is a reasonable
/// stand-in rather than a fabricated one, in the same spirit as
/// the other documented gaps on this screen.
class _BestsellersSection extends StatelessWidget {
  const _BestsellersSection({required this.products});

  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) return const SizedBox.shrink();
    return _ProductRail(
      title: 'Bestsellers',
      badgeLabel: 'Most Loved',
      products: products.take(6).toList(),
      keyPrefix: 'bestseller',
    );
  }
}

/// The one real category whose name/icon identifies it as milk — shown as
/// its own curated rail below Bestsellers, the same "pick a category and
/// front it" idea as Bestsellers itself, just narrowed to a single
/// category instead of whatever's currently loaded. Renders nothing if no
/// category matches (e.g. this deployment's catalog has no milk category
/// at all) rather than showing an empty/misleading section.
class _PureMilkSection extends StatelessWidget {
  const _PureMilkSection({required this.categories});

  final List<Category> categories;

  @override
  Widget build(BuildContext context) {
    Category? milk;
    for (final category in categories) {
      if (category.iconName == 'milk' || category.name.toLowerCase().contains('milk')) {
        milk = category;
        break;
      }
    }
    if (milk == null) return const SizedBox.shrink();
    return _CategoryProductRail(
      key: ValueKey('pure-milk-rail-${milk.id}'),
      categoryId: milk.id,
      title: 'Pure Milk',
      badgeLabel: '100% Natural',
      keyPrefix: 'milk',
    );
  }
}

/// Fetches one category's products directly from [CatalogRepository] —
/// deliberately not routed through the shared [CatalogBloc] instance this
/// screen already has, since that bloc's `selectedCategoryId` drives the
/// Categories rail state elsewhere on this same screen; switching it just
/// to populate this rail would fight that. A plain one-shot repository
/// call, cached for this widget's lifetime, is simpler and matches how
/// this app already makes one-off calls outside a bloc (e.g.
/// AddressScreen's own PlacesRepository calls).
class _CategoryProductRail extends StatefulWidget {
  const _CategoryProductRail({
    super.key,
    required this.categoryId,
    required this.title,
    required this.badgeLabel,
    required this.keyPrefix,
  });

  final String categoryId;
  final String title;
  final String badgeLabel;
  final String keyPrefix;

  @override
  State<_CategoryProductRail> createState() => _CategoryProductRailState();
}

class _CategoryProductRailState extends State<_CategoryProductRail> {
  late Future<List<Product>> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<CatalogRepository>().getProducts(categoryId: widget.categoryId);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Product>>(
      future: _future,
      builder: (context, snapshot) {
        final products = snapshot.data ?? const <Product>[];
        if (products.isEmpty) return const SizedBox.shrink();
        return _ProductRail(
          title: widget.title,
          badgeLabel: widget.badgeLabel,
          products: products.take(6).toList(),
          keyPrefix: widget.keyPrefix,
        );
      },
    );
  }
}

/// Shared horizontal-scroll rail — title + badge pill above a row of
/// [_ProductCard]s. [ScrollConfiguration] opts into mouse/trackpad drag
/// (not just touch), matching this app's other horizontal strips
/// ([_DeliveryCalendar]'s date strip, the category rail) so scrolling
/// works the same way on a desktop/web build as it does on a phone.
class _ProductRail extends StatelessWidget {
  const _ProductRail({
    required this.title,
    required this.badgeLabel,
    required this.products,
    required this.keyPrefix,
  });

  final String title;
  final String badgeLabel;
  final List<Product> products;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 0, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                Chip(
                  label: Text(badgeLabel),
                  backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                  labelStyle: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            key: Key('$keyPrefix-rail'),
            height: 284,
            child: ScrollConfiguration(
              behavior: _DragScrollBehavior(),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(right: 16),
                itemCount: products.length,
                itemBuilder: (context, index) =>
                    _ProductCard(product: products[index], keyPrefix: keyPrefix),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DragScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
      };
}

class _ProductCard extends StatefulWidget {
  const _ProductCard({required this.product, required this.keyPrefix});

  final Product product;
  final String keyPrefix;

  @override
  State<_ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<_ProductCard> {
  /// "Daily Subscription" toggle. On = the customer has a live subscription
  /// for this product (HomeSubscriptionsCubit). Switching it on opens the
  /// product screen with Daily pre-selected (the real subscribe flow:
  /// start date, slot, wallet check); switching an on toggle off opens the
  /// Schedule tab to manage it rather than silently cancelling anything.
  Future<void> _onSubscriptionToggled(bool turnOn) async {
    final product = widget.product;
    if (!turnOn) {
      context.go('/subscriptions');
      return;
    }
    final cubit = context.read<HomeSubscriptionsCubit>();
    await context.push('/product/${product.id}?plan=daily', extra: product);
    // Back from the product screen — the subscription may now exist (it's
    // created at checkout, so this mostly matters after a completed order).
    await cubit.load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final product = widget.product;
    final subscribed = context.select<HomeSubscriptionsCubit, bool>(
      (cubit) => cubit.state.any((s) => s.productId == product.id),
    );
    // MA-37: same stock treatment as the catalog page — the card stays
    // tappable, but Add (and starting a subscription) waits for stock.
    final inStock = product.stockState == StockState.inStock;
    final stockLabel = switch (product.stockState) {
      StockState.inStock => null,
      StockState.outOfStock => 'Out of stock',
      StockState.availableFrom => product.availableFrom == null
          ? 'Available soon'
          : 'Available from ${DateFormat('d MMM').format(product.availableFrom!)}',
    };
    return Container(
      key: Key('${widget.keyPrefix}-card-${product.id}'),
      width: 200,
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 16, offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  height: 100,
                  width: double.infinity,
                  child: Opacity(
                    opacity: inStock ? 1 : 0.55,
                    child: product.imageUrl != null
                      ? Image.network(
                          product.imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => _imageFallback(theme),
                        )
                      : Image.asset(
                          'assets/images/products/${product.id}.jpg',
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => _imageFallback(theme),
                        ),
                  ),
                ),
              ),
              if (stockLabel != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
                    child: Container(
                      key: Key('${widget.keyPrefix}-stock-badge-${product.id}'),
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      color: Colors.black.withValues(alpha: 0.65),
                      child: Text(
                        stockLabel.toUpperCase(),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ),
                ),
              if (product.tag != null)
                Positioned(
                  top: 6,
                  left: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      product.tag!.toUpperCase(),
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            product.name,
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(product.description, style: theme.textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  '₹${product.price.toStringAsFixed(0)}',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              FilledButton(
                key: Key('${widget.keyPrefix}-add-${product.id}'),
                // MA-23: opens the same product-configuration screen
                // CatalogScreen's own Add button does — see that screen's
                // _ProductAction. Disabled while out of stock (MA-37).
                onPressed: inStock
                    ? () => context.push('/product/${product.id}', extra: product)
                    : null,
                style: FilledButton.styleFrom(minimumSize: const Size(64, 32), padding: const EdgeInsets.symmetric(horizontal: 12)),
                child: Text(
                  inStock
                      ? 'Add'
                      : product.stockState == StockState.outOfStock
                          ? 'Sold out'
                          : 'Soon',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
          if (product.subscriptionEligible) ...[
            const Divider(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Daily Subscription',
                    style: theme.textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Switch(
                  key: Key('${widget.keyPrefix}-subscription-toggle-${product.id}'),
                  value: subscribed,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  // Can't start a subscription to something out of stock;
                  // an existing one stays switchable (to manage it).
                  onChanged: inStock || subscribed ? _onSubscriptionToggled : null,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _imageFallback(ThemeData theme) => Container(
        color: theme.colorScheme.primaryContainer,
        child: Icon(Icons.image_outlined, color: theme.colorScheme.primary),
      );
}

/// Static bento-style deals grid — purely decorative, matching the mockup;
/// none of Combo Packs/Farm News/Quick Buy correspond to a real feature or
/// backend endpoint, so unlike every other section on this screen, nothing
/// here is wired to data (same "present per mockup" treatment as the
/// bottom nav's own non-Home items, just with no tap target at all rather
/// than a disabled one, since there's nowhere for a tap to go).
class _MorningFreshnessSection extends StatelessWidget {
  const _MorningFreshnessSection();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Morning Freshness', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Container(
                  height: 184,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Combo Packs',
                        style: theme.textTheme.labelLarge
                            ?.copyWith(fontWeight: FontWeight.bold, color: theme.colorScheme.secondary),
                      ),
                      const SizedBox(height: 4),
                      Text('Milk + Eggs at 15% off', style: theme.textTheme.bodySmall),
                      const Spacer(),
                      Icon(Icons.egg_outlined, color: theme.colorScheme.secondary, size: 32),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: [
                    _BentoTile(
                      title: 'Farm News',
                      subtitle: "Today's harvest story",
                      icon: Icons.article_outlined,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    _BentoTile(
                      title: 'Quick Buy',
                      subtitle: '1-Tap Orders',
                      icon: Icons.bolt,
                      color: theme.colorScheme.tertiary,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BentoTile extends StatelessWidget {
  const _BentoTile({required this.title, required this.subtitle, required this.icon, required this.color});

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 86,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: color)),
                Text(subtitle, style: const TextStyle(fontSize: 10)),
              ],
            ),
          ),
          Icon(icon, color: color, size: 20),
        ],
      ),
    );
  }
}

/// Matches the reference mockup's bottom nav bar. MA-125 wires **Wallet**
/// (FR-1, `context.go('/wallet')` — a top-level destination, not a push);
/// Schedule/Profile remain stubs with no screens or specs behind them yet,
/// same "present per mockup, not yet wired" treatment used elsewhere on
/// this screen.
class _HomeBottomNav extends StatelessWidget {
  const _HomeBottomNav();

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return BottomNavigationBar(
      currentIndex: 0,
      onTap: (index) {
        if (index == 1) context.go('/subscriptions');
        if (index == 2) context.go('/wallet');
        if (index == 3) context.go('/profile');
        // Home (0) is already the current tab, so tapping it is a no-op.
      },
      selectedItemColor: primary,
      unselectedItemColor: Colors.grey.shade400,
      items: const [
        BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
        BottomNavigationBarItem(icon: Icon(Icons.calendar_today_outlined), label: 'Schedule'),
        BottomNavigationBarItem(icon: Icon(Icons.account_balance_wallet_outlined), label: 'Wallet'),
        BottomNavigationBarItem(icon: Icon(Icons.person_outline), label: 'Profile'),
      ],
    );
  }
}
