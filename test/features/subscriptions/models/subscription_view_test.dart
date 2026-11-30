import 'package:flutter_test/flutter_test.dart';
import 'package:milkful_app/features/onboarding/data/registration_repository.dart';
import 'package:milkful_app/features/subscriptions/models/schedule.dart';
import 'package:milkful_app/features/subscriptions/models/subscription_status.dart';
import 'package:milkful_app/features/subscriptions/models/subscription_view.dart';

SubscriptionView _sub({
  Schedule schedule = const Schedule(type: ScheduleType.daily),
  SubscriptionStatus status = SubscriptionStatus.active,
  DateTime? startDate,
  DateTime? pauseFrom,
  DateTime? pauseUntil,
  List<DateTime> skippedDates = const [],
}) =>
    SubscriptionView(
      id: 'sub-1',
      productId: 'cow-milk',
      quantity: 1,
      schedule: schedule,
      status: status,
      startDate: startDate ?? DateTime(2026, 12, 1),
      pauseFrom: pauseFrom,
      pauseUntil: pauseUntil,
      skippedDates: skippedDates,
    );

void main() {
  group('SubscriptionView.deliveryOn — mirrors Subscription Service is_due', () {
    test('daily delivers every day from the start date, not before', () {
      final s = _sub();
      expect(s.deliveryOn(DateTime(2026, 11, 30)), DayDelivery.none);
      expect(s.deliveryOn(DateTime(2026, 12, 1)), DayDelivery.scheduled);
      expect(s.deliveryOn(DateTime(2026, 12, 7, 18, 30)), DayDelivery.scheduled,
          reason: 'time of day is ignored');
    });

    test('alternate days is anchored on the start date', () {
      final s = _sub(schedule: const Schedule(type: ScheduleType.alternateDays));
      expect(s.deliveryOn(DateTime(2026, 12, 1)), DayDelivery.scheduled);
      expect(s.deliveryOn(DateTime(2026, 12, 2)), DayDelivery.none);
      expect(s.deliveryOn(DateTime(2026, 12, 3)), DayDelivery.scheduled);
      // Across a month boundary.
      expect(s.deliveryOn(DateTime(2026, 12, 31)), DayDelivery.scheduled);
      expect(s.deliveryOn(DateTime(2027, 1, 1)), DayDelivery.none);
    });

    test('custom days delivers only on the chosen ISO weekdays', () {
      // 1 Dec 2026 is a Tuesday.
      final s = _sub(schedule: const Schedule(type: ScheduleType.customDays, daysOfWeek: [2, 4]));
      expect(s.deliveryOn(DateTime(2026, 12, 1)), DayDelivery.scheduled); // Tue
      expect(s.deliveryOn(DateTime(2026, 12, 2)), DayDelivery.none); // Wed
      expect(s.deliveryOn(DateTime(2026, 12, 3)), DayDelivery.scheduled); // Thu
    });

    test('a skipped date is reported as skipped', () {
      final s = _sub(skippedDates: [DateTime(2026, 12, 2)]);
      expect(s.deliveryOn(DateTime(2026, 12, 2)), DayDelivery.skipped);
      expect(s.deliveryOn(DateTime(2026, 12, 3)), DayDelivery.scheduled);
    });

    test('days inside a pause window are paused; the window is inclusive', () {
      final s = _sub(
        status: SubscriptionStatus.paused,
        pauseFrom: DateTime(2026, 12, 3),
        pauseUntil: DateTime(2026, 12, 4),
      );
      expect(s.deliveryOn(DateTime(2026, 12, 2)), DayDelivery.scheduled);
      expect(s.deliveryOn(DateTime(2026, 12, 3)), DayDelivery.paused);
      expect(s.deliveryOn(DateTime(2026, 12, 4)), DayDelivery.paused);
      expect(s.deliveryOn(DateTime(2026, 12, 5)), DayDelivery.scheduled);
    });

    test('an open-ended pause covers every day from its start', () {
      final s = _sub(status: SubscriptionStatus.paused, pauseFrom: DateTime(2026, 12, 3));
      expect(s.deliveryOn(DateTime(2026, 12, 2)), DayDelivery.scheduled);
      expect(s.deliveryOn(DateTime(2027, 3, 1)), DayDelivery.paused);
    });

    test('a pause only applies on schedule days (off-days stay none)', () {
      final s = _sub(
        schedule: const Schedule(type: ScheduleType.customDays, daysOfWeek: [2]),
        status: SubscriptionStatus.paused,
        pauseFrom: DateTime(2026, 12, 1),
      );
      expect(s.deliveryOn(DateTime(2026, 12, 2)), DayDelivery.none);
      expect(s.deliveryOn(DateTime(2026, 12, 8)), DayDelivery.paused);
    });

    test('a stopped subscription never delivers', () {
      final s = _sub(status: SubscriptionStatus.stopped);
      expect(s.deliveryOn(DateTime(2026, 12, 2)), DayDelivery.none);
    });

    test('fromJson reads startDate and skippedDates', () {
      final s = SubscriptionView.fromJson({
        'subscriptionId': 'sub-9',
        'productId': 'cow-milk',
        'quantity': 2,
        'schedule': {'type': 'DAILY'},
        'status': 'ACTIVE',
        'startDate': '2026-12-02',
        'skippedDates': ['2026-12-04'],
      });
      expect(s.startDate, DateTime(2026, 12, 2));
      expect(s.skippedDates, [DateTime(2026, 12, 4)]);
      expect(s.deliveryOn(DateTime(2026, 12, 1)), DayDelivery.none);
      expect(s.deliveryOn(DateTime(2026, 12, 4)), DayDelivery.skipped);
    });

    test('fromJson tolerates payloads without startDate/skippedDates', () {
      final s = SubscriptionView.fromJson({
        'subscriptionId': 'sub-9',
        'productId': 'cow-milk',
        'quantity': 1,
        'schedule': {'type': 'DAILY'},
        'status': 'ACTIVE',
      });
      expect(s.startDate, isNull);
      expect(s.skippedDates, isEmpty);
      expect(s.deliveryOn(DateTime(2000, 1, 1)), DayDelivery.scheduled);
    });
  });

  group('DeliverySlot default — morning only', () {
    test('prefers the morning slot even when evening is listed first', () {
      const slots = [
        DeliverySlot(id: 'evening-6-8', label: 'Evening 6-8 PM'),
        DeliverySlot(id: 'morning-6-8', label: 'Morning 6-8 AM'),
      ];
      expect(slots.defaultSlotId, 'morning-6-8');
    });

    test('skips an unavailable morning slot, falling back to the first available', () {
      const slots = [
        DeliverySlot(id: 'evening-6-8', label: 'Evening 6-8 PM'),
        DeliverySlot(id: 'morning-6-8', label: 'Morning 6-8 AM', available: false),
      ];
      expect(slots.defaultSlotId, 'evening-6-8');
    });

    test('is null when nothing is available', () {
      expect(const <DeliverySlot>[].defaultSlotId, isNull);
    });

    test('timeWindow drops the "Morning" prefix', () {
      expect(const DeliverySlot(id: 'morning-6-8', label: 'Morning 6-8 AM').timeWindow, '6-8 AM');
      expect(const DeliverySlot(id: 'x', label: 'Evening 6-8 PM').timeWindow, 'Evening 6-8 PM');
    });
  });
}
