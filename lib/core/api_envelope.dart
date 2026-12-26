/// Rule 28 Option 2 JSON envelope decoder, typed API errors, and PATCH helpers.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Application outcome metadata inside an Option 2 response envelope.
@immutable
class ApiMessage {
  const ApiMessage({
    required this.code,
    required this.text,
    this.details,
  });

  factory ApiMessage.fromJson(Map<String, dynamic> json) {
    final Object? rawDetails = json['details'];
    return ApiMessage(
      code: '${json['code'] ?? ''}'.trim(),
      text: '${json['text'] ?? ''}'.trim(),
      details: rawDetails is Map<String, dynamic>
          ? Map<String, dynamic>.unmodifiable(rawDetails)
          : rawDetails is Map
              ? Map<String, dynamic>.unmodifiable(
                  Map<String, dynamic>.from(rawDetails),
                )
              : null,
    );
  }

  final String code;
  final String text;
  final Map<String, dynamic>? details;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'code': code,
        'text': text,
        if (details != null) 'details': details,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is ApiMessage &&
        other.code == code &&
        other.text == text &&
        mapEquals(other.details, details);
  }

  @override
  int get hashCode => Object.hash(
        code,
        text,
        details == null ? null : Object.hashAllUnordered(details!.entries),
      );
}

/// Decoded Option 2 API response wrapper (`{"message": ..., "data": ...}`).
@immutable
class ApiEnvelope<T> {
  const ApiEnvelope({
    required this.statusCode,
    required this.message,
    required this.data,
  });

  final int statusCode;
  final ApiMessage message;
  final T data;
}

/// Structured exception raised when an API request returns an error status or
/// malformed JSON envelope.
class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.code,
    required this.text,
    this.details,
  });

  final int statusCode;
  final String code;
  final String text;
  final Map<String, dynamic>? details;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;
  bool get isRevisionConflict =>
      statusCode == 409 && code == 'revision_conflict';
  bool get isValidationFailed => statusCode == 422;
  bool get isUnavailable => statusCode >= 500;

  int? get submittedRevision => _asInt(details?['submitted_revision']);
  int? get currentRevision => _asInt(details?['current_revision']);

  @override
  String toString() => 'ApiException($statusCode, $code): $text';

  static int? _asInt(Object? raw) {
    if (raw is int) {
      return raw;
    }
    if (raw is num) {
      return raw.toInt();
    }
    return null;
  }
}

/// Three-state wrapper for JSON PATCH fields distinguishing an omitted field,
/// an explicit `null` clear, and a non-null replacement value.
@immutable
class PatchValue<T> {
  const PatchValue._({required this.isPresent, this.value});

  const PatchValue.absent() : this._(isPresent: false);

  const PatchValue.value(T value) : this._(isPresent: true, value: value);

  const PatchValue.clear() : this._(isPresent: true, value: null);

  final bool isPresent;
  final T? value;

  /// Writes [key] to [target] only when [isPresent] is true.
  void applyTo(
    Map<String, dynamic> target,
    String key, [
    Object? Function(T value)? serialize,
  ]) {
    if (!isPresent) {
      return;
    }
    final T? current = value;
    if (current == null) {
      target[key] = null;
      return;
    }
    target[key] = serialize != null ? serialize(current) : current;
  }
}

