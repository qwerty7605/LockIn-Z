// Guards the project itself (see docs/SECURITY.md). It runs with the other
// tests before every commit, so a key can't slip into the public repo, and
// the app can't start to ask or open up more without this file saying so.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final files = _projectFiles();
  final texts = {for (final path in files) path: ?_textOf(path)};

  test('nothing private is in the repo', () {
    expect(files, contains('pubspec.yaml'));
    expect(texts.length, greaterThan(300));
    expect([
      for (final path in files)
        if (_privateFile.hasMatch(path)) path,
      for (final MapEntry(key: path, value: text) in texts.entries)
        for (final found in privateIn(text))
          // A font's license names its makers, and has to stay whole.
          if (path != 'assets/fonts/OFL.txt' ||
              found != "someone's email address")
            '$path: $found',
    ], isEmpty);
  });

  test('what looks private is found', () {
    // Put together here, so this file doesn't look like it has any.
    final long = 'a1B2' * 12;
    for (final (text, found) in [
      ('sk-$long', 'an OpenAI key'),
      ('sk-proj-$long', 'an OpenAI key'),
      ('AIza${long.substring(0, 35)}', 'a Google key'),
      ('GOCSPX-$long', 'a Google secret'),
      ('ya29.$long', 'a Google sign-in'),
      ('7605760576-${'a1' * 16}.apps.googleusercontent.com', 'a client ID'),
      ('ghp_${long.substring(0, 36)}', 'a GitHub key'),
      ('github_pat_$long', 'a GitHub key'),
      ('AKIA${'A1B2' * 4}', 'an Amazon key'),
      ('-----BEGIN RSA ${'PRIVATE KEY'}-----', 'a private key'),
      ('eyJ$long.eyJ$long', 'a sign-in token'),
      ('https://ai.some-name.${'workers.dev'}/v1', "the server's address"),
      ('some.one+more@${'gmail.com'}', "someone's email address"),
      ('see /home/${'someone'}/notes', "a folder on someone's computer"),
      ('192.168.${1}.20', 'a home network address'),
    ]) {
      expect(privateIn('before $text after'), [found], reason: found);
    }
    for (final text in [
      'https://lockin-z-ai.<your-name>.workers.dev',
      'https://lockin.example.workers.dev',
      'student@example.com',
      '123456789-abc123.apps.googleusercontent.com',
      'sk-test',
    ]) {
      expect(privateIn(text), isEmpty, reason: text);
    }
  });

  test('nothing in the code hides from whoever reads it', () {
    // Letters that don't show, or turn the text after them around, can make
    // code look like it does something else. Written as \u200B they're fine.
    final hidden = RegExp(
      '[\u00AD\u034F\u061C\u115F\u1160\u180E\u200B-\u200F\u202A-\u202E'
      '\u2060-\u206F\u3164\uFEFF]',
    );
    expect([
      for (final MapEntry(key: path, value: text) in texts.entries)
        if (hidden.hasMatch(text)) path,
    ], isEmpty);
  });

  test('no code does what lets others in', () {
    const risks = {
      r'badCertificateCallback|\.proceed\(':
          'talks to servers that cannot prove who they are',
      r'addJavaScriptChannel|addJavascriptInterface|addWebMessageListener':
          'lets web pages send the app things',
      r'setAllowFileAccess\w*\(true|setAllowUniversalAccess|'
              r'allowFileAccess\w* = true':
          "lets web pages read the device's files",
      r'''['"]http://|Uri\.http\(''': 'sends things that others can read',
      r'Process\.(run|start)|getRuntime\(\)|DexClassLoader|dlopen\(':
          'runs what is not part of the app',
      r'FLAG_MUTABLE|MODE_WORLD_|RECEIVER_EXPORTED':
          'lets other apps change what the app does',
      r'setWebContentsDebuggingEnabled|enableDebugging\(true':
          'lets a computer look into web pages',
      r'\beval\(|new Function\(|Math\.random\(':
          'runs text as code, or makes a secret others can guess',
    };
    final code = RegExp(
      r'^(lib|android/app/src/main|ios/Runner|server/ai/src)/.*\.'
      r'(dart|kt|java|swift|m|js)$',
    );
    final comment = RegExp(r'^\s*(//|\*|/\*)');
    expect([
      for (final MapEntry(key: path, value: text) in texts.entries)
        if (code.hasMatch(path))
          for (final (index, line) in text.split('\n').indexed)
            if (!comment.hasMatch(line))
              for (final MapEntry(key: risk, value: why) in risks.entries)
                if (RegExp(risk).hasMatch(line)) '$path:${index + 1} $why',
    ], isEmpty);
  });

  group('Android', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync()
        .replaceAll(RegExp('<!--.*?-->', dotAll: true), '');

    Iterable<String> all(String pattern) => RegExp(
      pattern,
      dotAll: true,
    ).allMatches(manifest).map((match) => match[1]!);

    test('is asked only for what the app needs', () {
      // Each with its reason in the manifest. The website's privacy policy
      // says what's done with it.
      expect(all('uses-permission[^>]*android:name="([^"]*)"').toSet(), {
        'android.permission.INTERNET',
        'android.permission.ACCESS_NETWORK_STATE',
        'android.permission.RECORD_AUDIO',
        'android.permission.FOREGROUND_SERVICE',
        'android.permission.FOREGROUND_SERVICE_MICROPHONE',
        'android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK',
        'android.permission.POST_NOTIFICATIONS',
        'android.permission.RECEIVE_BOOT_COMPLETED',
        'android.permission.SCHEDULE_EXACT_ALARM',
        'android.permission.USE_FULL_SCREEN_INTENT',
        'android.permission.FOREGROUND_SERVICE_SYSTEM_EXEMPTED',
        'android.permission.VIBRATE',
        'android.permission.WAKE_LOCK',
        'android.permission.READ_CALENDAR',
        'android.permission.WRITE_CALENDAR',
        'android.permission.WRITE_EXTERNAL_STORAGE',
        'android.permission.SET_WALLPAPER',
        'android.permission.USE_BIOMETRIC',
        'com.android.vending.BILLING',
      });
      for (final kind in ['debug', 'profile']) {
        final other = File('android/app/src/$kind/AndroidManifest.xml');
        expect(
          RegExp('android:name="([^"]*)"')
              .allMatches(other.readAsStringSync())
              .map((match) => match[1]),
          ['android.permission.INTERNET'],
          reason: kind,
        );
      }
    });

    test('lets other apps open only its first screen', () {
      final parts = RegExp(
        '<(activity|activity-alias|service|receiver|provider)\\s([^>]*)>',
      ).allMatches(manifest).map((match) => match[2]!).toList();
      expect(parts, hasLength(greaterThan(5)));
      for (final part in parts) {
        expect(part, contains('android:exported='), reason: part);
      }
      final open = parts.where((part) => part.contains('exported="true"'));
      expect(open.single, contains('android:name=".MainActivity"'));
      // Files other apps give it, but no paths and no links. Anything more
      // must be checked where it comes in: see OpenedFiles.kt.
      expect(all('android:scheme="([^"]*)"').toSet(), {'content'});
      final screen = manifest.substring(
        manifest.indexOf('android:name=".MainActivity"'),
        manifest.indexOf('</activity>'),
      );
      Set<String> ofScreen(String pattern) => {
        for (final match in RegExp(pattern).allMatches(screen)) match[1]!,
      };
      expect(ofScreen('<action android:name="android.intent.action.([^"]*)"'), {
        'MAIN',
        'VIEW',
        'SEND',
        'SEND_MULTIPLE',
      });
      expect(ofScreen('android:mimeType="([^"]*)"'), {
        'application/pdf',
        'image/*',
        'application/zip',
        'application/x-zip-compressed',
        'application/octet-stream',
      });
      expect(
        manifest,
        matches(
          'flutter_deeplinking_enabled"\\s*'
          'android:value="false"',
        ),
      );
      // Another app's screens can't be put in front of this one's.
      expect(open.single, contains('android:taskAffinity=""'));
    });

    test("lets an email app read a report's pictures and nothing else", () {
      final provider = RegExp(
        '<provider\\s.*?</provider>',
        dotAll: true,
      ).allMatches(manifest).single[0]!;
      expect(provider, contains('android:exported="false"'));
      final file = RegExp('@xml/(\\w+)').firstMatch(provider)![1];
      final paths = File('android/app/src/main/res/xml/$file.xml')
          .readAsStringSync();
      expect(
        RegExp('<([\\w-]+)\\s+name="[^"]*"\\s+path="([^"]*)"')
            .allMatches(paths.replaceAll('android:', ''))
            .map((match) => (match[1], match[2])),
        [('cache-path', 'reports/')],
      );
    });

    test('shows only a ringing alarm over the lock screen', () {
      final parts = RegExp('<activity\\s([^>]*)>')
          .allMatches(manifest)
          .map((match) => match[1]!)
          .toList();
      expect(
        parts.where((part) => part.contains('showWhenLocked')).single,
        contains('android:name=".AlarmActivity"'),
      );
      expect(
        [
          for (final MapEntry(key: path, value: text) in texts.entries)
            if (path.endsWith('.kt') &&
                RegExp(
                  'setShowWhenLocked|FLAG_SHOW_WHEN_LOCKED|requestDismissKeyguard',
                ).hasMatch(text))
              path.split('/').last,
        ],
        [
          // On Android 8.0 and older, which don't know the manifest's.
          'AlarmActivity.kt',
        ],
      );
      // It opens nothing, so nobody gets into the notes through it.
      expect(
        texts.entries
            .singleWhere((file) => file.key.endsWith('/AlarmActivity.kt'))
            .value,
        isNot(matches(r'startActivity|Intent\(|FlutterActivity|MainActivity')),
      );
    });

    test('keeps its data to itself, and what it sends secret', () {
      expect(manifest, contains('android:allowBackup="false"'));
      for (final setting in [
        'usesCleartextTraffic',
        'networkSecurityConfig',
        'debuggable',
        'sharedUserId',
        'testOnly',
      ]) {
        expect(manifest, isNot(contains(setting)), reason: setting);
      }
    });
  });

  test('iOS is asked only for what the app needs', () {
    final info = File('ios/Runner/Info.plist').readAsStringSync();
    expect(
      RegExp(r'<key>(\w+UsageDescription)</key>')
          .allMatches(info)
          .map((match) => match[1])
          .toSet(),
      {
        'NSMicrophoneUsageDescription',
        'NSCameraUsageDescription',
        'NSPhotoLibraryUsageDescription',
        'NSPhotoLibraryAddUsageDescription',
        'NSCalendarsFullAccessUsageDescription',
        'NSCalendarsUsageDescription',
      },
    );
    for (final setting in [
      'NSAppTransportSecurity',
      'UIFileSharingEnabled',
      'LSSupportsOpeningDocumentsInPlace',
      'CFBundleURLTypes',
    ]) {
      expect(info, isNot(contains(setting)), reason: setting);
    }
  });

  group('what others make is pinned by its fingerprint:', () {
    test("the app's packages", () {
      final packages = File('pubspec.lock')
          .readAsStringSync()
          .split(RegExp(r'\n  (?=\w+:\n)'))
          .skip(1);
      expect(packages, hasLength(greaterThan(100)));
      for (final package in packages) {
        if (package.contains('source: sdk')) continue;
        expect(package, contains('source: hosted'));
        expect(package, contains('url: "https://pub.dev"'));
        expect(package, contains(RegExp('sha256: "?[0-9a-f]{64}"?')));
      }
    });

    test("the server's packages", () {
      final lock = jsonDecode(
        File('server/ai/package-lock.json').readAsStringSync(),
      ) as Map<String, Object?>;
      final packages = (lock['packages']! as Map<String, Object?>).entries
          .where((package) => package.key.isNotEmpty);
      expect(packages, isNotEmpty);
      for (final MapEntry(:key, :value) in packages) {
        final package = value! as Map<String, Object?>;
        expect(
          package['resolved'],
          startsWith('https://registry.npmjs.org/'),
          reason: key,
        );
        expect(package['integrity'], startsWith('sha512-'), reason: key);
      }
      // Worms in packages mostly run while they're installed.
      expect(
        File('server/ai/.npmrc').readAsStringSync(),
        contains('ignore-scripts=true'),
      );
    });

    test("GitHub's steps, which can't change the repo", () {
      final flows = texts.entries.where(
        (file) => file.key.startsWith('.github/workflows/'),
      );
      expect(flows, isNotEmpty);
      for (final MapEntry(key: path, value: flow) in flows) {
        for (final step in RegExp(
          r'uses:\s*(\S+)',
        ).allMatches(flow).map((match) => match[1]!)) {
          expect(step, matches(r'^[\w-]+/[\w./-]+@[0-9a-f]{40}$'));
        }
        expect(
          RegExp(
            r'^permissions:\n  contents: read\n(?! )',
            multiLine: true,
          ).allMatches(flow),
          hasLength(1),
          reason: path,
        );
        for (final risk in [
          'pull_request_target',
          'workflow_run',
          'self-hosted',
          'secrets.',
          'write-all',
          ': write',
          // Text others choose, such as a branch's name, put into commands.
          'github.event.',
          'github.head_ref',
        ]) {
          expect(flow, isNot(contains(risk)), reason: path);
        }
      }
    });

    test('what builds the Android app', () {
      final wrapper = File('android/gradle/wrapper/gradle-wrapper.properties')
          .readAsStringSync();
      expect(
        wrapper,
        contains(r'distributionUrl=https\://services.gradle.org/'),
      );
      expect(
        wrapper,
        matches(
          RegExp(r'^distributionSha256Sum=[0-9a-f]{64}$', multiLine: true),
        ),
      );
    });
  });
}

