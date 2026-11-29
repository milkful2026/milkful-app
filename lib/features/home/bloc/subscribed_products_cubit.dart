import 'package:flutter_bloc/flutter_bloc.dart';

import '../../subscriptions/data/subscription_repository.dart';
import '../../subscriptions/models/subscription_status.dart';

/// Product ids the customer currently has a live (active or paused)
/// subscription for — drives Home's per-card "Daily Subscription" toggle.
/// Stopped subscriptions don't count. A failed lookup leaves the set empty
/// (every toggle off) rather than surfacing an error on Home.
class SubscribedProductsCubit extends Cubit<Set<String>> {
  SubscribedProductsCubit({required this._repository}) : super(const {});

  final SubscriptionRepository _repository;

  Future<void> load() async {
    try {
      final subscriptions = await _repository.list();
      if (isClosed) return;
      emit({
        for (final s in subscriptions)
          if (s.status != SubscriptionStatus.stopped) s.productId,
      });
    } catch (_) {
      // Keep whatever we had — see class doc.
    }
  }
}
