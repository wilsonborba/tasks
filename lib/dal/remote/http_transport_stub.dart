/// Non-web HTTP client factory and cookie helpers.
library;

import 'package:http/http.dart' as http;

http.Client createPlatformHttpClient() => http.Client();

String? readBrowserCookie(String name) => null;

String? currentBrowserOrigin() => null;
