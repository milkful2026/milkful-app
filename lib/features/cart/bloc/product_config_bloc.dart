import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/id_generator.dart';
import '../../auth/data/profile_repository.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../catalog/models/product.dart';
import '../../onboarding/data/registration_repository.dart';
import '../data/cart_repository.dart';
import '../data/pricing_repository.dart';
import '../models/wallet_rules.dart';
import '../../wallet/data/wallet_balance_repository.dart';
import 'product_config_event.dart';
import 'product_config_state.dart';

/// MA-120's `ProductConfigBloc`. Mirrors `RegistrationBloc`'s shape (one
/// bloc owning a multi-step, single-screen flow) more than `CatalogBloc`'s
/// (list/filter) — but borrows `CatalogBloc`'s `restartable()` convention
/// for the quote-refetch-on-change handler (see [QuoteRequested] below).
class ProductConfigBloc extends Bloc<ProductConfigEvent, ProductConfigState> {
  ProductConfigBloc({
    required Product product,
    required this._catalogRepository,
    required this._pricingRepository,
    required this._cartRepository,
    required this._walletBalanceRepository,
    required this._profileRepository,
    required this._registrationRepository,
  }) : super(ProductConfigState.initial(product)) {
    on<ProductConfigStarted>(_onStarted);
    // restartable(): a second FrequencyChanged racing the first's wallet
    // check / slot fetch must not let the stale request's response land
    // after the current one's and overwrite it — same race class (and
    // same fix) as QuoteRequested below.
    on<FrequencyChanged>(_onFrequencyChanged, transformer: restartable());
    on<StartDateChanged>(_onStartDateChanged);
    on<QuantityChanged>(_onQuantityChanged);
    on<SlotSelected>(_onSlotSelected);
    on<AddToCartRequested>(_onAddToCartRequested);
    on<RetryRequested>(_onRetryRequested);
    // restartable(): a frequency change racing a quantity change (or two
    // rapid quantity changes) must only ever apply the latest quote result
    // — see the MA-120 PR #7 review finding this resolves. One shared
    // event type (rather than per-event-type restartable() registrations,
    // which only supersede same-type events) covers cross-type races too.
    on<QuoteRequested>(_onQuoteRequested, transformer: restartable());
  }

  final CatalogRepository _catalogRepository;
  final PricingRepository _pricingRepository;
  final CartRepository _cartRepository;
  final WalletBalanceRepository _walletBalanceRepository;
  final ProfileRepository _profileRepository;
  final RegistrationRepository _registrationRepository;

  /// MA-133 FR-6 — resolved alongside [_deliveryState] in
  /// [_resolveDeliveryState] (same `getMe()` call, no extra round-trip).
  /// `null` if the profile lookup fails or the customer's default address
  /// predates this field — the slot picker simply doesn't render then
  /// (see [_onStarted]), never falling back to
  /// `RegistrationBloc.state.draft.zoneId` (that source is `null` outside
  /// an active registration session — MA-25 Step 6's review-fixed gap).
  String? _zoneId;

  /// Resolved once in [_onStarted] (MA-23 impl plan §2.1/§4A) — `null` if
  /// the profile lookup fails or the customer has no default address; a
  /// `null` here makes every subsequent quote fail fast with
  /// [PricingRepository.deliveryStateUnknownErrorCode] rather than quoting
  /// against a guessed state.
  String? _deliveryState;

  Future<void> _onStarted(
    ProductConfigStarted event,
    Emitter<ProductConfigState> emit,
  ) async {
    emit(ProductConfigState.initial(event.product, frequency: event.initialFrequency));

    // Both run concurrently and are awaited here — the delivery state must
    // be settled (resolved or confirmed unresolvable) before the first
    // QuoteRequested fires below, otherwise whether that first quote sees
    // a real state or `null` would depend on unpredictable microtask
    // ordering rather than being deterministic.
    await Future.wait([
      _resolveDeliveryState(),
      _refreshStaleStock(event.product, emit),
    ]);

    add(const QuoteRequested());
    if (state.frequency.isSubscription) {
      // Opened straight onto a subscription plan (see
      // ProductConfigStarted.initialFrequency) — needs slots too, not just
      // the wallet check, or Add to Cart stays slot-gated.
      await Future.wait([_checkWalletBalance(emit), _fetchSlots(emit)]);
    }
  }

