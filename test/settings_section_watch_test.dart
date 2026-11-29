import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:obtainium/http/insecure_http_policy.dart';
import 'package:obtainium/providers/settings_provider.dart';
import 'package:obtainium/services/http_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the global insecure switch overrides per-app HTTP clients', () async {
    SharedPreferences.setMockInitialValues({});
    final SettingsProvider settings = SettingsProvider()
      ..prefs = await SharedPreferences.getInstance();
    addTearDown(settings.dispose);
    addTearDown(() => InsecureHttpPolicy.force = false);

    expect(settings.forceAllowInsecureHttp, isFalse);
    expect(InsecureHttpPolicy.force, isFalse);
    // A client asked for by an app whose own switch is off stays strict.
    expect(HttpService.allowsInsecure(false), isFalse);
    expect(HttpService.allowsInsecure(true), isTrue);

    settings.forceAllowInsecureHttp = true;
    expect(InsecureHttpPolicy.force, isTrue);
    // Now every client we create accepts any certificate, even when the
    // caller's per-app switch asked for a strict one.
    expect(HttpService.allowsInsecure(false), isTrue);
    expect(HttpService.allowsInsecure(true), isTrue);

    settings.forceAllowInsecureHttp = false;
    expect(InsecureHttpPolicy.force, isFalse);
    expect(HttpService.allowsInsecure(false), isFalse);
  });

  test('every switch in the updates section is watched by its hash', () {
    // A switch missing from _updateSettingsHash stores its value but never
    // rebuilds the section, so the row looks stuck until some other listed
    // setting changes.
    const String path = 'lib/pages/settings.dart';
    final String source = File(path).readAsStringSync();
    final Set<String> rows = <String>{
      ..._settingsUsedIn(source, 'List<Widget> _filteringRows('),
      ..._settingsUsedIn(source, 'List<Widget> _updateCheckRows('),
    };
    final Set<String> watched = _settingsUsedIn(
      source,
      'static int _updateSettingsHash(',
    );

    expect(rows, isNotEmpty, reason: 'nothing parsed from the row builders');
    expect(
      rows.difference(watched),
      isEmpty,
      reason: '${rows.difference(watched)} tapped but not watched',
    );
  });
}

/// The `sp.<name>` reads inside the block that starts at [marker].
Set<String> _settingsUsedIn(String source, String marker) {
  final int start = source.indexOf(marker);
  expect(start, isNonNegative, reason: '$marker not found');
  // A block ends at its closing `}` (a body) or `);` (an expression body).
  final List<int> ends = <int>[
    source.indexOf('\n  }', start),
    source.indexOf('\n  );', start),
  ].where((int i) => i >= 0).toList();
  final String block = source.substring(
    start,
    ends.isEmpty ? source.length : ends.reduce((int a, int b) => a < b ? a : b),
  );
  return RegExp(r'sp\.([A-Za-z_][A-Za-z0-9_]*)')
      .allMatches(block)
      .map((RegExpMatch m) => m.group(1)!)
      .toSet();
}
