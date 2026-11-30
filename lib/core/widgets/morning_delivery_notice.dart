import 'package:flutter/material.dart';

import '../../features/onboarding/data/registration_repository.dart';

/// Read-only "Morning delivery · 6-8 AM" row. Freshoza delivers in the
/// morning slot only, so the subscribe flows (cart MA-120 FR-6, custom
/// schedule MA-133 FR-7) no longer offer a slot choice — the slot is picked
/// automatically ([DeliverySlotListX.defaultSlot]) and just shown here.
class MorningDeliveryNotice extends StatelessWidget {
  const MorningDeliveryNotice({required this.slot, required this.keyPrefix, super.key});

  final DeliverySlot slot;

  /// Keeps each call site's widget key distinct (`product-config-slot-*`
  /// vs `custom-schedule-slot-*`).
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      key: Key('$keyPrefix-${slot.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.wb_sunny_outlined, color: theme.colorScheme.primary, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Morning delivery',
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  slot.isMorning ? slot.timeWindow : slot.label,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
