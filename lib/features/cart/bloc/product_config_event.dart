import 'package:equatable/equatable.dart';

import '../../catalog/models/product.dart';
import '../models/frequency.dart';

sealed class ProductConfigEvent extends Equatable {
  const ProductConfigEvent();

  @override
  List<Object?> get props => [];
}

/// Fired once on screen open. [product] is whatever the catalog card
/// passed via the route's `extra:` (seeds the initial render only — see
/// MA-120 §9); this event also kicks off the stale-stock re-fetch and,
/// for a subscription-eligible product, the wallet-balance read.
class ProductConfigStarted extends ProductConfigEvent {
  const ProductConfigStarted(this.product, {this.initialFrequency = Frequency.oneTime});

  final Product product;

  /// The plan pre-selected on open — e.g. [Frequency.daily] when reached
  /// from Home's "Daily Subscription" toggle.
  final Frequency initialFrequency;

  @override
  List<Object?> get props => [product, initialFrequency];
}

class FrequencyChanged extends ProductConfigEvent {
  const FrequencyChanged(this.frequency);

  final Frequency frequency;

  @override
  List<Object?> get props => [frequency];
}

class StartDateChanged extends ProductConfigEvent {
  const StartDateChanged(this.date);

  final DateTime date;

  @override
  List<Object?> get props => [date];
}

class QuantityChanged extends ProductConfigEvent {
  const QuantityChanged(this.quantity);

  final int quantity;

  @override
  List<Object?> get props => [quantity];
}

class AddToCartRequested extends ProductConfigEvent {
  const AddToCartRequested();
}

/// MA-133 FR-6. Fired when the customer picks a different slot chip than
/// the one auto-selected on load.
class SlotSelected extends ProductConfigEvent {
  const SlotSelected(this.slotId);

  final String slotId;

  @override
  List<Object?> get props => [slotId];
}

/// Internal — fired by the three selection-changing events above (after
/// each updates `state.selection`) rather than requested directly by the
/// screen. Funnels every quote-triggering change through one event type so
/// a single `restartable()` transformer (see product_config_bloc.dart)
/// covers frequency changes racing quantity changes, not just repeated
/// instances of the same event type the way CatalogBloc's per-event
/// `restartable()` registrations do.
class QuoteRequested extends ProductConfigEvent {
  const QuoteRequested();
}

/// Fired by the screen's `RefreshIndicator` (the "pull to retry" the
/// delivery-address/price/wallet error messages promise). Unlike
/// [ProductConfigStarted], this must not reset the customer's in-progress
/// selection (frequency/quantity/start date) — it only re-resolves the
/// delivery state/zone and re-runs whatever depends on it.
class RetryRequested extends ProductConfigEvent {
  const RetryRequested();
}
