import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

const mobileInstallationIdKey = 'buildify.mobile.installation_id';

Future<String> loadMobileInstallationId() async {
  final preferences = await SharedPreferences.getInstance();
  final persistent = preferences.getString(mobileInstallationIdKey);
  if (persistent != null && persistent.isNotEmpty) return persistent;

  // Preserve the installation ID created by earlier app versions.
  const storage = FlutterSecureStorage();
  final saved = await storage.read(key: mobileInstallationIdKey);
  final id = saved != null && saved.isNotEmpty ? saved : const Uuid().v4();
  if (!await preferences.setString(mobileInstallationIdKey, id)) {
    throw StateError('Could not persist the mobile installation ID');
  }
  return id;
}
