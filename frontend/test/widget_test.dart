import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:orquiadeas/core/services/session.dart';

void main() {
  test('el id del dispositivo se crea una vez y no cambia', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});

    final first = await Session.deviceId();
    final second = await Session.deviceId();

    expect(first, hasLength(32));
    expect(second, first);
    expect(SharedPreferences.getInstance().then((p) => p.getString('device_id')),
        completion(first));
  });
}
