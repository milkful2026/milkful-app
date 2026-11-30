import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The customer's doorstep preferences shown on Account & Preferences.
class DeliveryPreferences extends Equatable {
  const DeliveryPreferences({
    this.callBeforeDelivery = false,
    this.ringBell = true,
    this.instructions = '',
    this.doorPhotoPath,
  });

  final bool callBeforeDelivery;
  final bool ringBell;

  /// Free-text note for the delivery partner ("Leave at the door", …).
  final String instructions;

  /// Local file path of the customer's door photo, if they added one.
  final String? doorPhotoPath;

  DeliveryPreferences copyWith({
    bool? callBeforeDelivery,
    bool? ringBell,
    String? instructions,
    String? doorPhotoPath,
    bool clearDoorPhoto = false,
  }) =>
      DeliveryPreferences(
        callBeforeDelivery: callBeforeDelivery ?? this.callBeforeDelivery,
        ringBell: ringBell ?? this.ringBell,
        instructions: instructions ?? this.instructions,
        doorPhotoPath: clearDoorPhoto ? null : (doorPhotoPath ?? this.doorPhotoPath),
      );

  @override
  List<Object?> get props => [callBeforeDelivery, ringBell, instructions, doorPhotoPath];
}

/// Where [DeliveryPreferences] live. User Service has no preferences
/// endpoint yet, so the only implementation today keeps them on this device
/// ([SharedPreferencesDeliveryPreferencesRepository]); swap in an API-backed
/// one once the backend exists — the screen only depends on this.
abstract class DeliveryPreferencesRepository {
  Future<DeliveryPreferences> load(String userId);
  Future<void> save(String userId, DeliveryPreferences preferences);
}

class SharedPreferencesDeliveryPreferencesRepository implements DeliveryPreferencesRepository {
  const SharedPreferencesDeliveryPreferencesRepository();

  static String _key(String userId, String field) => 'delivery_prefs.$userId.$field';

  @override
  Future<DeliveryPreferences> load(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    const defaults = DeliveryPreferences();
    return DeliveryPreferences(
      callBeforeDelivery:
          prefs.getBool(_key(userId, 'callBeforeDelivery')) ?? defaults.callBeforeDelivery,
      ringBell: prefs.getBool(_key(userId, 'ringBell')) ?? defaults.ringBell,
      instructions: prefs.getString(_key(userId, 'instructions')) ?? defaults.instructions,
      doorPhotoPath: prefs.getString(_key(userId, 'doorPhotoPath')),
    );
  }

  @override
  Future<void> save(String userId, DeliveryPreferences preferences) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key(userId, 'callBeforeDelivery'), preferences.callBeforeDelivery);
    await prefs.setBool(_key(userId, 'ringBell'), preferences.ringBell);
    await prefs.setString(_key(userId, 'instructions'), preferences.instructions);
    final photo = preferences.doorPhotoPath;
    if (photo == null) {
      await prefs.remove(_key(userId, 'doorPhotoPath'));
    } else {
      await prefs.setString(_key(userId, 'doorPhotoPath'), photo);
    }
  }
}

enum DoorPhotoSource { camera, gallery }

/// Takes/picks the door photo and stores it somewhere durable.
abstract class DoorPhotoStore {
  /// Returns the stored photo's path, or null if the customer cancelled.
  Future<String?> pick(String userId, DoorPhotoSource source);
  Future<void> delete(String path);
}

/// Picks with the system camera/gallery and copies the result into the
/// app's documents directory (the picker's own file lives in a cache that
/// the OS may clear).
class DeviceDoorPhotoStore implements DoorPhotoStore {
  DeviceDoorPhotoStore({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<String?> pick(String userId, DoorPhotoSource source) async {
    final picked = await _picker.pickImage(
      source: source == DoorPhotoSource.camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 80,
    );
    if (picked == null) return null;
    final dir = await getApplicationDocumentsDirectory();
    // Timestamped so Image.file never shows a cached older photo.
    final target = File('${dir.path}/door_${userId}_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await File(picked.path).copy(target.path);
    return target.path;
  }

  @override
  Future<void> delete(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }
}
