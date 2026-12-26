/// Gateway HTTP transport handling `.asodya.com` cookies, CSRF headers,
/// native session headers, and Rule 28 Option 2 JSON envelope decoding.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../../core/api_envelope.dart';
import '../../core/logs.dart';
import '../../domain/models/auth_models.dart';
import 'http_transport_stub.dart'
    if (dart.library.js_interop) 'http_transport_web.dart' as platform;

typedef CsrfReader = String? Function();
typedef NativeSessionReader = NativeSession? Function();

/// Shared HTTP client wrapper for calling `api_for_apps` and proxied backends.
class GatewayHttpTransport {
  GatewayHttpTransport({
    http.Client? client,
    AppLogger? logger,
    CsrfReader? csrfReader,
    NativeSessionReader? nativeSessionReader,
    this.requestTimeout = const Duration(seconds: 20),
  })  : _client = client ?? platform.createPlatformHttpClient(),
        _ownsClient = client == null,
        _logger = logger ?? AppLogger(),
        _csrfReader = csrfReader ?? (() => platform.readBrowserCookie('csrf')),
        _nativeSessionReader = nativeSessionReader;

  final http.Client _client;
  final bool _ownsClient;
  final AppLogger _logger;
  final CsrfReader _csrfReader;
  final NativeSessionReader? _nativeSessionReader;
  final Duration requestTimeout;

  http.Client get rawClient => _client;

  /// Reads the active CSRF token from native session or browser cookie.
  String? readCsrfToken() {
    final NativeSession? native = _nativeSessionReader?.call();
    if (native != null && native.csrfToken.isNotEmpty) {
      return native.csrfToken;
    }
    final String? browserCsrf = _csrfReader();
    return browserCsrf != null && browserCsrf.isNotEmpty ? browserCsrf : null;
  }

  /// Reads the current browser origin when running on web, else `null`.
  static String? browserOrigin() => platform.currentBrowserOrigin();

  /// Builds standard JSON + auth + CSRF headers for [method].
  Map<String, String> buildHeaders({
    required String method,
    bool includeJsonContentType = false,
    bool authenticated = true,
    Map<String, String>? extraHeaders,
  }) {
    final Map<String, String> headers = <String, String>{
      'Accept': 'application/json',
      if (includeJsonContentType) 'Content-Type': 'application/json',
    };

    final String upper = method.toUpperCase();
    final bool isMutation =
        upper != 'GET' && upper != 'HEAD' && upper != 'OPTIONS';

    if (authenticated) {
      final NativeSession? native = _nativeSessionReader?.call();
      if (native != null) {
        headers.addAll(native.authHeaders(isMutation: isMutation));
      } else if (isMutation) {
        final String? csrf = _csrfReader();
        if (csrf != null && csrf.isNotEmpty) {
          headers['x-csrf-token'] = csrf;
        }
      }
    }

    if (extraHeaders != null) {
      headers.addAll(extraHeaders);
    }
    return headers;
  }

  Future<ApiEnvelope<T>> getEnvelope<T>(
    Uri uri,
    T Function(Object? rawData) parser, {
    bool authenticated = true,
    Map<String, String>? headers,
  }) {
    return _sendJson<T>(
      method: 'GET',
      uri: uri,
      parser: parser,
      authenticated: authenticated,
      extraHeaders: headers,
    );
  }

  Future<ApiEnvelope<T>> postEnvelope<T>(
    Uri uri,
    T Function(Object? rawData) parser, {
    Object? body,
    bool authenticated = true,
    Map<String, String>? headers,
  }) {
    return _sendJson<T>(
      method: 'POST',
      uri: uri,
      body: body,
      parser: parser,
      authenticated: authenticated,
      extraHeaders: headers,
    );
  }

  Future<ApiEnvelope<T>> putEnvelope<T>(
    Uri uri,
    T Function(Object? rawData) parser, {
    Object? body,
    bool authenticated = true,
    Map<String, String>? headers,
  }) {
    return _sendJson<T>(
      method: 'PUT',
      uri: uri,
      body: body,
      parser: parser,
      authenticated: authenticated,
      extraHeaders: headers,
    );
  }

  Future<ApiEnvelope<T>> patchEnvelope<T>(
    Uri uri,
    T Function(Object? rawData) parser, {
    Object? body,
    bool authenticated = true,
    Map<String, String>? headers,
  }) {
    return _sendJson<T>(
      method: 'PATCH',
      uri: uri,
      body: body,
      parser: parser,
      authenticated: authenticated,
      extraHeaders: headers,
    );
  }

  Future<ApiEnvelope<T>> deleteEnvelope<T>(
    Uri uri,
    T Function(Object? rawData) parser, {
    Object? body,
    bool authenticated = true,
    Map<String, String>? headers,
  }) {
    return _sendJson<T>(
      method: 'DELETE',
      uri: uri,
      body: body,
      parser: parser,
      authenticated: authenticated,
      extraHeaders: headers,
    );
  }

  /// Uploads a multipart file field named `file` and decodes the Option 2 reply.
  Future<ApiEnvelope<T>> postMultipartEnvelope<T>(
    Uri uri, {
    required String filename,
    required Uint8List bytes,
    required T Function(Object? rawData) parser,
    String contentType = 'application/octet-stream',
    String fieldName = 'file',
    bool authenticated = true,
  }) async {
    final http.MultipartRequest request = http.MultipartRequest('POST', uri);
    request.headers.addAll(
      buildHeaders(
        method: 'POST',
        includeJsonContentType: false,
        authenticated: authenticated,
      ),
    );
    MediaType? mediaType;
    try {
      mediaType = MediaType.parse(contentType);
    } catch (_) {
      mediaType = MediaType('application', 'octet-stream');
    }
    request.files.add(
      http.MultipartFile.fromBytes(
        fieldName,
        bytes,
        filename: filename,
        contentType: mediaType,
      ),
    );

    final http.StreamedResponse streamed =
        await _client.send(request).timeout(requestTimeout);
    final http.Response response = await http.Response.fromStream(streamed);
    _logger.debug(
      'http',
      'POST ${uri.path} -> ${response.statusCode}',
    );
    return decodeApiEnvelope<T>(
      statusCode: response.statusCode,
      body: utf8.decode(response.bodyBytes),
      dataParser: parser,
    );
  }

  Future<ApiEnvelope<T>> _sendJson<T>({
    required String method,
    required Uri uri,
    required T Function(Object? rawData) parser,
    Object? body,
    bool authenticated = true,
    Map<String, String>? extraHeaders,
  }) async {
    final http.Request request = http.Request(method, uri);
    request.headers.addAll(
      buildHeaders(
        method: method,
        includeJsonContentType: body != null,
        authenticated: authenticated,
        extraHeaders: extraHeaders,
      ),
    );
    if (body != null) {
      request.body = jsonEncode(body);
    }

    final http.StreamedResponse streamed =
        await _client.send(request).timeout(requestTimeout);
    final http.Response response = await http.Response.fromStream(streamed);
    _logger.debug(
      'http',
      '$method ${uri.path} -> ${response.statusCode}',
    );
    return decodeApiEnvelope<T>(
      statusCode: response.statusCode,
      body: utf8.decode(response.bodyBytes),
      dataParser: parser,
    );
  }

  void close() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