  /// MA-120 §9 — the `Product` from route `extra:` seeds the initial
  /// render only. A failure here is non-fatal: the screen simply keeps
  /// showing the seeded product rather than blocking.
  Future<void> _refreshStaleStock(
    Product seeded,
    Emitter<ProductConfigState> emit,
  ) async {
    try {
      final fresh = await _catalogRepository.getProduct(seeded.id);
      if (isClosed) return;
      emit(state.copyWith(product: fresh));
    } catch (_) {
      // Keep the seeded product — see comment above.
    }
  }

  Future<void> _resolveDeliveryState() async {
    try {
      final profile = await _profileRepository.getMe();
      _deliveryState = profile.defaultAddressState;
      _zoneId = profile.defaultAddressZoneId;
    } catch (_) {
      _deliveryState = null;
      _zoneId = null;
    }
  }

  /// MA-133 FR-6. No zone (lookup failed, or the customer's default
  /// address predates `defaultAddressZoneId`) → no slots fetched, no
  /// default selection — the chip row simply doesn't render and Subscribe
  /// Now stays disabled via [ProductConfigState.slotGateBlocks], the same
  /// fail-closed posture MA-133 §11 specifies for an empty response too.
  ///
  /// Awaited by `_onFrequencyChanged` and `_onRetryRequested`; a
  /// restartable() supersede can still mark [emit] done mid-flight — see
  /// [_checkWalletBalance]'s doc comment on why every emit below checks
  /// `emit.isDone` first.
  Future<void> _fetchSlots(Emitter<ProductConfigState> emit) async {
    final zoneId = _zoneId;
    if (zoneId == null) {
      if (emit.isDone) return;
      emit(
        state.copyWith(
          slotsStatus: SlotsStatus.notApplicable,
          slots: const [],
          clearSlotId: true,
        ),
      );
      return;
    }
    if (emit.isDone) return;
    emit(state.copyWith(slotsStatus: SlotsStatus.loading));
    try {
      final slots = await _registrationRepository.getDeliverySlots(zoneId);
      if (isClosed || emit.isDone) return;
      final firstAvailable = slots.firstAvailableId;
      emit(
        state.copyWith(
          slotsStatus: SlotsStatus.loaded,
          slots: slots,
          slotId: firstAvailable,
          clearSlotId: firstAvailable == null,
        ),
      );
    } catch (_) {
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          slotsStatus: SlotsStatus.failed,
          slots: const [],
          clearSlotId: true,
        ),
      );
    }
  }

  Future<void> _onSlotSelected(
    SlotSelected event,
    Emitter<ProductConfigState> emit,
  ) async {
    emit(state.copyWith(slotId: event.slotId));
  }

  Future<void> _onFrequencyChanged(
    FrequencyChanged event,
    Emitter<ProductConfigState> emit,
  ) async {
    emit(
      state.copyWith(
        frequency: event.frequency,
        clearStartDate: !event.frequency.isSubscription,
        walletCheckStatus: event.frequency.isSubscription
            ? WalletCheckStatus.loading
            : WalletCheckStatus.notApplicable,
        slotsStatus: event.frequency.isSubscription
            ? SlotsStatus.loading
            : SlotsStatus.notApplicable,
        slots: event.frequency.isSubscription ? state.slots : const [],
        clearSlotId: !event.frequency.isSubscription,
      ),
    );
    add(const QuoteRequested());
    if (event.frequency.isSubscription) {
      // Awaited, not unawaited: once this handler returns its [emit] is
      // done and every late result would be silently dropped (on a real
      // network the slot row then never renders and Add to Cart stays
      // disabled). restartable() still cancels a superseded run — its
      // emit goes done, so its stale results are dropped as intended.
      await Future.wait([_checkWalletBalance(emit), _fetchSlots(emit)]);
    }
  }

  Future<void> _onStartDateChanged(
    StartDateChanged event,
    Emitter<ProductConfigState> emit,
  ) async {
    emit(state.copyWith(startDate: event.date));
  }

  Future<void> _onQuantityChanged(
    QuantityChanged event,
    Emitter<ProductConfigState> emit,
  ) async {
    emit(state.copyWith(quantity: event.quantity));
    add(const QuoteRequested());
  }

  Future<void> _onQuoteRequested(
    QuoteRequested event,
    Emitter<ProductConfigState> emit,
  ) async {
    emit(state.copyWith(quoteStatus: QuoteStatus.loading));
    if (_deliveryState == null) {
      // A UI-flow correctness rule, not an HTTP-client concern — see
      // PricingRepository's own doc comment on why this check lives here
      // rather than in DioPricingRepository (or duplicated into every
      // implementation, including fakes).
      emit(
        state.copyWith(
          quoteStatus: QuoteStatus.failed,
          quoteErrorMessage: "We couldn't determine your delivery address yet — pull to retry.",
        ),
      );
      return;
    }
    try {
      final quote = await _pricingRepository.quote(
        productId: state.product.id,
        quantity: state.quantity,
        frequency: state.frequency,
        deliveryState: _deliveryState,
      );
      emit(state.copyWith(quoteStatus: QuoteStatus.loaded, quote: quote));
    } on ApiException catch (e) {
      emit(
        state.copyWith(
          quoteStatus: QuoteStatus.failed,
          quoteErrorMessage: e.message,
        ),
      );
    } catch (_) {
      emit(state.copyWith(quoteStatus: QuoteStatus.failed));
    }
  }

  /// Handles the screen's `RefreshIndicator` ("pull to retry"). Re-resolves
  /// [_deliveryState]/[_zoneId] — the thing every "pull to retry" message on
  /// this screen is actually asking to retry — and re-runs whatever depends
  /// on it, without resetting the customer's current
  /// frequency/quantity/start-date selection the way [ProductConfigStarted]
  /// would.
  Future<void> _onRetryRequested(
    RetryRequested event,
    Emitter<ProductConfigState> emit,
  ) async {
    await _resolveDeliveryState();
    add(const QuoteRequested());
    if (state.frequency.isSubscription) {
      // Awaited for the same reason as in _onFrequencyChanged.
      await Future.wait([_checkWalletBalance(emit), _fetchSlots(emit)]);
    }
  }

  /// Awaited by its three callers (`_onStarted`, `_onFrequencyChanged`,
  /// `_onRetryRequested`) — an un-awaited call would have its result
  /// dropped once the handler returns. A restartable() supersede can still
  /// mark [emit] done mid-flight, so every emit below checks `emit.isDone`
  /// first, per bloc's own guidance.
  Future<void> _checkWalletBalance(Emitter<ProductConfigState> emit) async {
    try {
      final balance = await _walletBalanceRepository.getBalance();
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          walletCheckStatus: balance >= kSubscriptionMinWalletBalanceRupees
              ? WalletCheckStatus.sufficient
              : WalletCheckStatus.insufficient,
          walletBalance: balance,
        ),
      );
    } on ApiException catch (e) {
      if (isClosed || emit.isDone) return;
      emit(
        state.copyWith(
          walletCheckStatus: WalletCheckStatus.failed,
          walletErrorMessage: e.message,
        ),
      );
    } catch (_) {
      if (isClosed || emit.isDone) return;
      emit(state.copyWith(walletCheckStatus: WalletCheckStatus.failed));
    }
  }

  Future<void> _onAddToCartRequested(
    AddToCartRequested event,
    Emitter<ProductConfigState> emit,
  ) async {
    if (!state.canConfirm) return;
    final key = state.addIdempotencyKey ?? newHexId();
    emit(state.copyWith(addStatus: AddStatus.loading, addIdempotencyKey: key));
    try {
      // MA-137 FR-3 (reverses MA-133 FR-6): a subscription goes into the
      // cart like any other line, carrying its start date and delivery
      // slot, and only becomes a real subscription at Confirm Order
      // (MA-136 checkout) — so it can be reviewed and paid for together
      // with one-time items.
      final isSubscription = state.frequency.isSubscription;
      await _cartRepository.addItem(
        productId: state.product.id,
        quantity: state.quantity,
        frequency: state.frequency,
        startDate: isSubscription ? (state.startDate ?? DateTime.now()) : state.startDate,
        // Guaranteed non-null for a subscription by canConfirm's
        // slotGateBlocks check above.
        slotId: isSubscription ? state.slotId : null,
        idempotencyKey: key,
      );
      emit(
        state.copyWith(
          addStatus: AddStatus.success,
          clearAddIdempotencyKey: true,
        ),
      );
    } on ApiException catch (e) {
      emit(
        state.copyWith(addStatus: AddStatus.failed, addErrorMessage: e.message),
      );
    } catch (_) {
      emit(state.copyWith(addStatus: AddStatus.failed));
    }
  }
}
