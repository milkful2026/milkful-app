import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../models/registration_draft.dart';

class DeliverySlot {
  const DeliverySlot({required this.id, required this.label, this.available = true});

  final String id;
  final String label;
  final bool available;

  // Shared by two endpoints with different contracts: User's own
  // GET /delivery/slots includes `available` per slot, but Inventory's
  // GET /v1/serviceability/check embeds slots without it (every slot it
  // returns is implicitly available — see that service's own
  // `result_to_dict`, which never serializes the field at all). Defaults
  // to true rather than requiring it, so the latter doesn't fail to parse.
  factory DeliverySlot.fromJson(Map<String, dynamic> json) => DeliverySlot(
        id: json['id'] as String,
        label: json['label'] as String,
        available: json['available'] as bool? ?? true,
      );
}

extension DeliverySlotListX on List<DeliverySlot> {
  /// The one slot every flow delivers in. Freshoza delivers mornings only,
  /// so this is the first available *morning* slot (matched on id or
  /// label, e.g. `morning-6-8` / "Morning 6-8 AM"); if the zone's slot list
  /// has no morning slot at all, it falls back to the first available slot
  /// rather than blocking the customer. `null` when nothing is available.
  /// Shared by every screen that auto-picks a slot once its list loads
  /// (`ProductConfigBloc`, `CustomScheduleSheet`, Home).
  DeliverySlot? get defaultSlot {
    DeliverySlot? firstAvailable;
    for (final slot in this) {
      if (!slot.available) continue;
      if (slot.isMorning) return slot;
      firstAvailable ??= slot;
    }
    return firstAvailable;
  }

  String? get defaultSlotId => defaultSlot?.id;
}

extension DeliverySlotX on DeliverySlot {
  bool get isMorning =>
      id.toLowerCase().contains('morning') || label.toLowerCase().contains('morning');

  /// "6-8 AM" from "Morning 6-8 AM" — the time window without the
  /// redundant "Morning" prefix, for UIs that already say "Morning
  /// delivery". Unchanged if the label doesn't start with it.
  String get timeWindow {
    final trimmed = label.replaceFirst(RegExp(r'^\s*morning\s*', caseSensitive: false), '');
    return trimmed.isEmpty ? label : trimmed;
  }
}

class ServiceabilityResult {
  const ServiceabilityResult({
    required this.serviceable,
    this.zoneId,
    this.zoneName,
    this.slots = const [],
    this.message,
  });

  final bool serviceable;
  final String? zoneId;
  final String? zoneName;
  final List<DeliverySlot> slots;
  final String? message;

  factory ServiceabilityResult.fromJson(Map<String, dynamic> json) => ServiceabilityResult(
        serviceable: json['serviceable'] as bool,
        zoneId: json['zoneId'] as String?,
        zoneName: json['zoneName'] as String?,
        slots: (json['slots'] as List? ?? const [])
            .map((s) => DeliverySlot.fromJson(s as Map<String, dynamic>))
            .toList(),
        message: json['message'] as String?,
      );
}

class RegistrationResult {
  const RegistrationResult({
    required this.userId,
    required this.walletId,
    required this.walletStatus,
    required this.defaultAddressId,
  });

  final String userId;
  final String? walletId;
  final String walletStatus;
  final String defaultAddressId;

  factory RegistrationResult.fromJson(Map<String, dynamic> json) => RegistrationResult(
        userId: json['userId'] as String,
        walletId: json['walletId'] as String?,
        walletStatus: json['walletStatus'] as String,
        defaultAddressId: json['defaultAddressId'] as String,
      );
}

abstract class RegistrationRepository {
  /// FR-6: called after the address/pincode settles. Inventory's own
  /// response already carries `slots` for the matched zone, but the slot
  /// screen deliberately calls User Service's own /delivery/slots
  /// endpoint instead (see [getDeliverySlots]) — matching the spec's
  /// documented integration table exactly, not taking an undocumented
  /// shortcut through this response's embedded slots.
  Future<ServiceabilityResult> checkServiceability({
    required String pincode,
    required double lat,
    required double lng,
  });

  /// FR-7. Reads from User Service's own zone_slots table — see
  /// services/user/README.md's flagged decision #1 on how that table
  /// relates (or doesn't yet) to Inventory's zone config.
  Future<List<DeliverySlot>> getDeliverySlots(String zoneId);

  /// FR-8/9. Requires an access token — the caller (RegistrationBloc) is
  /// responsible for having one; ApiClient's token provider attaches it.
  Future<RegistrationResult> register(RegistrationDraft draft);
}

class DioRegistrationRepository implements RegistrationRepository {
  DioRegistrationRepository(this._client);

  final ApiClient _client;

  @override
  Future<ServiceabilityResult> checkServiceability({
    required String pincode,
    required double lat,
    required double lng,
  }) async {
    final data = await _client.request(
      'GET',
      '${AppConfig.inventoryBaseUrl}/v1/serviceability/check',
      queryParameters: {'pincode': pincode, 'lat': lat, 'lng': lng},
    );
    return ServiceabilityResult.fromJson(data);
  }

  @override
  Future<List<DeliverySlot>> getDeliverySlots(String zoneId) async {
    // The only endpoint whose `data` is a bare JSON array, not an object —
    // see ApiClient.requestList's docstring.
    final list = await _client.requestList(
      'GET',
      '${AppConfig.userBaseUrl}/delivery/slots',
      queryParameters: {'zoneId': zoneId},
    );
    return list.map((s) => DeliverySlot.fromJson(s as Map<String, dynamic>)).toList();
  }

  @override
  Future<RegistrationResult> register(RegistrationDraft draft) async {
    final address = draft.address;
    if (address == null) {
      throw const ApiException(errorCode: 'INVALID_DRAFT', message: 'No address in draft');
    }
    final acceptedAt = DateTime.now().toUtc().toIso8601String();
    final data = await _client.request(
      'POST',
      '${AppConfig.userBaseUrl}/users/register',
      body: {
        'name': draft.name,
        'addresses': [address.toRegisterJson()],
        // No preferredSlotId — slot preference is now chosen later, from
        // Home's own calendar picker, independent of registration.
        'consents': [
          {'type': 'TERMS', 'accepted': draft.termsAccepted, 'acceptedAt': acceptedAt},
          {'type': 'PRIVACY', 'accepted': draft.privacyAccepted, 'acceptedAt': acceptedAt},
          {
            'type': 'PUSH_NOTIFICATIONS',
            'accepted': draft.pushConsent,
            'acceptedAt': acceptedAt,
          },
        ],
      },
    );
    return RegistrationResult.fromJson(data);
  }
}
