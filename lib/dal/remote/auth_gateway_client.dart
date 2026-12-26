/// Wildcard `.asodya.com` SSO and native handoff client for `api_for_apps`.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../../core/api_envelope.dart';
import '../../core/settings.dart';
import '../../domain/models/auth_models.dart';
import '../local/secure_session_storage.dart';
import 'http_transport.dart';

/// Handles browser wildcard SSO, native handoff exchange, session checks,
/// logout, and canonical shared avatar URLs against `api_for_apps`.
class AuthGatewayClient {
  AuthGatewayClient({
    required this.settings,
    required this.transport,
    SecureSessionStorage? secureStorage,
  }) : _secureStorage = secureStorage;

  final AppSettings settings;
  final GatewayHttpTransport transport;
  final SecureSessionStorage? _secureStorage;

  /// Builds the canonical shared avatar URL strictly under
  /// `/user/avatar/v1/{user_uuid_id}` (never `/apps/profile/`).
  Uri buildAvatarUri(String userUuidId) => settings.avatarUri(userUuidId);

  /// Convenience string form of [buildAvatarUri].
  String buildAvatarUrl(String userUuidId) =>
      buildAvatarUri(userUuidId).toString();

  /// Builds the web sign-in redirect URI to `auth.asodya.com`.
  Uri buildWebSignInUri({String? origin, String? returnPath}) {
    final String effectiveOrigin =
        origin ?? GatewayHttpTransport.browserOrigin() ?? settings.tasksAppUrl;
    return settings.authLoginUri.replace(
      queryParameters: <String, String>{
        'app': settings.appSlug,
        'origin': effectiveOrigin,
        if (returnPath != null && returnPath.startsWith('/'))
          'next': returnPath,
      },
    );
  }

  /// Builds the central browser sign-in URI for an installed-app handoff.
  Uri buildNativeSignInUri(
    PendingNativeHandoff handoff, {
    required String platform,
  }) {
    return settings.authLoginUri.replace(
      queryParameters: <String, String>{
        'app': settings.appSlug,
        'handoff_id': handoff.handoffId,
        'challenge': handoff.challengeBase64Url,
        'platform': platform,
      },
    );
  }

  /// Verifies the active session via `GET /user/info/v1/`.
  ///
  /// Returns `null` when the gateway responds with HTTP 401 or 403.
  Future<AuthSessionUser?> checkSession() async {
    try {
      final ApiEnvelope<Map<String, dynamic>> envelope =
          await transport.getEnvelope<Map<String, dynamic>>(
        settings.gatewayUri(AppSettings.userInfoPath),
        (Object? raw) => raw is Map
            ? Map<String, dynamic>.from(raw)
            : const <String, dynamic>{},
      );
      final Map<String, dynamic> data = envelope.data;
      final String uuid =
          '${data['user_uuid_id'] ?? data['uuid_id'] ?? ''}'.trim();
      final String email = '${data['email'] ?? ''}'.trim();
      if (uuid.isEmpty || email.isEmpty) {
        return null;
      }
      return AuthSessionUser.fromJson(
        data,
        resolvedAvatarUrl: buildAvatarUrl(uuid),
      );
    } on ApiException catch (error) {
      if (error.isUnauthorized || error.isForbidden) {
        return null;
      }
      rethrow;
    }
  }

  /// Fetches the merged profile document from `GET /user/profile/v1/`.
  Future<UserProfile> getUserProfile() async {
    final ApiEnvelope<Map<String, dynamic>> envelope =
        await transport.getEnvelope<Map<String, dynamic>>(
      settings.gatewayUri(AppSettings.userProfilePath),
      (Object? raw) => requireJsonMap(raw, 'profile'),
    );
    final String uuid =
        '${envelope.data['user_uuid_id'] ?? envelope.data['uuid_id'] ?? ''}'
            .trim();
    return UserProfile.fromJson(
      envelope.data,
      resolvedAvatarUrl: uuid.isNotEmpty ? buildAvatarUrl(uuid) : null,
    );
  }

