/// Bridges `LocalPreferencesStore` and `AuthStateController` with `asodya_ui`
/// `LegalConsentService` for mandatory native onboarding legal acceptance
/// (`AS3.NATIVE.01`).
library;

import 'package:asodya_ui/asodya_ui.dart';

import '../../../core/preferences.dart';
import '../../../domain/models/auth_models.dart';
import '../../../domain/services/tasks_state_controller.dart';

/// Adapts [LocalPreferencesStore] to `asodya_ui`'s [AsodyaKeyValueStore].
class PreferencesLegalKeyValueStore implements AsodyaKeyValueStore {
  const PreferencesLegalKeyValueStore(this._store);

  final LocalPreferencesStore _store;

  @override
  Future<String?> read(String key) => _store.readString(key);

  @override
  Future<void> write(String key, String value) =>
      _store.writeString(key, value);

  @override
  Future<void> remove(String key) => _store.remove(key);
}

/// Coordinates on-device pre-login consent persistence with post-login
/// `domain_api` synchronization (`GET /apps/domain/v1/legal/status` and
/// `POST /apps/domain/v1/legal/accept`).
class TasksLegalConsentCoordinator {
  TasksLegalConsentCoordinator({
    required this.adapter,
    required this.service,
    required this.authController,
  });

  final LegalConsentAdapter adapter;
  final LegalConsentService service;
  final AuthStateController authController;

  /// Returns `true` when both Terms of Service and Privacy Policy have been
  /// accepted locally on this device.
  Future<bool> hasLocalAcceptance() => service.hasLocalAcceptance();

  /// Reads the stored local pre-login consent record.
  Future<AsodyaLocalLegalConsent?> readLocalConsent() =>
      service.readLocalConsent();

  /// Synchronizes locally accepted legal documents with `domain_api` right
  /// after sign-in using [authController].
  ///
  /// Returns a list of required document types still unaccepted on the server
  /// (empty when fully synced).
  Future<List<String>> syncWithAuthenticatedAccount() async {
    if (!authController.isSignedIn) {
      return const <String>[];
    }

    final AsodyaLocalLegalConsent? local = await service.readLocalConsent();
    await authController.refreshLegalConsent();
    LegalConsentState? remote = authController.legalConsent;
    if (remote == null) {
      return const <String>[];
    }

    if (local != null && local.isComplete && !local.synced) {
      for (final String docType in AsodyaLegalDocumentType.requiredDocuments) {
        final bool acceptedLocally = local.isDocumentAccepted(docType);
        final bool acceptedRemotely =
            remote?.documents[docType]?.accepted == true;
        if (acceptedLocally && !acceptedRemotely) {
          try {
            await authController.acceptLegalDocument(docType);
            remote = authController.legalConsent;
          } catch (_) {
            // Keep pending list accurate if remote acceptance fails.
          }
        }
      }
    }

    final List<String> pending = <String>[
      for (final String docType in AsodyaLegalDocumentType.requiredDocuments)
        if (remote?.documents[docType] != null &&
            remote!.documents[docType]!.accepted != true)
          docType,
    ];

    if (pending.isEmpty && local != null && local.isComplete && !local.synced) {
      await adapter.writeLocalConsent(local.copyWith(synced: true));
    }

    return List<String>.unmodifiable(pending);
  }
}
