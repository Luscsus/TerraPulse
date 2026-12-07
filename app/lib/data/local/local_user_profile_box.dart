import 'package:hive_ce/hive_ce.dart';

import 'hive_type_ids.dart';

/// Local (offline-first) user profile stored on the device.
///
/// Fields follow `LocalUserProfileBox` in
/// `dokumentacija/04_podatkovni_model_in_arhitektura.md` §4.7.
class LocalUserProfile {
  const LocalUserProfile({
    required this.localUserId,
    this.firebaseUid,
    required this.displayName,
    this.currentGardenStreak = 0,
    this.longestGardenStreak = 0,
    required this.lastStreakEvaluationDate,
    this.notificationsEnabled = true,
    this.isCloudSynced = false,
  });

  final String localUserId;
  final String? firebaseUid;
  final String displayName;
  final int currentGardenStreak;
  final int longestGardenStreak;
  final DateTime lastStreakEvaluationDate;
  final bool notificationsEnabled;
  final bool isCloudSynced;

  LocalUserProfile copyWith({
    String? firebaseUid,
    bool clearFirebaseUid = false,
    String? displayName,
    int? currentGardenStreak,
    int? longestGardenStreak,
    DateTime? lastStreakEvaluationDate,
    bool? notificationsEnabled,
    bool? isCloudSynced,
  }) {
    return LocalUserProfile(
      localUserId: localUserId,
      firebaseUid: clearFirebaseUid ? null : (firebaseUid ?? this.firebaseUid),
      displayName: displayName ?? this.displayName,
      currentGardenStreak: currentGardenStreak ?? this.currentGardenStreak,
      longestGardenStreak: longestGardenStreak ?? this.longestGardenStreak,
      lastStreakEvaluationDate:
          lastStreakEvaluationDate ?? this.lastStreakEvaluationDate,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      isCloudSynced: isCloudSynced ?? this.isCloudSynced,
    );
  }
}

/// Hive type adapter for [LocalUserProfile].
class LocalUserProfileAdapter extends TypeAdapter<LocalUserProfile> {
  @override
  final int typeId = HiveTypeIds.localUserProfile;

  @override
  LocalUserProfile read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (var i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return LocalUserProfile(
      localUserId: fields[0] as String,
      firebaseUid: fields[1] as String?,
      displayName: fields[2] as String,
      currentGardenStreak: (fields[3] as num?)?.toInt() ?? 0,
      longestGardenStreak: (fields[4] as num?)?.toInt() ?? 0,
      lastStreakEvaluationDate: fields[5] as DateTime,
      notificationsEnabled: fields[6] as bool? ?? true,
      isCloudSynced: fields[7] as bool? ?? false,
    );
  }

  @override
  void write(BinaryWriter writer, LocalUserProfile obj) {
    writer
      ..writeByte(8)
      ..writeByte(0)
      ..write(obj.localUserId)
      ..writeByte(1)
      ..write(obj.firebaseUid)
      ..writeByte(2)
      ..write(obj.displayName)
      ..writeByte(3)
      ..write(obj.currentGardenStreak)
      ..writeByte(4)
      ..write(obj.longestGardenStreak)
      ..writeByte(5)
      ..write(obj.lastStreakEvaluationDate)
      ..writeByte(6)
      ..write(obj.notificationsEnabled)
      ..writeByte(7)
      ..write(obj.isCloudSynced);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LocalUserProfileAdapter && typeId == other.typeId;
}

/// `LocalUserProfileBox` – holds the single local profile of this device.
class LocalUserProfileBox {
  LocalUserProfileBox(this._box);

  static const String boxName = 'local_user_profile';
  static const String _profileKey = 'profile';

  final Box<LocalUserProfile> _box;

  /// Returns the stored profile, or `null` before the first launch completes.
  LocalUserProfile? read() => _box.get(_profileKey);

  Future<void> save(LocalUserProfile profile) => _box.put(_profileKey, profile);

  Future<void> clear() => _box.clear();

  /// Emits whenever the profile is saved or cleared.
  Stream<BoxEvent> watch() => _box.watch(key: _profileKey);
}
