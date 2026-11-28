import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/payshield_models.dart';

abstract class PayShieldApi {
  Future<AuthSession> demoLogin(UserRole role);
  Future<DashboardSummary> getDashboardSummary();
  Future<TransactionListPage> listTransactions({
    int limit = 50,
    int offset = 0,
    Decision? decision,
    bool untriagedOnly = false,
    String? accountId,
  });
  Future<TransactionVerdict> evaluateTransaction({
    required String idempotencyKey,
    required String accountId,
    required String deviceId,
    required String counterpartyId,
    required String amountBdt,
    required String txTimestamp,
  });
  Future<TransactionVerdict> getTransaction(String id);
  Future<AnalystCaseDetail> openCase({
    required String transactionId,
    String? escalationReason,
  });
  Future<AnalystCaseDetail> getCase(String caseId);
  Future<AnalystCaseDetail> startReview(String caseId);
  Future<CaseNote> addCaseNote({required String caseId, required String body});
  Future<AnalystCaseDetail> resolveCase({
    required String caseId,
    required String status,
    required String resolutionRationale,
  });
  Future<CopilotSummary> getCopilotSummary({
    required String caseId,
    required String lang,
  });
}

class HttpPayShieldApi implements PayShieldApi {
  HttpPayShieldApi({
    required this.baseUrl,
    required this.tokenProvider,
    required this.onUnauthorized,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String baseUrl;
  final String? Function() tokenProvider;
  final VoidCallback onUnauthorized;
  final http.Client _client;

  Map<String, String> _headers({bool authenticated = true}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (authenticated) {
      final token = tokenProvider();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    if (response.statusCode == 401) {
      onUnauthorized();
    }
    final decoded = response.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    final err = decoded['error'] as Map<String, dynamic>?;
    throw ApiException(
      statusCode: response.statusCode,
      code: (err?['code'] as String?) ?? 'HTTP_${response.statusCode}',
      message: (err?['message'] as String?) ?? 'Request failed.',
    );
  }

  @override
  Future<AuthSession> demoLogin(UserRole role) async {
    final res = await _client.post(
      Uri.parse('$baseUrl/api/v1/auth/demo-login'),
      headers: _headers(authenticated: false),
      body: jsonEncode({'role': role.apiValue}),
    );
    return AuthSession.fromJson(_decodeResponse(res));
  }

  @override
  Future<DashboardSummary> getDashboardSummary() async {
    final res = await _client.get(
      Uri.parse('$baseUrl/api/v1/dashboard/summary'),
      headers: _headers(),
    );
    return DashboardSummary.fromJson(_decodeResponse(res));
  }

  @override
  Future<TransactionListPage> listTransactions({
    int limit = 50,
    int offset = 0,
    Decision? decision,
    bool untriagedOnly = false,
    String? accountId,
  }) async {
    final query = <String, String>{
      'limit': '$limit',
      'offset': '$offset',
      'untriaged_only': '$untriagedOnly',
    };
    if (decision != null) {
      query['decision'] = decision.apiValue;
    }
    if (accountId != null && accountId.trim().isNotEmpty) {
      query['account_id'] = accountId.trim();
    }
    final uri = Uri.parse('$baseUrl/api/v1/transactions')
        .replace(queryParameters: query);
    final res = await _client.get(uri, headers: _headers());
    return TransactionListPage.fromJson(_decodeResponse(res));
  }

  @override
  Future<TransactionVerdict> evaluateTransaction({
    required String idempotencyKey,
    required String accountId,
    required String deviceId,
    required String counterpartyId,
    required String amountBdt,
    required String txTimestamp,
  }) async {
    final res = await _client.post(
      Uri.parse('$baseUrl/api/v1/transactions/evaluate'),
      headers: _headers(),
      body: jsonEncode({
        'idempotency_key': idempotencyKey,
        'account_id': accountId,
        'device_id': deviceId,
        'counterparty_id': counterpartyId,
        'amount_bdt': amountBdt,
        'tx_timestamp': txTimestamp,
      }),
    );
    return TransactionVerdict.fromJson(_decodeResponse(res));
  }

  @override
  Future<TransactionVerdict> getTransaction(String id) async {
    final res = await _client.get(
      Uri.parse('$baseUrl/api/v1/transactions/$id'),
      headers: _headers(),
    );
    return TransactionVerdict.fromJson(_decodeResponse(res));
  }

  @override
  Future<AnalystCaseDetail> openCase({
    required String transactionId,
    String? escalationReason,
  }) async {
    final res = await _client.post(
      Uri.parse('$baseUrl/api/v1/transactions/$transactionId/case'),
      headers: _headers(),
      body: jsonEncode({
        'escalation_reason': ?escalationReason,
      }),
    );
    return AnalystCaseDetail.fromJson(_decodeResponse(res));
  }

  @override
  Future<AnalystCaseDetail> getCase(String caseId) async {
    final res = await _client.get(
      Uri.parse('$baseUrl/api/v1/cases/$caseId'),
      headers: _headers(),
    );
    return AnalystCaseDetail.fromJson(_decodeResponse(res));
  }

  @override
  Future<AnalystCaseDetail> startReview(String caseId) async {
    final res = await _client.patch(
      Uri.parse('$baseUrl/api/v1/cases/$caseId/status'),
      headers: _headers(),
      body: jsonEncode({'status': 'IN_REVIEW'}),
    );
    return AnalystCaseDetail.fromJson(_decodeResponse(res));
  }

  @override
  Future<CaseNote> addCaseNote({
    required String caseId,
    required String body,
  }) async {
    final res = await _client.post(
      Uri.parse('$baseUrl/api/v1/cases/$caseId/notes'),
      headers: _headers(),
      body: jsonEncode({'body': body}),
    );
    return CaseNote.fromJson(_decodeResponse(res));
  }

  @override
  Future<AnalystCaseDetail> resolveCase({
    required String caseId,
    required String status,
    required String resolutionRationale,
  }) async {
    final res = await _client.post(
      Uri.parse('$baseUrl/api/v1/cases/$caseId/resolve'),
      headers: _headers(),
      body: jsonEncode({
        'status': status,
        'resolution_rationale': resolutionRationale,
      }),
    );
    return AnalystCaseDetail.fromJson(_decodeResponse(res));
  }

  @override
  Future<CopilotSummary> getCopilotSummary({
    required String caseId,
    required String lang,
  }) async {
    final res = await _client.post(
      Uri.parse('$baseUrl/api/v1/cases/$caseId/copilot-summary'),
      headers: _headers(),
      body: jsonEncode({'lang': lang}),
    );
    return CopilotSummary.fromJson(_decodeResponse(res));
  }
}
