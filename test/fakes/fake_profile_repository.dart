import 'package:milkful_app/features/auth/data/profile_repository.dart';
import 'package:milkful_app/features/auth/models/delivery_address.dart';
import 'package:milkful_app/features/auth/models/user_profile.dart';

/// Keeps an in-memory profile and applies edits to it, like the backend
/// does, so screens see their own changes. Set [editException] to make the
/// next edit fail.
class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository({this.profile, this.getMeException});

  UserProfile? profile;
  Object? getMeException;
  Object? editException;

  int getMeCallCount = 0;
  final List<String> calls = [];
  int _nextId = 100;

  static const _defaultProfile = UserProfile(
    userId: 'user-1',
    name: 'Priya Sharma',
    mobile: '+919876543210',
    accountType: 'B2C',
    defaultAddressId: 'addr-1',
  );

  UserProfile get _current => profile ?? _defaultProfile;

  @override
  Future<UserProfile> getMe() async {
    getMeCallCount++;
    if (getMeException != null) throw getMeException!;
    return _current;
  }

  UserProfile _save({
    String? name,
    String? email,
    bool emailSet = false,
    List<DeliveryAddress>? addresses,
  }) {
    final p = _current;
    final list = addresses ?? p.addresses;
    final defaults = list.where((a) => a.isDefault);
    final def = defaults.isEmpty ? null : defaults.first;
    final ordered = [
      ...list.where((a) => a.isDefault),
      ...list.where((a) => !a.isDefault),
    ];
    profile = UserProfile(
      userId: p.userId,
      name: name ?? p.name,
      mobile: p.mobile,
      accountType: p.accountType,
      defaultAddressId: def?.id ?? '',
      defaultAddress: def,
      email: emailSet ? email : p.email,
      addresses: ordered,
    );
    return profile!;
  }

  void _maybeFail() {
    if (editException != null) {
      final e = editException!;
      editException = null;
      throw e;
    }
  }

  DeliveryAddress _toAddress(String id, AddressInput a, bool isDefault) =>
      DeliveryAddress(
        id: id,
        lines: a.lines,
        landmark: a.landmark,
        city: a.city,
        state: a.state,
        pincode: a.pincode,
        lat: a.lat,
        lng: a.lng,
        isDefault: isDefault,
      );

  @override
  Future<UserProfile> updateProfile({
    required String name,
    String? email,
  }) async {
    calls.add('updateProfile:$name:${email ?? ''}');
    _maybeFail();
    final trimmed = email?.trim();
    return _save(
      name: name,
      email: (trimmed == null || trimmed.isEmpty) ? null : trimmed,
      emailSet: true,
    );
  }

  @override
  Future<UserProfile> addAddress(
    AddressInput address, {
    bool makeDefault = false,
  }) async {
    calls.add('addAddress:${address.pincode}:$makeDefault');
    _maybeFail();
    final current = _current.addresses;
    final becomesDefault = makeDefault || current.isEmpty;
    final updated = [
      for (final a in current) becomesDefault ? _copy(a, isDefault: false) : a,
      _toAddress('addr-${_nextId++}', address, becomesDefault),
    ];
    return _save(addresses: updated);
  }

  @override
  Future<UserProfile> updateAddress(
    String addressId,
    AddressInput address,
  ) async {
    calls.add('updateAddress:$addressId');
    _maybeFail();
    return _save(
      addresses: [
        for (final a in _current.addresses)
          a.id == addressId ? _toAddress(a.id, address, a.isDefault) : a,
      ],
    );
  }

  @override
  Future<UserProfile> deleteAddress(String addressId) async {
    calls.add('deleteAddress:$addressId');
    _maybeFail();
    return _save(
      addresses: _current.addresses.where((a) => a.id != addressId).toList(),
    );
  }

  @override
  Future<UserProfile> setDefaultAddress(String addressId) async {
    calls.add('setDefaultAddress:$addressId');
    _maybeFail();
    return _save(
      addresses: [
        for (final a in _current.addresses)
          _copy(a, isDefault: a.id == addressId),
      ],
    );
  }

  DeliveryAddress _copy(DeliveryAddress a, {required bool isDefault}) =>
      DeliveryAddress(
        id: a.id,
        lines: a.lines,
        landmark: a.landmark,
        city: a.city,
        state: a.state,
        pincode: a.pincode,
        lat: a.lat,
        lng: a.lng,
        isDefault: isDefault,
      );
}
