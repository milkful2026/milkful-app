import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../models/user_profile.dart';

/// What the customer typed for an address, plus its map point.
class AddressInput {
  const AddressInput({
    required this.lines,
    required this.city,
    required this.state,
    required this.pincode,
    required this.lat,
    required this.lng,
    this.landmark,
  });

  final List<String> lines;
  final String? landmark;
  final String city;
  final String state;
  final String pincode;
  final double lat;
  final double lng;

  Map<String, dynamic> toJson() => {
    'lines': lines,
    'landmark': landmark,
    'city': city,
    'state': state,
    'pincode': pincode,
    'lat': lat,
    'lng': lng,
  };
}

/// Separate from RegistrationRepository even though both call User
/// Service — AuthBloc needs this immediately after both login and
/// registration (MA-21 FR-4), so it belongs alongside auth, not pulled in
/// through the registration wizard feature.
///
/// The edit methods each return the updated profile. The backend keeps a
/// snapshot of the old values for every change (admins see it as Profile
/// History). The mobile number can't be changed.
abstract class ProfileRepository {
  Future<UserProfile> getMe();

  /// Sets name and email; a null/empty email clears it.
  Future<UserProfile> updateProfile({required String name, String? email});

  Future<UserProfile> addAddress(
    AddressInput address, {
    bool makeDefault = false,
  });

  Future<UserProfile> updateAddress(String addressId, AddressInput address);

  /// Throws ApiException CANNOT_DELETE_DEFAULT_ADDRESS for the default.
  Future<UserProfile> deleteAddress(String addressId);

  Future<UserProfile> setDefaultAddress(String addressId);
}

class DioProfileRepository implements ProfileRepository {
  DioProfileRepository(this._client);

  final ApiClient _client;

  String get _me => '${AppConfig.userBaseUrl}/users/me';

  @override
  Future<UserProfile> getMe() async {
    final data = await _client.request('GET', _me);
    return UserProfile.fromJson(data);
  }

  @override
  Future<UserProfile> updateProfile({
    required String name,
    String? email,
  }) async {
    final trimmed = email?.trim();
    final data = await _client.request(
      'PATCH',
      _me,
      body: {
        'name': name,
        'email': (trimmed == null || trimmed.isEmpty) ? null : trimmed,
      },
    );
    return UserProfile.fromJson(data);
  }

  @override
  Future<UserProfile> addAddress(
    AddressInput address, {
    bool makeDefault = false,
  }) async {
    final data = await _client.request(
      'POST',
      '$_me/addresses',
      body: {...address.toJson(), 'makeDefault': makeDefault},
    );
    return UserProfile.fromJson(data);
  }

  @override
  Future<UserProfile> updateAddress(
    String addressId,
    AddressInput address,
  ) async {
    final data = await _client.request(
      'PATCH',
      '$_me/addresses/$addressId',
      body: address.toJson(),
    );
    return UserProfile.fromJson(data);
  }

  @override
  Future<UserProfile> deleteAddress(String addressId) async {
    final data = await _client.request('DELETE', '$_me/addresses/$addressId');
    return UserProfile.fromJson(data);
  }

  @override
  Future<UserProfile> setDefaultAddress(String addressId) async {
    final data = await _client.request(
      'POST',
      '$_me/addresses/$addressId/default',
    );
    return UserProfile.fromJson(data);
  }
}
