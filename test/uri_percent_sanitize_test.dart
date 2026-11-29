// A bare `%` in a URL makes Uri.parse throw "Illegal percent encoding in URI".
// Release notes, asset names and pasted links are outside our control, so the
// request path escapes such percent signs instead of failing the update check.

import 'package:flutter_test/flutter_test.dart';
import 'package:obtainium/utils/url_utils.dart';

void main() {
  test('a percent sign that is not a valid escape is escaped', () {
    expect(
      escapeStrayPercent(
        'https://gitee.com/owner/repo/releases/download/v1/100%防丢.apk',
      ),
      'https://gitee.com/owner/repo/releases/download/v1/100%25防丢.apk',
    );
    expect(
      escapeStrayPercent('https://example.com/50%-off.apk'),
      'https://example.com/50%25-off.apk',
    );
    expect(
      escapeStrayPercent('https://example.com/truncated%'),
      'https://example.com/truncated%25',
    );
    expect(
      escapeStrayPercent('https://example.com/half%2'),
      'https://example.com/half%252',
    );
  });

  test('already valid escapes are left untouched', () {
    const String encoded = 'https://example.com/%E4%B8%AD%E6%96%87%20name.apk';
    expect(escapeStrayPercent(encoded), encoded);
    expect(
      Uri.parse(escapeStrayPercent(encoded)).pathSegments.last,
      '中文 name.apk',
    );
  });

  test('decoding never throws where Uri.decodeComponent would', () {
    // Raw non-ASCII text next to an escape: this is exactly the shape that
    // makes Uri.decodeComponent throw "Illegal percent encoding in URI".
    const String mixed = '100%防丢%20.apk';
    expect(() => Uri.decodeComponent(mixed), throwsArgumentError);
    expect(decodeUrlComponent(mixed), '100%防丢 .apk');
    expect(decodeUrlComponent('%E4%B8%AD%E6%96%87.apk'), '中文.apk');
    expect(decodeUrlComponent('a+b.apk', plusToSpace: true), 'a b.apk');
    expect(decodeUrlComponent('literal%.apk'), 'literal%.apk');
  });

  test('query parameters are read without decoding the whole query', () {
    const String url =
        'https://example.com/dl?fsname=阅读%20.apk&k=%E4&note=100%';
    expect(queryParameterValue(url, 'fsname'), '阅读 .apk');
    expect(queryParameterValue(url, 'note'), '100%');
    expect(queryParameterValue(url, 'missing'), isNull);
    // The platform decoder cannot read that query at all.
    expect(() => Uri.parse(url).queryParameters, throwsA(anything));
  });

  test('the last path segment is the decoded file name', () {
    expect(
      lastUrlPathSegment('https://example.com/a/100%防丢.apk?x=1#y'),
      '100%防丢.apk',
    );
    expect(lastUrlPathSegment('https://example.com/a/b%20c.apk'), 'b c.apk');
    expect(lastUrlPathSegment('https://example.com'), isEmpty);
  });
}
