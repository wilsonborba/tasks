/// Client for central Asodya legal consent routes on `domain_api`
/// (`/apps/domain/v1/legal/status` and `/apps/domain/v1/legal/accept`).
library;

import '../../core/api_envelope.dart';
import '../../core/settings.dart';
import '../../domain/models/auth_models.dart';
import 'http_transport.dart';

/// Reads and records per-user legal document acceptances (`terms_of_service`,
/// `privacy_policy`) through the `api_for_apps` gateway.
class LegalConsentClient {
  const LegalConsentClient({
    required this.settings,
    required this.transport,
  });

  static const String termsOfService = 'terms_of_service';
  static const String privacyPolicy = 'privacy_policy';

  final AppSettings settings;
  final GatewayHttpTransport transport;

  /// Fetches acceptance status via `GET /apps/domain/v1/legal/status`.
  Future<LegalConsentState> getStatus() async {
    final ApiEnvelope<Map<String, dynamic>> envelope =
        await transport.getEnvelope<Map<String, dynamic>>(
      settings.legalApiUri('/status'),
      (Object? raw) => raw is Map
          ? Map<String, dynamic>.from(raw)
          : const <String, dynamic>{},
    );
    return LegalConsentState.fromJson(envelope.data);
  }

  /// Records acceptance of [documentType] (`terms_of_service` or
  /// `privacy_policy`) via `POST /apps/domain/v1/legal/accept`.
  Future<LegalDocumentStatus> accept(String documentType) async {
    final String normalized = documentType.trim();
    if (normalized.isEmpty) {
      throw ArgumentError.value(
        documentType,
        'documentType',
        'Document type must not be empty.',
      );
    }
    final ApiEnvelope<Map<String, dynamic>> envelope =
        await transport.postEnvelope<Map<String, dynamic>>(
      settings.legalApiUri('/accept'),
      (Object? raw) => requireJsonMap(raw, 'legal_acceptance'),
      body: <String, dynamic>{'document_type': normalized},
    );
    return LegalDocumentStatus.fromJson(normalized, envelope.data);
  }

  /// Accepts all pending legal documents in [state] and returns updated status.
  Future<LegalConsentState> acceptAllPending(LegalConsentState state) async {
    final Map<String, LegalDocumentStatus> updated =
        Map<String, LegalDocumentStatus>.from(state.documents);
    for (final String docType in state.pendingDocumentTypes) {
      updated[docType] = await accept(docType);
    }
    return LegalConsentState(
      documents: Map<String, LegalDocumentStatus>.unmodifiable(updated),
    );
  }
}