  /// Redeems a one-time web `auth_exchange_token` via
  /// `POST /apps/api/v1/exchange`, letting the gateway issue the wildcard
  /// `.asodya.com` `sid` and `csrf` cookies.
  Future<bool> exchangeWebToken(String exchangeToken) async {
    final String trimmed = exchangeToken.trim();
    if (trimmed.isEmpty) {
      return false;
    }
    try {
      await transport.postEnvelope<Object?>(
        settings.gatewayUri(AppSettings.exchangePath),
        (Object? raw) => raw,
        authenticated: false,
        body: <String, dynamic>{
          'auth_exchange_token': trimmed,
          'app_id': settings.appSlug,
        },
      );
      return true;
    } on ApiException {
      return false;
    }
  }

  /// Prepares an on-device PKCE-style handoff secret, SHA-256 challenge, and
  /// 4-character RFC 4648 base32 match code for installed apps (Rule 26).
  PendingNativeHandoff prepareNativeHandoff({
    Uint8List? handoffIdOverride,
    Uint8List? secretOverride,
    DateTime? now,
  }) {
    final Random rng = Random.secure();
    final Uint8List idBytes = handoffIdOverride ??
        Uint8List.fromList(
          List<int>.generate(32, (_) => rng.nextInt(256)),
        );
    final Uint8List secretBytes = secretOverride ??
        Uint8List.fromList(
          List<int>.generate(32, (_) => rng.nextInt(256)),
        );
    final List<int> challengeBytes = sha256.convert(secretBytes).bytes;
    final String challenge = _base64UrlNoPad(challengeBytes);
    return PendingNativeHandoff(
      handoffId: _base64UrlNoPad(idBytes),
      secretBase64Url: _base64UrlNoPad(secretBytes),
      challengeBase64Url: challenge,
      matchCode: matchCodeFromChallenge(challenge),
      startedAt: (now ?? DateTime.now()).toUtc(),
    );
  }

  /// Completes a one-shot installed-app handoff via `POST /apps/api/v1/exchange`
  /// with bounded retry semantics (never polled automatically).
  Future<NativeHandoffResult> finishNativeHandoff(
    PendingNativeHandoff handoff, {
    DateTime? now,
  }) async {
    final DateTime current = (now ?? DateTime.now()).toUtc();
    if (current.difference(handoff.startedAt) >= const Duration(minutes: 30)) {
      return const NativeHandoffResult(
        status: NativeHandoffStatus.expired,
        message: 'This login expired. Start again.',
      );
    }

    try {
      final ApiEnvelope<Map<String, dynamic>> envelope =
          await transport.postEnvelope<Map<String, dynamic>>(
        settings.gatewayUri(AppSettings.exchangePath),
        (Object? raw) => raw is Map
            ? Map<String, dynamic>.from(raw)
            : const <String, dynamic>{},
        authenticated: false,
        body: <String, dynamic>{
          'app_id': settings.appSlug,
          'handoff_id': handoff.handoffId,
          'secret': handoff.secretBase64Url,
        },
      );

      final Map<String, dynamic> data = envelope.data;
      final String sessionId = '${data['session_id'] ?? ''}'.trim();
      final String csrfToken = '${data['csrf_token'] ?? ''}'.trim();
      if (sessionId.isEmpty || csrfToken.isEmpty) {
        return const NativeHandoffResult(
          status: NativeHandoffStatus.notFinished,
          message:
              'The login is not finished. Complete it in the browser and retry.',
        );
      }

      final Map<String, dynamic> location = data['location'] is Map
          ? Map<String, dynamic>.from(data['location'] as Map)
          : data;
      final String? city = _nullableString(location['city']);
      final String? country = _nullableString(location['country']);
      final String message = formatLoginLocation(city: city, country: country);
      final NativeSession session = NativeSession(
        sessionId: sessionId,
        csrfToken: csrfToken,
        locationMessage: message,
      );

      if (_secureStorage != null) {
        await _secureStorage.writeSession(session);
      }

      return NativeHandoffResult(
        status: NativeHandoffStatus.success,
        message: message,
        session: session,
        city: city,
        country: country,
      );
    } on ApiException catch (error) {
      return _mapHandoffError(error);
    }
  }

