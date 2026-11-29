import 'dart:io';

/// Global override for TLS checking, mirroring the "Always allow insecure
/// HTTP requests" setting.
///
/// Client creation happens deep in the HTTP layer and in bulk-import workers
/// that have no `SettingsProvider`, so the setting is pushed here on init and
/// on change (like `HttpService.defaultCertificatePinning`) and read at
/// creation time.
abstract final class InsecureHttpPolicy {
  /// When true, every client created below accepts any certificate, whatever
  /// each app's own `allowInsecure` switch says.
  static bool force = false;

  /// Sets [client] to tolerate any certificate while [force] is on.
  static void apply(HttpClient client) {
    if (force) {
      client.badCertificateCallback = (_, _, _) => true;
    }
  }
}
