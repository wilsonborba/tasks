/// OS secure storage adapter for installed-app session credentials (Rule 26).
library;

import 'package:flutter/services.dart';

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

/// Abstract OS secure storage contract for native sessions.
abstract interface class SecureSessionStorage {
  Future<void> writeSession(NativeSession session);
  Future<NativeSession?> readSession();
  Future<void> deleteSession();
}

/// MethodChannel bridge to Keychain, Android Keystore, and Linux libsecret.
class OsSecureSessionStorage implements SecureSessionStorage {
  const OsSecureSessionStorage({
    this.channelName = defaultChannelName,
  });

  static const String defaultChannelName = 'com.asodya.tasks/secure_storage';

  final String channelName;

  MethodChannel get _channel => MethodChannel(channelName);

  @override
  Future<void> writeSession(NativeSession session) async {
    try {
      await _channel.invokeMethod<void>('write', <String, dynamic>{
        'session_id': session.sessionId,
        'csrf_token': session.csrfToken,
        if (session.verifiedUserUuidId != null)
          'verified_user_uuid_id': session.verifiedUserUuidId,
      });
    } on MissingPluginException {
      throw const SecureStorageUnavailableException();
    } on PlatformException {
      throw const SecureStorageUnavailableException();
    }
  }

  @override
  Future<NativeSession?> readSession() async {
    try {
      final Map<String, dynamic>? raw =
          await _channel.invokeMapMethod<String, dynamic>('read');
      if (raw == null) {
        return null;
      }
      final String? sid = raw['session_id'] as String?;
      final String? csrf = raw['csrf_token'] as String?;
      if (sid == null || sid.isEmpty || csrf == null || csrf.isEmpty) {
        return null;
      }
      final String? owner = (raw['verified_user_uuid_id'] as String?)?.trim();
      return NativeSession(
        sessionId: sid,
        csrfToken: csrf,
        verifiedUserUuidId: owner != null && owner.isNotEmpty ? owner : null,
      );
    } on MissingPluginException {
      throw const SecureStorageUnavailableException();
    } on PlatformException {
      throw const SecureStorageUnavailableException();
    }
  }

  @override
  Future<void> deleteSession() async {
    try {
      await _channel.invokeMethod<void>('delete');
    } on MissingPluginException {
      throw const SecureStorageUnavailableException();
    } on PlatformException {
      throw const SecureStorageUnavailableException();
    }
  }
}

/// In-memory [SecureSessionStorage] for isolated unit tests.
class InMemorySecureSessionStorage implements SecureSessionStorage {
  NativeSession? _session;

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
}