  /// Reads a previously stored native session from OS secure storage.
  Future<NativeSession?> readStoredNativeSession() async {
    if (_secureStorage == null) {
      return null;
    }
    return _secureStorage.readSession();
  }

  /// Ends the current device session via `POST /user/sync/v1/log-out` and
  /// removes any native secure storage session.
  Future<void> logout() async {
    try {
      await transport.postEnvelope<Object?>(
        settings.gatewayUri(AppSettings.logoutPath),
        (Object? raw) => raw,
      );
    } on ApiException {
      // Clear local session even when the remote session is already expired.
    } finally {
      if (_secureStorage != null) {
        await _secureStorage.deleteSession();
      }
    }
  }

  /// First 4 uppercase RFC 4648 base32 characters of a SHA-256 challenge.
  static String matchCodeFromChallenge(String challengeBase64Url) {
    const String alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
    final Uint8List bytes = _decodeBase64Url(challengeBase64Url);
    if (bytes.length < 3) {
      return '';
    }
    final int bits = (bytes[0] << 16) | (bytes[1] << 8) | bytes[2];
    return String.fromCharCodes(<int>[
      alphabet.codeUnitAt((bits >> 19) & 0x1F),
      alphabet.codeUnitAt((bits >> 14) & 0x1F),
      alphabet.codeUnitAt((bits >> 9) & 0x1F),
      alphabet.codeUnitAt((bits >> 4) & 0x1F),
    ]);
  }

  static String formatLoginLocation({String? city, String? country}) {
    final String cleanCity = city?.trim() ?? '';
    final String cleanCountry = country?.trim() ?? '';
    if (cleanCity.isNotEmpty && cleanCountry.isNotEmpty) {
      return 'Signed in from $cleanCity, $cleanCountry';
    }
    if (cleanCountry.isNotEmpty) {
      return 'Signed in from $cleanCountry';
    }
    return 'Signed in';
  }

  static NativeHandoffResult _mapHandoffError(ApiException error) {
    final String code =
        '${error.details?['code'] ?? error.code}'.toUpperCase().trim();
    switch (code) {
      case 'HANDOFF_NOT_FINISHED':
        return const NativeHandoffResult(
          status: NativeHandoffStatus.notFinished,
          message:
              'The login is not finished. Complete it in the browser and retry.',
        );
      case 'HANDOFF_EXPIRED':
        return const NativeHandoffResult(
          status: NativeHandoffStatus.expired,
          message: 'This login expired. Start again.',
        );
      case 'HANDOFF_USED':
        return const NativeHandoffResult(
          status: NativeHandoffStatus.used,
          message: 'This login handoff was already used. Start again.',
        );
      case 'HANDOFF_CANCELLED':
        return const NativeHandoffResult(
          status: NativeHandoffStatus.cancelled,
          message: 'Login was cancelled. Start again.',
        );
      case 'LOGIN_REFUSED_NETWORK':
        return const NativeHandoffResult(
          status: NativeHandoffStatus.refused,
          message: 'Login refused because it came from a different location.',
        );
      case 'INVALID_HANDOFF':
        return const NativeHandoffResult(
          status: NativeHandoffStatus.invalid,
          message: 'Invalid installed-app login parameters.',
        );
      case 'NATIVE_HANDOFF_DISABLED':
        return const NativeHandoffResult(
          status: NativeHandoffStatus.disabled,
          message: 'Installed-app login is disabled.',
        );
      default:
        return NativeHandoffResult(
          status: error.isUnavailable
              ? NativeHandoffStatus.notFinished
              : NativeHandoffStatus.used,
          message: error.text.isNotEmpty
              ? error.text
              : 'Unable to finish login.',
        );
    }
  }

  static String _base64UrlNoPad(List<int> bytes) =>
      base64UrlEncode(bytes).replaceAll('=', '');

  static Uint8List _decodeBase64Url(String input) {
    final int padLen = (4 - input.length % 4) % 4;
    return Uint8List.fromList(base64Url.decode(input + ('=' * padLen)));
  }

  static String? _nullableString(Object? value) {
    if (value == null) {
      return null;
    }
    final String text = '$value'.trim();
    return text.isEmpty ? null : text;
  }
}
