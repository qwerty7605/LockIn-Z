import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/friends_api.dart';

import '../../helpers/sign_in_page.dart';

void main() {
  final throwsOffline = throwsA(
    isA<FriendsException>().having(
      (error) => error.problem,
      'problem',
      FriendsProblem.offline,
    ),
  );

  test('a Wi-Fi that wants a sign-in first counts as no internet', () async {
    final api = FriendsApi(server: await signInPage());

    await expectLater(api.call('/v1/friends', token: 'secret'), throwsOffline);
    await expectLater(api.openLive('secret'), throwsOffline);
  });
}
