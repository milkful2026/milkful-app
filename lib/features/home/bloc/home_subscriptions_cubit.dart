import 'package:flutter_bloc/flutter_bloc.dart';

import '../../catalog/data/catalog_repository.dart';
import '../../subscriptions/data/subscription_repository.dart';
import '../../subscriptions/models/subscription_status.dart';
import '../../subscriptions/models/subscription_view.dart';

/// The customer's live (active or paused) subscriptions, for Home: each
/// product card's "Daily Subscription" toggle and the delivery calendar.
/// Stopped subscriptions are dropped. Product names are resolved through
/// [CatalogRepository] (Subscription Service only knows product ids), with a
/// per-instance cache; a failed name lookup just leaves the name null.
/// A failed list leaves the previous state (initially empty) rather than
/// surfacing an error on Home.
class HomeSubscriptionsCubit extends Cubit<List<SubscriptionView>> {
  HomeSubscriptionsCubit({required this._repository, this._catalogRepository})
      : super(const []);

  final SubscriptionRepository _repository;
  final CatalogRepository? _catalogRepository;
  final Map<String, String> _names = {};

  Set<String> get subscribedProductIds => {for (final s in state) s.productId};

  Future<void> load() async {
    try {
      final live = [
        for (final s in await _repository.list())
          if (s.status != SubscriptionStatus.stopped) s,
      ];
      if (isClosed) return;
      emit([for (final s in live) _withName(s)]);

      final catalog = _catalogRepository;
      final missing = {
        for (final s in live)
          if (s.productName == null && !_names.containsKey(s.productId)) s.productId,
      };
      if (catalog == null || missing.isEmpty) return;
      await Future.wait(missing.map((id) async {
        try {
          _names[id] = (await catalog.getProduct(id)).name;
        } catch (_) {
          // Name stays unresolved; the calendar shows a generic label.
        }
      }));
      if (isClosed) return;
      emit([for (final s in state) _withName(s)]);
    } catch (_) {
      // Keep whatever we had — see class doc.
    }
  }

  SubscriptionView _withName(SubscriptionView s) {
    final name = _names[s.productId];
    return s.productName == null && name != null ? s.copyWithProductName(name) : s;
  }
}
