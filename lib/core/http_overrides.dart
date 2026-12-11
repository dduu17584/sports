import 'dart:io';

void installAppHttpOverrides() {
  if (!const bool.fromEnvironment('ALLOW_SELF_SIGNED_CERT')) return;
  HttpOverrides.global = _AppHttpOverrides();
}

class _AppHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.badCertificateCallback = (cert, host, port) {
      return host == '210.56.48.107' ||
          host == 'localhost' ||
          host == '127.0.0.1';
    };
    return client;
  }
}
