import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import '../models.dart';

class ProfileService {
  static ProfileService? _instance;
  static Profile? _cached;

  ProfileService._internal();
  factory ProfileService() {
    _instance ??= ProfileService._internal();
    return _instance!;
  }

  static const _keyId       = 'profile_id';
  static const _keyCallsign = 'profile_callsign';
  static const _keyStatus   = 'profile_status';
  static const _keyAvatar   = 'profile_avatar';

  Future<bool> hasProfile() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_keyId) && prefs.containsKey(_keyCallsign);
  }

  Future<Profile> getProfile() async {
    if (_cached != null) return _cached!;
    final prefs = await SharedPreferences.getInstance();

    String id = prefs.getString(_keyId) ?? const Uuid().v4();
    if (!prefs.containsKey(_keyId)) {
      await prefs.setString(_keyId, id);
    }

    _cached = Profile(
      id:          id,
      callsign:    prefs.getString(_keyCallsign) ?? 'GHOST_${id.substring(0, 4).toUpperCase()}',
      status:      prefs.getString(_keyStatus) ?? 'ONLINE',
      avatarPath:  prefs.getString(_keyAvatar),
    );
    return _cached!;
  }

  Future<void> saveProfile(Profile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyId,       profile.id);
    await prefs.setString(_keyCallsign, profile.callsign);
    await prefs.setString(_keyStatus,   profile.status);
    if (profile.avatarPath != null) {
      await prefs.setString(_keyAvatar, profile.avatarPath!);
    } else {
      await prefs.remove(_keyAvatar);
    }
    _cached = profile;
  }

  Future<String> saveAvatarFile(File source) async {
    final dir = await getApplicationDocumentsDirectory();
    final dst = p.join(dir.path, 'avatar.jpg');
    await source.copy(dst);
    return dst;
  }

  Future<void> clearProfile() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    _cached = null;
  }
}