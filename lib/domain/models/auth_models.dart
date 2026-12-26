/// Domain models for wildcard SSO sessions, profile, legal consent, and
/// multi-platform release downloads.
library;

import 'package:flutter/foundation.dart';

/// Authenticated Asodya user session verified via `api_for_apps`.
@immutable
class AuthSessionUser {
  const AuthSessionUser({
    required this.userUuidId,
    required this.email,
    this.username,
    this.firstName,
    this.lastName,
    this.phoneNumber,
    this.accessLevel = 3,
    this.isActive = true,
    this.avatarUrl,
  });

  factory AuthSessionUser.fromJson(
    Map<String, dynamic> json, {
    String? resolvedAvatarUrl,
  }) {
    final String uuid =
        '${json['user_uuid_id'] ?? json['uuid_id'] ?? ''}'.trim();
    final String? jsonAvatar = _nullableString(json['avatar_url']);
    return AuthSessionUser(
      userUuidId: uuid,
      email: '${json['email'] ?? ''}'.trim(),
      username: _nullableString(json['username']),
      firstName: _nullableString(json['first_name']),
      lastName: _nullableString(json['last_name']),
      phoneNumber: _nullableString(json['phone_number']),
      accessLevel: _asInt(json['access_level']) ?? 3,
      isActive: json['is_active'] != false,
      avatarUrl: resolvedAvatarUrl ?? jsonAvatar,
    );
  }

  final String userUuidId;
  final String email;
  final String? username;
  final String? firstName;
  final String? lastName;
  final String? phoneNumber;
  final int accessLevel;
  final bool isActive;
  final String? avatarUrl;

  bool get isAdmin => accessLevel == 1;

  String get displayName {
    final List<String> parts = <String>[
      if (firstName != null && firstName!.isNotEmpty) firstName!,
      if (lastName != null && lastName!.isNotEmpty) lastName!,
    ];
    if (parts.isNotEmpty) {
      return parts.join(' ');
    }
    if (username != null && username!.isNotEmpty) {
      return username!;
    }
    return email;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'user_uuid_id': userUuidId,
        'email': email,
        'username': username,
        'first_name': firstName,
        'last_name': lastName,
        'phone_number': phoneNumber,
        'access_level': accessLevel,
        'is_active': isActive,
        'avatar_url': avatarUrl,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is AuthSessionUser &&
        other.userUuidId == userUuidId &&
        other.email == email &&
        other.username == username &&
        other.firstName == firstName &&
        other.lastName == lastName &&
        other.phoneNumber == phoneNumber &&
        other.accessLevel == accessLevel &&
        other.isActive == isActive &&
        other.avatarUrl == avatarUrl;
  }

  @override
  int get hashCode => Object.hash(
        userUuidId,
        email,
        username,
        firstName,
        lastName,
        phoneNumber,
        accessLevel,
        isActive,
        avatarUrl,
      );
}

/// Connected Asodya application activity summary from `/user/profile/v1/`.
@immutable
class ConnectedAppSummary {
  const ConnectedAppSummary({
    required this.appId,
    required this.name,
    required this.isActive,
    this.origin,
    this.hasActivity = false,
    this.sessionCount = 0,
    this.lastSeenAt,
  });

  factory ConnectedAppSummary.fromJson(Map<String, dynamic> json) {
    return ConnectedAppSummary(
      appId: '${json['app_id'] ?? ''}',
      name: '${json['name'] ?? ''}',
      isActive: json['is_active'] == true,
      origin: _nullableString(json['origin']),
      hasActivity: json['has_activity'] == true,
      sessionCount: _asInt(json['session_count']) ?? 0,
      lastSeenAt: _nullableString(json['last_seen_at']),
    );
  }

  final String appId;
  final String name;
  final bool isActive;
  final String? origin;
  final bool hasActivity;
  final int sessionCount;
  final String? lastSeenAt;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is ConnectedAppSummary &&
        other.appId == appId &&
        other.name == name &&
        other.isActive == isActive &&
        other.origin == origin &&
        other.hasActivity == hasActivity &&
        other.sessionCount == sessionCount &&
        other.lastSeenAt == lastSeenAt;
  }

  @override
  int get hashCode => Object.hash(
        appId,
        name,
        isActive,
        origin,
        hasActivity,
        sessionCount,
        lastSeenAt,
      );
}

