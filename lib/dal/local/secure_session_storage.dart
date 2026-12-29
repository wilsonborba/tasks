/// OS secure storage adapter for installed-app session credentials (Rule 26).
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../domain/models/auth_models.dart';

/// Raised when native OS secure storage (Keychain, Keystore, libsecret) is not
/// available. Never falls back to plain preferences.
class SecureStorageUnavailableException implements Exception {
  const SecureStorageUnavailableException([
    this.message = 'OS secure storage is unavailable; sign in again.',
  ]);

  final String message;

  @override
  String toString() => message;
}

/// Shared mutable holder connecting [AuthGatewayClient] session mutations to
/// [GatewayHttpTransport] header injection on native platforms.
class NativeSessionHolder {
  NativeSessionHolder({this.current});

  NativeSession? current;
}

/// Abstract OS secure storage contract for native sessions and pending login handoffs.
abstract interface class SecureSessionStorage {
  Future<void> writeSession(NativeSession session);
  Future<NativeSession?> readSession();
  Future<void> deleteSession();
  Future<void> writePendingHandoff(
    PendingNativeHandoff handoff, {
    bool signUp = false,
  });
  Future<({PendingNativeHandoff handoff, bool signUp})?> readPendingHandoff();
  Future<void> deletePendingHandoff();
}

/// Real OS secure storage backed by `flutter_secure_storage` (macOS classic
/// login Keychain, iOS Keychain, Android Keystore, and Linux libsecret).
class OsSecureSessionStorage implements SecureSessionStorage {
  const OsSecureSessionStorage({
    FlutterSecureStorage? storage,
    this.storageKey = defaultStorageKey,
    this.pendingHandoffKey = defaultPendingHandoffKey,
  }) : _storage = storage ?? _defaultStorage;

  static const String defaultStorageKey = 'tasks.installed_session.v1';
  static const String defaultPendingHandoffKey = 'tasks.pending_handoff.v1';

  // Classic login Keychain works on ad-hoc / non-App-Store macOS distributions
  // without a provisioned data-protection access group (-34018).
  static const MacOsOptions macOsOptions = MacOsOptions(
    usesDataProtectionKeychain: false,
    accessibility: null,
    synchronizable: false,
  );

  static const FlutterSecureStorage _defaultStorage = FlutterSecureStorage(
    mOptions: macOsOptions,
  );

  final FlutterSecureStorage _storage;
  final String storageKey;
  final String pendingHandoffKey;

  bool get _isMac => !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

  bool _missingEntitlement(PlatformException error) =>
      error.details == -34018 || error.code == '-34018';

  @override
  Future<void> writeSession(NativeSession session) async {
    final String encoded = jsonEncode(<String, dynamic>{
      'session_id': session.sessionId,
      'csrf_token': session.csrfToken,
      if (session.verifiedUserUuidId != null)
        'verified_user_uuid_id': session.verifiedUserUuidId,
    });
    try {
      await _storage.write(key: storageKey, value: encoded);
    } on MissingPluginException {
      throw const SecureStorageUnavailableException();
    } on PlatformException {
      throw const SecureStorageUnavailableException();
    }
  }

  @override
  Future<NativeSession?> readSession() async {
    try {
      final String? raw = await _storage
          .read(key: storageKey)
          .timeout(const Duration(seconds: 3));
      if (raw == null || raw.trim().isEmpty) {
        return null;
      }
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return null;
      }
      final String? sid = decoded['session_id'] as String?;
      final String? csrf = decoded['csrf_token'] as String?;
      if (sid == null || sid.isEmpty || csrf == null || csrf.isEmpty) {
        return null;
      }
      final String? owner =
          (decoded['verified_user_uuid_id'] as String?)?.trim();
      return NativeSession(
        sessionId: sid,
        csrfToken: csrf,
        verifiedUserUuidId: owner != null && owner.isNotEmpty ? owner : null,
      );
    } on MissingPluginException {
      throw const SecureStorageUnavailableException();
    } on PlatformException {
      throw const SecureStorageUnavailableException();
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> deleteSession() async {
    try {
      if (_isMac) {
        await _storage.write(key: storageKey, value: '');
      }
      await _storage.delete(key: storageKey);
    } on MissingPluginException {
      throw const SecureStorageUnavailableException();
    } on PlatformException catch (error) {
      if (_isMac && _missingEntitlement(error)) {
        return;
      }
      throw const SecureStorageUnavailableException();
    }
  }

  @override
  Future<void> writePendingHandoff(
    PendingNativeHandoff handoff, {
    bool signUp = false,
  }) async {
    final String encoded = jsonEncode(<String, dynamic>{
      'handoff_id': handoff.handoffId,
      'secret': handoff.secretBase64Url,
      'challenge': handoff.challengeBase64Url,
      'match_code': handoff.matchCode,
      'started_at': handoff.startedAt.toUtc().toIso8601String(),
      'sign_up': signUp,
    });
    try {
      await _storage.write(key: pendingHandoffKey, value: encoded);
    } on MissingPluginException {
      throw const SecureStorageUnavailableException();
    } on PlatformException {
      throw const SecureStorageUnavailableException();
    }
  }

  @override
  Future<({PendingNativeHandoff handoff, bool signUp})?>
      readPendingHandoff() async {
    try {
      final String? raw = await _storage
          .read(key: pendingHandoffKey)
          .timeout(const Duration(seconds: 3));
      if (raw == null || raw.trim().isEmpty) {
        return null;
      }
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return null;
      }
      final String? handoffId = decoded['handoff_id'] as String?;
      final String? secret = decoded['secret'] as String?;
      final String? challenge = decoded['challenge'] as String?;
      final String? matchCode = decoded['match_code'] as String?;
      final DateTime? startedAt =
          DateTime.tryParse('${decoded['started_at'] ?? ''}')?.toUtc();
      if (handoffId == null ||
          handoffId.isEmpty ||
          secret == null ||
          secret.isEmpty ||
          challenge == null ||
          challenge.isEmpty ||
          matchCode == null ||
          matchCode.isEmpty ||
          startedAt == null) {
        return null;
      }
      return (
        handoff: PendingNativeHandoff(
          handoffId: handoffId,
          secretBase64Url: secret,
          challengeBase64Url: challenge,
          matchCode: matchCode,
          startedAt: startedAt,
        ),
        signUp: decoded['sign_up'] == true,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> deletePendingHandoff() async {
    try {
      if (_isMac) {
        await _storage.write(key: pendingHandoffKey, value: '');
      }
      await _storage.delete(key: pendingHandoffKey);
    } on MissingPluginException {
      // Ignore when native plugin is unavailable.
    } on PlatformException catch (error) {
      if (_isMac && _missingEntitlement(error)) {
        return;
      }
    }
  }
}

/// In-memory [SecureSessionStorage] for isolated unit tests.
class InMemorySecureSessionStorage implements SecureSessionStorage {
  NativeSession? _session;
  ({PendingNativeHandoff handoff, bool signUp})? _pending;

  @override
  Future<void> writeSession(NativeSession session) async {
    _session = session;
  }

  @override
  Future<NativeSession?> readSession() async => _session;

  @override
  Future<void> deleteSession() async {
    _session = null;
  }

  @override
  Future<void> writePendingHandoff(
    PendingNativeHandoff handoff, {
    bool signUp = false,
  }) async {
    _pending = (handoff: handoff, signUp: signUp);
  }

  @override
  Future<({PendingNativeHandoff handoff, bool signUp})?>
      readPendingHandoff() async => _pending;

  @override
  Future<void> deletePendingHandoff() async {
    _pending = null;
  }
}
