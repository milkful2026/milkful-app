import 'package:flutter_bloc/flutter_bloc.dart';

import '../../cart/data/cart_repository.dart';

/// Number of lines in the cart, for Home's floating "Cart · N items" bar.
/// A failed fetch keeps the last known count.
class CartCountCubit extends Cubit<int> {
  CartCountCubit({required this._repository}) : super(0);

  final CartRepository _repository;

  Future<void> load() async {
    try {
      final cart = await _repository.getCart();
      if (!isClosed) emit(cart.items.length);
    } catch (_) {
      // Keep the last count.
    }
  }
}