/// What in [text] looks like it's not for everyone to see.
List<String> privateIn(String text) => [
  for (final MapEntry(key: found, value: pattern) in _private.entries)
    if (pattern.hasMatch(text)) found,
];

final _private = {
  'an OpenAI key': RegExp(r'\bsk-[A-Za-z0-9_-]{20,}'),
  'a Google key': RegExp(r'\bAIza[A-Za-z0-9_-]{35}'),
  'a Google secret': RegExp(r'\bGOCSPX-[A-Za-z0-9_-]{10,}'),
  'a Google sign-in': RegExp(r'\bya29\.[A-Za-z0-9_-]{20,}'),
  'a client ID': RegExp(r'\b\d{6,}-[a-z0-9]{20,}\.apps\.googleusercontent'),
  'a GitHub key': RegExp(
    r'\bgh[pousr]_[A-Za-z0-9]{36}|\bgithub_pat_[A-Za-z0-9_]{20,}',
  ),
  'an Amazon key': RegExp(r'\bAKIA[A-Z0-9]{16}\b'),
  'a private key': RegExp(r'-----BEGIN [A-Z ]*PRIVATE KEY'),
  'a sign-in token': RegExp(r'\beyJ[A-Za-z0-9_-]{15,}\.eyJ'),
  "the server's address": RegExp(r'\b(?!example\.)[a-z0-9-]+\.workers\.dev'),
  "someone's email address": RegExp(
    r'[\w.+-]+@(gmail|googlemail|yahoo|ymail|outlook|hotmail|live|icloud|'
    r'proton(mail)?)\.\w+',
  ),
  "a folder on someone's computer": RegExp(
    r'/(home|Users)/(?!runner\b)[a-z][\w.-]*/',
  ),
  'a home network address': RegExp(r'\b192\.168\.\d{1,3}\.\d{1,3}\b'),
};

