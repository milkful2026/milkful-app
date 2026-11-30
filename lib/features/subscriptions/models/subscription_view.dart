import 'package:equatable/equatable.dart';

import 'schedule.dart';
import 'subscription_status.dart';

/// What a subscription means for one calendar day — see
/// [SubscriptionView.deliveryOn].
enum DayDelivery {
  /// Not a delivery day for this subscription (before its start date,
  /// stopped, or not on its schedule).
  none,

  /// A delivery is scheduled.
  scheduled,

  /// Would be a delivery day, but the subscription is paused over it.
  paused,

  /// Would be a delivery day, but the customer skipped it.
  skipped,
}

/// Mirrors subscription/src/domain/subscription_service.py's
/// `_detail_response`/`_create_response` shapes. `productName` is **not**
/// part of that response (Subscription Service only knows `productId`) —
/// it's resolved separately by `SubscriptionBloc` via `CatalogRepository`
/// and attached with [copyWithProductName], defaulting to [productId]
/// itself if that lookup fails (MA-133 §9 — a subscription still renders,
/// just without a friendly name, rather than blocking the whole list).
class SubscriptionView extends Equatable {
  const SubscriptionView({
    required this.id,
    required this.productId,
    required this.quantity,
    required this.schedule,
    required this.status,
    this.productName,
    this.nextDeliveryDate,
    this.pauseFrom,
    this.pauseUntil,
    this.startDate,
    this.skippedDates = const [],
  });

  final String id;
  final String productId;
  final String? productName;
  final int quantity;
  final Schedule schedule;
  final SubscriptionStatus status;
  final DateTime? nextDeliveryDate;
  final DateTime? pauseFrom;
  final DateTime? pauseUntil;

  /// First day this subscription can deliver on. Nullable only because
  /// older/fake payloads may omit it; treated as "no lower bound".
  final DateTime? startDate;

  /// Days the customer skipped (date-only).
  final List<DateTime> skippedDates;

  /// FR-3's `vacationModeOn` aggregate: `true` for a subscription that is
  /// `PAUSED` with no end date — indistinguishable, by design of the
  /// current backend data model, from one paused open-ended via its own
  /// detail sheet (MA-133 §11 Risk).
  bool get isPausedIndefinitely => status == SubscriptionStatus.paused && pauseUntil == null;

  /// Mirrors Subscription Service's `is_due` (subscription_service.py) for
  /// a single calendar [day], but keeps paused/skipped days distinct from
  /// non-delivery days so a calendar can show them. Ignores the cut-off
  /// and already-materialised orders — this is the schedule, not a promise
  /// that an order exists yet.
  DayDelivery deliveryOn(DateTime day) {
    final date = _dateOnly(day);
    final start = startDate == null ? null : _dateOnly(startDate!);
    if (status == SubscriptionStatus.stopped) return DayDelivery.none;
    if (start != null && date.isBefore(start)) return DayDelivery.none;
    if (!_onSchedule(date, start)) return DayDelivery.none;
    if (_inPauseWindow(date)) return DayDelivery.paused;
    if (skippedDates.any((d) => _dateOnly(d) == date)) return DayDelivery.skipped;
    return DayDelivery.scheduled;
  }

  bool _onSchedule(DateTime date, DateTime? start) {
    switch (schedule.type) {
      case ScheduleType.daily:
        return true;
      case ScheduleType.alternateDays:
        // Parity is anchored on the start date, same as the backend. UTC
        // arithmetic so a DST shift can't turn 2 days into 1.99.
        if (start == null) return true;
        final days = DateTime.utc(date.year, date.month, date.day)
            .difference(DateTime.utc(start.year, start.month, start.day))
            .inDays;
        return days % 2 == 0;
      case ScheduleType.weekly:
      case ScheduleType.customDays:
        return (schedule.daysOfWeek ?? const []).contains(date.weekday);
    }
  }

  bool _inPauseWindow(DateTime date) {
    final from = pauseFrom == null ? null : _dateOnly(pauseFrom!);
    final until = pauseUntil == null ? null : _dateOnly(pauseUntil!);
    if (from == null) {
      // PAUSED with no window recorded: treat as paused from now on.
      return status == SubscriptionStatus.paused;
    }
    if (date.isBefore(from)) return false;
    return until == null || !date.isAfter(until);
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  factory SubscriptionView.fromJson(Map<String, dynamic> json) => SubscriptionView(
    id: json['subscriptionId'] as String,
    productId: json['productId'] as String,
    quantity: json['quantity'] as int,
    schedule: Schedule.fromJson(json['schedule'] as Map<String, dynamic>),
    status: SubscriptionStatus.fromWire(json['status'] as String),
    nextDeliveryDate: json['nextDeliveryDate'] == null
        ? null
        : DateTime.parse(json['nextDeliveryDate'] as String),
    pauseFrom: json['pauseFrom'] == null ? null : DateTime.parse(json['pauseFrom'] as String),
    pauseUntil: json['pauseUntil'] == null ? null : DateTime.parse(json['pauseUntil'] as String),
    startDate: json['startDate'] == null ? null : DateTime.parse(json['startDate'] as String),
    skippedDates: [
      for (final d in (json['skippedDates'] as List?) ?? const []) DateTime.parse(d as String),
    ],
  );

  SubscriptionView copyWithProductName(String productName) => SubscriptionView(
    id: id,
    productId: productId,
    productName: productName,
    quantity: quantity,
    schedule: schedule,
    status: status,
    nextDeliveryDate: nextDeliveryDate,
    pauseFrom: pauseFrom,
    pauseUntil: pauseUntil,
    startDate: startDate,
    skippedDates: skippedDates,
  );

  @override
  List<Object?> get props => [
    id,
    productId,
    productName,
    quantity,
    schedule,
    status,
    nextDeliveryDate,
    pauseFrom,
    pauseUntil,
    startDate,
    skippedDates,
  ];
}
