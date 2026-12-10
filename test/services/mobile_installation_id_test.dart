import 'package:buildify_flutter/services/mobile_installation_id.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('reuses an existing installation ID after repeated loads', () async {
    final first = await loadMobileInstallationId();
    expect(first, isNotEmpty);
    expect(await loadMobileInstallationId(), first);
    expect(
      (await SharedPreferences.getInstance()).getString(mobileInstallationIdKey),
      first,
    );
  });

  test('migrates an existing secure-storage ID', () async {
    FlutterSecureStorage.setMockInitialValues({mobileInstallationIdKey: 'old-id'});
    expect(await loadMobileInstallationId(), 'old-id');
    FlutterSecureStorage.setMockInitialValues({});
    expect(await loadMobileInstallationId(), 'old-id');
  });
}
