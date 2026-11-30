import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../auth/data/profile_repository.dart';
import '../../auth/models/user_profile.dart';
import '../../onboarding/data/registration_repository.dart';
import '../data/delivery_preferences_repository.dart';

enum AccountStatus { loading, loaded, error }

class AccountPreferencesState extends Equatable {
  const AccountPreferencesState({
    this.status = AccountStatus.loading,
    this.profile,
    this.slot,
    this.preferences = const DeliveryPreferences(),
    this.photoBusy = false,
  });

  final AccountStatus status;
  final UserProfile? profile;
  final DeliverySlot? slot;
  final DeliveryPreferences preferences;

  /// A door photo is being picked/saved.
  final bool photoBusy;

  AccountPreferencesState copyWith({
    AccountStatus? status,
    UserProfile? profile,
    DeliverySlot? slot,
    DeliveryPreferences? preferences,
    bool? photoBusy,
  }) =>
      AccountPreferencesState(
        status: status ?? this.status,
        profile: profile ?? this.profile,
        slot: slot ?? this.slot,
        preferences: preferences ?? this.preferences,
        photoBusy: photoBusy ?? this.photoBusy,
      );

  @override
  List<Object?> get props => [status, profile, slot, preferences, photoBusy];
}

class AccountPreferencesCubit extends Cubit<AccountPreferencesState> {
  AccountPreferencesCubit({
    required this._profiles,
    required this._registration,
    required this._preferences,
    required this._photos,
  }) : super(const AccountPreferencesState());

  final ProfileRepository _profiles;
  final RegistrationRepository _registration;
  final DeliveryPreferencesRepository _preferences;
  final DoorPhotoStore _photos;

  String? get _userId => state.profile?.userId;

  Future<void> load() async {
    emit(state.copyWith(status: AccountStatus.loading));
    try {
      final profile = await _profiles.getMe();
      final preferences = await _preferences.load(profile.userId);
      if (isClosed) return;
      emit(state.copyWith(status: AccountStatus.loaded, profile: profile, preferences: preferences));
      final zoneId = profile.defaultAddressZoneId;
      if (zoneId != null) {
        try {
          final slot = (await _registration.getDeliverySlots(zoneId)).defaultSlot;
          if (!isClosed && slot != null) emit(state.copyWith(slot: slot));
        } catch (_) {
          // The row falls back to the default morning window.
        }
      }
    } catch (_) {
      if (!isClosed) emit(state.copyWith(status: AccountStatus.error));
    }
  }

  Future<void> setCallBeforeDelivery(bool value) =>
      _update(state.preferences.copyWith(callBeforeDelivery: value));

  Future<void> setRingBell(bool value) => _update(state.preferences.copyWith(ringBell: value));

  Future<void> setInstructions(String value) =>
      _update(state.preferences.copyWith(instructions: value.trim()));

  /// Returns false if picking/saving failed (the screen shows a message).
  Future<bool> pickDoorPhoto(DoorPhotoSource source) async {
    final userId = _userId;
    if (userId == null) return false;
    emit(state.copyWith(photoBusy: true));
    try {
      final path = await _photos.pick(userId, source);
      if (path == null) {
        emit(state.copyWith(photoBusy: false));
        return true;
      }
      final previous = state.preferences.doorPhotoPath;
      await _update(state.preferences.copyWith(doorPhotoPath: path), photoBusy: false);
      if (previous != null && previous != path) await _photos.delete(previous);
      return true;
    } catch (_) {
      if (!isClosed) emit(state.copyWith(photoBusy: false));
      return false;
    }
  }

  Future<void> removeDoorPhoto() async {
    final previous = state.preferences.doorPhotoPath;
    if (previous == null) return;
    await _update(state.preferences.copyWith(clearDoorPhoto: true));
    try {
      await _photos.delete(previous);
    } catch (_) {
      // Orphaned file — harmless.
    }
  }

  Future<void> _update(DeliveryPreferences next, {bool? photoBusy}) async {
    final userId = _userId;
    if (userId == null || isClosed) return;
    emit(state.copyWith(preferences: next, photoBusy: photoBusy));
    await _preferences.save(userId, next);
  }
}