/// Decodes a raw HTTP response body using Rule 28 Option 2 envelope rules.
///
/// Accepts both strict Option 2 envelopes (`message` as object with `code`,
/// `text`, optional `details`) and gateway compatibility responses (`message`
/// as string or FastAPI `detail` string).
ApiEnvelope<T> decodeApiEnvelope<T>({
  required int statusCode,
  required String body,
  required T Function(Object? rawData) dataParser,
}) {
  final Object? decoded;
  try {
    decoded = body.trim().isEmpty ? <String, dynamic>{} : jsonDecode(body);
  } on FormatException catch (error) {
    throw ApiException(
      statusCode: statusCode,
      code: 'invalid_json',
      text: 'Server returned malformed JSON.',
      details: <String, dynamic>{'reason': error.message},
    );
  }

  if (decoded is! Map) {
    throw ApiException(
      statusCode: statusCode,
      code: 'invalid_envelope',
      text: 'Server response root must be a JSON object.',
    );
  }

  final Map<String, dynamic> map = Map<String, dynamic>.from(decoded);
  final ApiMessage message = _extractMessage(map, statusCode);
  final Object? rawData = map['data'];

  if (statusCode < 200 || statusCode >= 300) {
    throw ApiException(
      statusCode: statusCode,
      code: message.code.isNotEmpty
          ? message.code
          : _defaultErrorCode(statusCode),
      text: message.text.isNotEmpty
          ? message.text
          : 'Request failed with status $statusCode.',
      details: message.details ?? _extractFallbackDetails(rawData),
    );
  }

  try {
    final T parsed = dataParser(rawData);
    return ApiEnvelope<T>(
      statusCode: statusCode,
      message: message,
      data: parsed,
    );
  } on ApiException {
    rethrow;
  } catch (error) {
    throw ApiException(
      statusCode: statusCode,
      code: 'invalid_payload',
      text: 'Failed to decode response payload.',
      details: <String, dynamic>{'reason': error.toString()},
    );
  }
}

/// Helper for decoding a required JSON map field from [rawData].
Map<String, dynamic> requireJsonMap(Object? rawData, [String field = 'data']) {
  if (rawData is Map<String, dynamic>) {
    return rawData;
  }
  if (rawData is Map) {
    return Map<String, dynamic>.from(rawData);
  }
  throw ApiException(
    statusCode: 500,
    code: 'invalid_payload',
    text: 'Expected a JSON object for $field.',
  );
}

/// Helper for decoding a JSON list of objects from [rawList].
List<T> parseJsonList<T>(
  Object? rawList,
  T Function(Map<String, dynamic> item) fromJson,
) {
  if (rawList == null) {
    return const [];
  }
  if (rawList is! List) {
    throw const ApiException(
      statusCode: 500,
      code: 'invalid_payload',
      text: 'Expected a JSON array.',
    );
  }
  return List<T>.unmodifiable(
    rawList.map((Object? item) => fromJson(requireJsonMap(item, 'item'))),
  );
}

ApiMessage _extractMessage(Map<String, dynamic> root, int statusCode) {
  final Object? rawMessage = root['message'];
  if (rawMessage is Map) {
    return ApiMessage.fromJson(Map<String, dynamic>.from(rawMessage));
  }
  if (rawMessage is String && rawMessage.trim().isNotEmpty) {
    final Map<String, dynamic>? dataMap =
        root['data'] is Map ? Map<String, dynamic>.from(root['data'] as Map) : null;
    final String nestedCode = '${dataMap?['code'] ?? ''}'.trim();
    return ApiMessage(
      code: nestedCode.isNotEmpty ? nestedCode : _defaultErrorCode(statusCode),
      text: rawMessage.trim(),
      details: dataMap != null && nestedCode.isNotEmpty ? dataMap : null,
    );
  }
  final Object? detail = root['detail'];
  if (detail is String && detail.trim().isNotEmpty) {
    return ApiMessage(
      code: _defaultErrorCode(statusCode),
      text: detail.trim(),
    );
  }
  return ApiMessage(
    code: statusCode >= 200 && statusCode < 300
        ? 'ok'
        : _defaultErrorCode(statusCode),
    text: '',
  );
}

Map<String, dynamic>? _extractFallbackDetails(Object? rawData) {
  if (rawData is Map<String, dynamic>) {
    return Map<String, dynamic>.unmodifiable(rawData);
  }
  if (rawData is Map) {
    return Map<String, dynamic>.unmodifiable(Map<String, dynamic>.from(rawData));
  }
  return null;
}

String _defaultErrorCode(int statusCode) {
  switch (statusCode) {
    case 400:
      return 'bad_request';
    case 401:
      return 'unauthorized';
    case 403:
      return 'forbidden';
    case 404:
      return 'not_found';
    case 409:
      return 'conflict';
    case 422:
      return 'validation_failed';
    case 429:
      return 'rate_limited';
    default:
      return statusCode >= 500 ? 'service_unavailable' : 'request_failed';
  }
}
