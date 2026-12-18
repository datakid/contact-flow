import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  test('gradle defines no flavors, so no build may pass --flavor', () {
    final gradle = _read('android/app/build.gradle.kts');
    expect(gradle.contains('productFlavors'), isFalse);
    expect(gradle.contains('flavorDimensions'), isFalse);
    final found = <String>[];
    for (final f in [
      '.github/workflows/ci.yml',
      '.github/workflows/build-apk.yml',
    ]) {
      if (!File(f).existsSync()) continue;
      if (_read(f).contains('--flavor')) found.add(f);
    }
    final script = File('tool/ci.workflow.yml');
    if (script.existsSync() && script.readAsStringSync().contains('--flavor')) {
      found.add('tool/ci.workflow.yml');
    }
    expect(found, isEmpty);
  });

  test('gradle declares the modules, not editions', () {
    final gradle = _read('android/app/build.gradle.kts');
    expect(gradle, contains('com.contactflow.contacts'));
    expect(gradle, isNot(contains('applicationIdSuffix')));
    final manifest = _read('android/app/src/main/AndroidManifest.xml');
    expect(manifest, contains('android.permission.READ_CALL_LOG'));
    expect(manifest, isNot(contains('android.permission.INTERNET')));
  });

  test('no source dir carries a flavor', () {
    for (final d in ['lite', 'full']) {
      expect(
        Directory('android/app/src/$d').existsSync(),
        isFalse,
        reason: 'android/app/src/$d should be gone',
      );
    }
    expect(Directory('android/app/src/main').existsSync(), isTrue);
  });

  test('check_permissions targets the release apk and rejects internet', () {
    final s = _read('tool/check_permissions.sh');
    expect(s, contains('app-release.apk'));
    expect(s, contains('android.permission.INTERNET'));
    expect(s, contains('READ_CALL_LOG'));
  });

  test('the ci workflow only builds the flavorless targets', () {
    final s = _read('.github/workflows/ci.yml');
    expect(s, contains('tool/verify.sh'));
    expect(s, contains('flutter build apk --release'));
    expect(s, isNot(contains('--dart-define=CALLS')));
  });

  test('fastlane has a changelog for the current build number', () {
    final pubspec = _read('pubspec.yaml');
    final code = RegExp(
      r'^version:\s*[0-9.]+\+(\d+)',
      multiLine: true,
    ).firstMatch(pubspec)!.group(1);
    for (final lang in ['en-US', 'ar']) {
      final f = File('fastlane/metadata/android/$lang/changelogs/$code.txt');
      expect(f.existsSync(), isTrue, reason: 'missing ${f.path}');
      expect(f.readAsStringSync().trim(), isNotEmpty);
    }
  });
}
