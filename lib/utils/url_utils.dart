import 'dart:convert';

import 'package:obtainium/custom_errors.dart';

/// Escapes a `%` that is not followed by two hexadecimal digits.
///
/// The text that ends up in a URL is often not ours: release notes, asset file
/// names and pasted links can carry a bare percent sign ("100%防丢.apk").
/// [Uri.parse] rejects those with "Illegal percent encoding in URI", which
/// turns one odd file name into a failed update check for the whole app.
String escapeStrayPercent(String url) =>
    url.replaceAllMapped(RegExp(r'%(?![0-9A-Fa-f]{2})'), (_) => '%25');

/// Percent-decodes [value] without ever throwing.
///
/// [Uri.decodeComponent] (and [Uri.queryParameters]) reject a string that has
/// raw non-ASCII text *and* a percent escape ("阅读%20.apk") with the unhelpful
/// "Illegal percent encoding in URI". Text that reaches us from releases,
/// asset names and pasted links is not ours to normalize, so decode the
/// escapes we understand and leave everything else as typed.
String decodeUrlComponent(String value, {bool plusToSpace = false}) {
  final StringBuffer buffer = StringBuffer();
  int index = 0;
  while (index < value.length) {
    final int percent = value.indexOf('%', index);
    if (percent < 0) {
      buffer.write(
        plusToSpace
            ? value.substring(index).replaceAll('+', ' ')
            : value.substring(index),
      );
      break;
    }
    buffer.write(
      plusToSpace
          ? value.substring(index, percent).replaceAll('+', ' ')
          : value.substring(index, percent),
    );
    final List<int> bytes = <int>[];
    int cursor = percent;
    while (cursor + 2 < value.length &&
        value[cursor] == '%' &&
        _hexDigit(value.codeUnitAt(cursor + 1)) >= 0 &&
        _hexDigit(value.codeUnitAt(cursor + 2)) >= 0) {
      bytes.add(
        _hexDigit(value.codeUnitAt(cursor + 1)) * 16 +
            _hexDigit(value.codeUnitAt(cursor + 2)),
      );
      cursor += 3;
    }
    if (bytes.isEmpty) {
      // A lone percent sign: keep it, it is more useful than an exception.
      buffer.write('%');
      index = percent + 1;
      continue;
    }
    buffer.write(utf8.decode(bytes, allowMalformed: true));
    index = cursor;
  }
  return buffer.toString();
}

int _hexDigit(int codeUnit) {
  if (codeUnit >= 0x30 && codeUnit <= 0x39) return codeUnit - 0x30;
  if (codeUnit >= 0x41 && codeUnit <= 0x46) return codeUnit - 0x41 + 10;
  if (codeUnit >= 0x61 && codeUnit <= 0x66) return codeUnit - 0x61 + 10;
  return -1;
}

/// The decoded file name at the end of [url]'s path, without throwing.
String lastUrlPathSegment(String url) {
  final String withoutQuery = url.split('?').first.split('#').first;
  String path = withoutQuery;
  final int schemeEnd = withoutQuery.indexOf('://');
  if (schemeEnd >= 0) {
    final int slash = withoutQuery.indexOf('/', schemeEnd + 3);
    path = slash < 0 ? '' : withoutQuery.substring(slash);
  }
  final String last = path.split('/').last;
  return decodeUrlComponent(last);
}

/// One query parameter of [url], decoded safely.
///
/// Reading it through [Uri.queryParameters] throws for the reasons described
/// on [decodeUrlComponent], which would fail an update check over a file name.
String? queryParameterValue(String url, String name) {
  final String query = url.contains('?')
      ? url.split('?').skip(1).join('?').split('#').first
      : '';
  for (final String pair in query.split('&')) {
    final int equals = pair.indexOf('=');
    final String key = decodeUrlComponent(
      equals < 0 ? pair : pair.substring(0, equals),
      plusToSpace: true,
    );
    if (key != name) continue;
    return decodeUrlComponent(
      equals < 0 ? '' : pair.substring(equals + 1),
      plusToSpace: true,
    );
  }
  return null;
}

/// Ensures the URL is well-formed and starts with HTTPS.
String preStandardizeUrl(String url) {
  final firstDotIndex = url.indexOf('.');
  if (!(firstDotIndex >= 0 && firstDotIndex != url.length - 1) &&
      !url.contains('[')) {
    throw UnsupportedURLError();
  }
  if (!url.toLowerCase().startsWith('http://') &&
      !url.toLowerCase().startsWith('https://')) {
    url = 'https://$url';
  }
  final uri = Uri.tryParse(url);
  final trailingSlash =
      ((uri?.path.endsWith('/') ?? false) ||
          ((uri?.path.isEmpty ?? false) && url.endsWith('/'))) &&
      (uri?.queryParameters.isEmpty ?? false);

  // Only normalize duplicate slashes in the scheme/host/path portion; leave the
  // query string and fragment untouched so any slashes they contain (e.g. a URL
  // passed as a query parameter) aren't mangled.
  var splitIndex = url.length;
  final queryStart = url.indexOf('?');
  if (queryStart >= 0 && queryStart < splitIndex) {
    splitIndex = queryStart;
  }
  final fragmentStart = url.indexOf('#');
  if (fragmentStart >= 0 && fragmentStart < splitIndex) {
    splitIndex = fragmentStart;
  }
  var mainPart = url.substring(0, splitIndex);
  final rest = url.substring(splitIndex);
  mainPart = mainPart
      .split('/')
      .where((e) => e.isNotEmpty)
      .join('/')
      .replaceFirst(':/', '://');
  url = mainPart + (trailingSlash ? '/' : '') + rest;
  return url;
}

/// Strips volatile query parameters and fragments from HTTP(S) asset URLs so
/// rotating CDN tokens do not masquerade as a newly uploaded release asset,
/// while preserving path changes such as `/releases/assets/<id>` or tag paths.
String normalizeAssetUrlForComparison(String rawUrl) {
  String normalizeSingle(String urlPart) {
    final String trimmed = urlPart.trim();
    final Uri? parsedUri = Uri.tryParse(trimmed);
    if (parsedUri == null ||
        (parsedUri.scheme != 'http' && parsedUri.scheme != 'https') ||
        parsedUri.host.isEmpty) {
      return trimmed;
    }
    String cleanUrl = parsedUri.toString();
    final int queryIndex = cleanUrl.indexOf('?');
    if (queryIndex >= 0) {
      cleanUrl = cleanUrl.substring(0, queryIndex);
    }
    final int fragmentIndex = cleanUrl.indexOf('#');
    if (fragmentIndex >= 0) {
      cleanUrl = cleanUrl.substring(0, fragmentIndex);
    }
    return cleanUrl;
  }

  if (rawUrl.contains('\n')) {
    return rawUrl.split('\n').map(normalizeSingle).join('\n');
  }
  return normalizeSingle(rawUrl);
}