/// Unified user profile returned by `GET /user/profile/v1/`.
@immutable
class UserProfile {
  const UserProfile({
    required this.user,
    this.avatarReference,
    this.bio,
    this.timezone,
    this.locale,
    this.themeMode = 'system',
    this.minimal3dMode = false,
    this.updatedAt,
    this.connectedApps = const <ConnectedAppSummary>[],
  });

  factory UserProfile.fromJson(
    Map<String, dynamic> json, {
    String? resolvedAvatarUrl,
  }) {
    final Object? rawApps = json['connected_apps'];
    final List<ConnectedAppSummary> apps = rawApps is List
        ? List<ConnectedAppSummary>.unmodifiable(
            rawApps.whereType<Map>().map(
                  (Map item) => ConnectedAppSummary.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                ),
          )
        : const <ConnectedAppSummary>[];
    return UserProfile(
      user: AuthSessionUser.fromJson(
        json,
        resolvedAvatarUrl: resolvedAvatarUrl,
      ),
      avatarReference: _nullableString(json['avatar_reference']),
      bio: _nullableString(json['bio']),
      timezone: _nullableString(json['timezone']),
      locale: _nullableString(json['locale']),
      themeMode: '${json['theme_mode'] ?? 'system'}',
      minimal3dMode: json['minimal_3d_mode'] == true,
      updatedAt: _nullableString(json['updated_at']),
      connectedApps: apps,
    );
  }

  final AuthSessionUser user;
  final String? avatarReference;
  final String? bio;
  final String? timezone;
  final String? locale;
  final String themeMode;
  final bool minimal3dMode;
  final String? updatedAt;
  final List<ConnectedAppSummary> connectedApps;
}

/// Native installed-app session persisted strictly in OS secure storage.
@immutable
class NativeSession {
  const NativeSession({
    required this.sessionId,
    required this.csrfToken,
    this.locationMessage,
    this.verifiedUserUuidId,
  });

  final String sessionId;
  final String csrfToken;
  final String? locationMessage;
  final String? verifiedUserUuidId;

  NativeSession withVerifiedUserUuidId(String? userUuidId) => NativeSession(
        sessionId: sessionId,
        csrfToken: csrfToken,
        locationMessage: locationMessage,
        verifiedUserUuidId: userUuidId,
      );

  Map<String, String> authHeaders({bool isMutation = false}) =>
      <String, String>{
        'cookie': 'sid=$sessionId; csrf=$csrfToken',
        if (isMutation) 'x-csrf-token': csrfToken,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is NativeSession &&
        other.sessionId == sessionId &&
        other.csrfToken == csrfToken &&
        other.locationMessage == locationMessage &&
        other.verifiedUserUuidId == verifiedUserUuidId;
  }

  @override
  int get hashCode => Object.hash(
        sessionId,
        csrfToken,
        locationMessage,
        verifiedUserUuidId,
      );
}

/// One-time native browser handoff state prepared on-device.
@immutable
class PendingNativeHandoff {
  const PendingNativeHandoff({
    required this.handoffId,
    required this.secretBase64Url,
    required this.challengeBase64Url,
    required this.matchCode,
    required this.startedAt,
  });

  final String handoffId;
  final String secretBase64Url;
  final String challengeBase64Url;
  final String matchCode;
  final DateTime startedAt;
}

/// Outcome of a one-shot native handoff exchange call (`POST /apps/api/v1/exchange`).
enum NativeHandoffStatus {
  success,
  notFinished,
  expired,
  used,
  cancelled,
  refused,
  invalid,
  disabled,
}

@immutable
class NativeHandoffResult {
  const NativeHandoffResult({
    required this.status,
    required this.message,
    this.session,
    this.city,
    this.country,
  });

  final NativeHandoffStatus status;
  final String message;
  final NativeSession? session;
  final String? city;
  final String? country;
}

/// Acceptance status for one legal document from `domain_api`.
@immutable
class LegalDocumentStatus {
  const LegalDocumentStatus({
    required this.documentType,
    required this.accepted,
    required this.currentVersion,
    this.version,
    this.acceptedAt,
  });

  factory LegalDocumentStatus.fromJson(
    String documentType,
    Map<String, dynamic> json,
  ) {
    return LegalDocumentStatus(
      documentType: documentType,
      accepted: json['accepted'] == true,
      currentVersion: '${json['current_version'] ?? ''}',
      version: _nullableString(json['version']),
      acceptedAt: _nullableString(json['accepted_at']),
    );
  }

