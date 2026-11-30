import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../auth/data/profile_repository.dart';
import '../../auth/models/user_profile.dart';
import '../../onboarding/data/registration_repository.dart';
import '../../wallet/data/wallet_balance_repository.dart';

class HomeHeaderState extends Equatable {
  const HomeHeaderState({this.profile, this.slot, this.walletBalance});

  /// `GET /users/me` — the default delivery address lives here.
  final UserProfile? profile;

  /// The customer's delivery slot (always the morning one — see
  /// [DeliverySlotListX.defaultSlot]), resolved from the default address's
  /// zone. Null until loaded or when the zone has no slots.
  final DeliverySlot? slot;

  /// Wallet balance in rupees. Null when unknown (not loaded / failed).
  final int? walletBalance;

  HomeHeaderState copyWith({UserProfile? profile, DeliverySlot? slot, int? walletBalance}) =>
      HomeHeaderState(
        profile: profile ?? this.profile,
        slot: slot ?? this.slot,
        walletBalance: walletBalance ?? this.walletBalance,
      );

  @override
  List<Object?> get props => [profile, slot, walletBalance];
}

/// Feeds Home's top bar (delivery window, address, wallet balance) and the
/// delivery calendar's slot window. Each part loads independently and a
/// failure just leaves that part empty — the header never shows an error.
class HomeHeaderCubit extends Cubit<HomeHeaderState> {
  HomeHeaderCubit({
    required this._profiles,
    required this._wallet,
    required this._registration,
  }) : super(const HomeHeaderState());

  final ProfileRepository _profiles;
  final WalletBalanceRepository _wallet;
  final RegistrationRepository _registration;

  Future<void> load() => Future.wait([_loadProfileAndSlot(), refreshWallet()]);

  Future<void> refreshWallet() async {
    try {
      final balance = await _wallet.getBalance();
      if (!isClosed) emit(state.copyWith(walletBalance: balance));
    } catch (_) {
      // Leave the last known balance.
    }
  }

  Future<void> _loadProfileAndSlot() async {
    try {
      final profile = await _profiles.getMe();
      if (isClosed) return;
      emit(state.copyWith(profile: profile));
      final zoneId = profile.defaultAddressZoneId;
      if (zoneId == null) return;
      final slot = (await _registration.getDeliverySlots(zoneId)).defaultSlot;
      if (!isClosed && slot != null) emit(state.copyWith(slot: slot));
    } catch (_) {
      // Header falls back to the registration draft's city / default window.
    }
  }
}
