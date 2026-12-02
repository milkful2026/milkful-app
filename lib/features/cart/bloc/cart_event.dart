import 'package:equatable/equatable.dart';

sealed class CartEvent extends Equatable {
  const CartEvent();

  @override
  List<Object?> get props => [];
}

class CartStarted extends CartEvent {
  const CartStarted();
}

/// Dispatched by [CartScreen]'s own debounce `Timer` (MA-123 FR-4, same
/// screen-owns-the-`Timer` pattern as `catalog_page.dart`'s search field) —
/// not fired on every stepper tap directly.
/// A write to `PUT /cart`. All of them run through one sequential queue in
/// [CartBloc] so each starts from the cart the previous one left behind.
sealed class CartWriteEvent extends CartEvent {
  const CartWriteEvent();
}

class QuantityWriteRequested extends CartWriteEvent {
  const QuantityWriteRequested({required this.lineItemId, required this.quantity});

  final String lineItemId;
  final int quantity;

  @override
  List<Object?> get props => [lineItemId, quantity];
}

/// Sent by [CartScreen] the moment a stepper tap starts its debounce wait,
/// before the matching [QuantityWriteRequested]. Confirm Order stays
/// disabled until that write has been sent (MA-137 FR-7: "no quantity
/// update in flight" includes one still waiting to go out).
class QuantityEditStarted extends CartEvent {
  const QuantityEditStarted({required this.lineItemId});

  final String lineItemId;

  @override
  List<Object?> get props => [lineItemId];
}

/// Sets [CartState.pendingRemovalId] so the screen can show the
/// confirmation dialog (MA-123 FR-5) — does not itself remove anything.
class ItemRemoveRequested extends CartEvent {
  const ItemRemoveRequested({required this.lineItemId});

  final String lineItemId;

  @override
  List<Object?> get props => [lineItemId];
}

class ItemRemoveCancelled extends CartEvent {
  const ItemRemoveCancelled();
}

class ItemRemoveConfirmed extends CartWriteEvent {
  const ItemRemoveConfirmed({required this.lineItemId});

  final String lineItemId;

  @override
  List<Object?> get props => [lineItemId];
}

/// MA-137 FR-2/FR-5 — re-fetch the cart (and wallet balance) after coming
/// back from Catalog or Wallet, keeping the current list on screen rather
/// than flashing the loading skeleton.
class CartRefreshRequested extends CartEvent {
  const CartRefreshRequested();
}

/// MA-137 FR-7 — the Confirm Order button.
class CheckoutRequested extends CartEvent {
  const CheckoutRequested();
}

/// The screen has shown [CartState.checkoutFailure]; clear it so it's
/// shown exactly once.
class CheckoutFeedbackConsumed extends CartEvent {
  const CheckoutFeedbackConsumed();
}