  final String documentType;
  final bool accepted;
  final String currentVersion;
  final String? version;
  final String? acceptedAt;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is LegalDocumentStatus &&
        other.documentType == documentType &&
        other.accepted == accepted &&
        other.currentVersion == currentVersion &&
        other.version == version &&
        other.acceptedAt == acceptedAt;
  }

  @override
  int get hashCode => Object.hash(
        documentType,
        accepted,
        currentVersion,
        version,
        acceptedAt,
      );
}

/// Combined legal consent status across all required Asodya documents.
@immutable
class LegalConsentState {
  const LegalConsentState({required this.documents});

  factory LegalConsentState.fromJson(Map<String, dynamic> json) {
    final Map<String, LegalDocumentStatus> parsed =
        <String, LegalDocumentStatus>{};
    for (final MapEntry<String, dynamic> entry in json.entries) {
      if (entry.value is Map) {
        parsed[entry.key] = LegalDocumentStatus.fromJson(
          entry.key,
          Map<String, dynamic>.from(entry.value as Map),
        );
      }
    }
    return LegalConsentState(
      documents: Map<String, LegalDocumentStatus>.unmodifiable(parsed),
    );
  }

  final Map<String, LegalDocumentStatus> documents;

  LegalDocumentStatus? get termsOfService => documents['terms_of_service'];
  LegalDocumentStatus? get privacyPolicy => documents['privacy_policy'];

  bool get allAccepted =>
      documents.isNotEmpty &&
      documents.values.every((LegalDocumentStatus doc) => doc.accepted);

  List<String> get pendingDocumentTypes => List<String>.unmodifiable(
        documents.entries
            .where((MapEntry<String, LegalDocumentStatus> e) => !e.value.accepted)
            .map((MapEntry<String, LegalDocumentStatus> e) => e.key),
      );
}

/// Supported direct-distribution native platforms (AS3.MIG.02).
enum DownloadPlatform { linux, macos, android, ios }

/// Release lookup status for one platform card on `/downloads`.
enum ReleaseLookupStatus { available, unavailable, error }

/// Distribution channel for a native release artifact.
enum AppDistributionChannel { direct, development, manualInstallation }

/// Verified release artifact metadata resolved from GitHub Releases or
/// `api_for_apps` download proxy routes.
@immutable
class ReleaseAssetMetadata {
  const ReleaseAssetMetadata({
    required this.platform,
    required this.version,
    required this.filename,
    required this.sizeBytes,
    required this.downloadUrl,
    this.sha256,
    this.publishedAt,
    this.installCommand,
    this.channel = AppDistributionChannel.direct,
  });

  final DownloadPlatform platform;
  final String version;
  final String filename;
  final int sizeBytes;
  final Uri downloadUrl;
  final String? sha256;
  final String? publishedAt;
  final String? installCommand;
  final AppDistributionChannel channel;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is ReleaseAssetMetadata &&
        other.platform == platform &&
        other.version == version &&
        other.filename == filename &&
        other.sizeBytes == sizeBytes &&
        other.downloadUrl == downloadUrl &&
        other.sha256 == sha256 &&
        other.publishedAt == publishedAt &&
        other.installCommand == installCommand &&
        other.channel == channel;
  }

  @override
  int get hashCode => Object.hash(
        platform,
        version,
        filename,
        sizeBytes,
        downloadUrl,
        sha256,
        publishedAt,
        installCommand,
        channel,
      );
}

@immutable
class PlatformReleaseLookup {
  const PlatformReleaseLookup({
    required this.platform,
    required this.status,
    this.asset,
  });

  final DownloadPlatform platform;
  final ReleaseLookupStatus status;
  final ReleaseAssetMetadata? asset;

  bool get isAvailable => status == ReleaseLookupStatus.available && asset != null;
}

@immutable
class PlatformDownloadCatalog {
  const PlatformDownloadCatalog({
    required this.entries,
    required this.releasesPageUri,
  });

  final Map<DownloadPlatform, PlatformReleaseLookup> entries;
  final Uri releasesPageUri;

  PlatformReleaseLookup? operator [](DownloadPlatform platform) =>
      entries[platform];

  bool get hasAnyAvailable =>
      entries.values.any((PlatformReleaseLookup entry) => entry.isAvailable);
}

String? _nullableString(Object? value) {
  if (value == null) {
    return null;
  }
  final String text = '$value'.trim();
  return text.isEmpty ? null : text;
}

int? _asInt(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value);
  }
  return null;
}
