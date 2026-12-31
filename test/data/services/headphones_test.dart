import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/headphones.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('says when headphones come off, and has the phone listen only as long '
      'as someone wants to know', () async {
    MockStreamHandlerEventSink? phone;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
          const EventChannel('lockin_z/headphones'),
          MockStreamHandler.inline(
            onListen: (_, events) => phone = events,
            onCancel: (_) => phone = null,
          ),
        );
    var times = 0;
    final listening = const Headphones().cameOff.listen((_) => times++);
    await pumpEventQueue();
    phone!.success(null);
    await pumpEventQueue();
    expect(times, 1);

    await listening.cancel();
    await pumpEventQueue();
    expect(phone, isNull);
  });
}