/// Files that hold keys, or someone's own things.
final _privateFile = RegExp(
  r'\.(jks|keystore|p12|pfx|pem|key|mobileprovision|sqlite|lockinz)$|'
  r'(^|/)(\.env[^/]*|\.dev\.vars|key\.properties|google-services\.json|'
  r'GoogleService-Info\.plist|CLAUDE\.local\.md|local\.properties)$',
);

/// The files that are in the repo, or would be with the next commit.
List<String> _projectFiles() {
  if (FileSystemEntity.typeSync('.git') != FileSystemEntityType.notFound) {
    final git = Process.runSync('git', [
      'ls-files',
      '--cached',
      '--others',
      '--exclude-standard',
      '-z',
    ], stdoutEncoding: utf8);
    if (git.exitCode == 0) {
      return (git.stdout as String)
          .split('\u0000')
          .where((path) => path.isNotEmpty && File(path).existsSync())
          .toList();
    }
  }
  // A copy of only the repo's files, where a build may have left its own.
  const others = {'build', '.dart_tool', 'node_modules', '.gradle', '.kotlin'};
  Iterable<String> under(Directory folder) sync* {
    for (final entry in folder.listSync(followLinks: false)) {
      final path = entry.path.replaceFirst(RegExp(r'^\./'), '');
      if (entry is Directory && !others.contains(path.split('/').last)) {
        yield* under(entry);
      } else if (entry is File) {
        yield path;
      }
    }
  }

  return under(Directory('.')).toList();
}

/// The text in the file at [path]; null for one of another kind.
String? _textOf(String path) {
  try {
    return File(path).readAsStringSync();
  } on FileSystemException {
    return null;
  }
}
