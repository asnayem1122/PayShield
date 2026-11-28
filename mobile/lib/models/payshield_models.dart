enum UserRole {
  fraudAnalyst('FRAUD_ANALYST', 'Fraud Analyst'),
  opsLead('OPS_LEAD', 'Ops Lead');

  const UserRole(this.apiValue, this.displayLabel);
  final String apiValue;
  final String displayLabel;

  static UserRole fromApi(String raw) {
    return UserRole.values.firstWhere(
      (r) => r.apiValue == raw,
      orElse: () => UserRole.fraudAnalyst,
    );
  }
}

enum Decision {
  approve('APPROVE'),
  review('REVIEW'),
  block('BLOCK');

  const Decision(this.apiValue);
  final String apiValue;

  static Decision fromApi(String raw) {
    return Decision.values.firstWhere(
      (d) => d.apiValue == raw,
      orElse: () => Decision.review,
    );
  }
}

class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.code,
    required this.message,
  });

  final int statusCode;
  final String code;
  final String message;

  @override
  String toString() => '[$statusCode $code] $message';
}

class AuthUser {
  const AuthUser({required this.sub, required this.role});

  final String sub;
  final UserRole role;

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
        sub: json['sub'] as String,
        role: UserRole.fromApi(json['role'] as String),
      );
}

class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.expiresInSeconds,
    required this.user,
  });

  final String accessToken;
  final int expiresInSeconds;
  final AuthUser user;

  factory AuthSession.fromJson(Map<String, dynamic> json) => AuthSession(
        accessToken: json['access_token'] as String,
        expiresInSeconds: json['expires_in_seconds'] as int,
        user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
      );
}

class TriggeredRule {
  const TriggeredRule({
    required this.code,
    required this.weight,
    required this.reason,
  });

  final String code;
  final int weight;
  final String reason;

  factory TriggeredRule.fromJson(Map<String, dynamic> json) => TriggeredRule(
        code: json['code'] as String,
        weight: json['weight'] as int,
        reason: json['reason'] as String,
      );
}

class AnalystCaseSummary {
  const AnalystCaseSummary({
    required this.id,
    required this.status,
    required this.openedBySub,
    required this.createdAtUtc,
  });

  final String id;
  final String status;
  final String openedBySub;
  final String createdAtUtc;

  factory AnalystCaseSummary.fromJson(Map<String, dynamic> json) =>
      AnalystCaseSummary(
        id: json['id'] as String,
        status: json['status'] as String,
        openedBySub: json['opened_by_sub'] as String,
        createdAtUtc: json['created_at_utc'] as String,
      );
}

class TransactionVerdict {
  const TransactionVerdict({
    required this.id,
    required this.idempotencyKey,
    required this.accountId,
    required this.deviceId,
    required this.counterpartyId,
    required this.amountBdt,
    required this.txTimestampUtc,
    required this.txTimestampDhaka,
    required this.riskScore,
    required this.decision,
    required this.rulesetVersion,
    required this.triggeredRules,
    required this.analystCase,
    required this.createdAtUtc,
    this.idempotentReplay = false,
  });

  final String id;
  final String idempotencyKey;
  final String accountId;
  final String deviceId;
  final String counterpartyId;
  final String amountBdt;
  final String txTimestampUtc;
  final String txTimestampDhaka;
  final int riskScore;
  final Decision decision;
  final String rulesetVersion;
  final List<TriggeredRule> triggeredRules;
  final AnalystCaseSummary? analystCase;
  final String createdAtUtc;
  final bool idempotentReplay;

  factory TransactionVerdict.fromJson(Map<String, dynamic> json) =>
      TransactionVerdict(
        id: json['id'] as String,
        idempotencyKey: json['idempotency_key'] as String,
        accountId: json['account_id'] as String,
        deviceId: json['device_id'] as String,
        counterpartyId: json['counterparty_id'] as String,
        amountBdt: json['amount_bdt'] as String,
        txTimestampUtc: json['tx_timestamp_utc'] as String,
        txTimestampDhaka: json['tx_timestamp_dhaka'] as String,
        riskScore: json['risk_score'] as int,
        decision: Decision.fromApi(json['decision'] as String),
        rulesetVersion: json['ruleset_version'] as String,
        triggeredRules: (json['triggered_rules'] as List<dynamic>)
            .map((e) => TriggeredRule.fromJson(e as Map<String, dynamic>))
            .toList(),
        analystCase: json['analyst_case'] == null
            ? null
            : AnalystCaseSummary.fromJson(
                json['analyst_case'] as Map<String, dynamic>,
              ),
        createdAtUtc: json['created_at_utc'] as String,
        idempotentReplay: (json['idempotent_replay'] as bool?) ?? false,
      );
}

class TransactionListPage {
  const TransactionListPage({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
  });

  final List<TransactionVerdict> items;
  final int total;
  final int limit;
  final int offset;

  factory TransactionListPage.fromJson(Map<String, dynamic> json) =>
      TransactionListPage(
        items: (json['items'] as List<dynamic>)
            .map((e) => TransactionVerdict.fromJson(e as Map<String, dynamic>))
            .toList(),
        total: json['total'] as int,
        limit: json['limit'] as int,
        offset: json['offset'] as int,
      );
}

class DashboardSummary {
  const DashboardSummary({
    required this.totalTransactions,
    required this.approveCount,
    required this.reviewCount,
    required this.blockCount,
    required this.untriagedReviewCount,
    required this.openCasesCount,
  });

  final int totalTransactions;
  final int approveCount;
  final int reviewCount;
  final int blockCount;
  final int untriagedReviewCount;
  final int openCasesCount;

  factory DashboardSummary.fromJson(Map<String, dynamic> json) =>
      DashboardSummary(
        totalTransactions: json['total_transactions'] as int,
        approveCount: json['approve_count'] as int,
        reviewCount: json['review_count'] as int,
        blockCount: json['block_count'] as int,
        untriagedReviewCount: json['untriaged_review_count'] as int,
        openCasesCount: json['open_cases_count'] as int,
      );
}

class CaseNote {
  const CaseNote({
    required this.id,
    required this.caseId,
    required this.authorSub,
    required this.authorRole,
    required this.body,
    required this.createdAtUtc,
  });

  final String id;
  final String caseId;
  final String authorSub;
  final String authorRole;
  final String body;
  final String createdAtUtc;

  factory CaseNote.fromJson(Map<String, dynamic> json) => CaseNote(
        id: json['id'] as String,
        caseId: json['case_id'] as String,
        authorSub: json['author_sub'] as String,
        authorRole: json['author_role'] as String,
        body: json['body'] as String,
        createdAtUtc: json['created_at_utc'] as String,
      );
}

class AnalystCaseDetail {
  const AnalystCaseDetail({
    required this.id,
    required this.transactionId,
    required this.status,
    required this.openedBySub,
    required this.openedByRole,
    required this.escalationReason,
    required this.resolutionRationale,
    required this.resolvedBySub,
    required this.resolvedByRole,
    required this.createdAtUtc,
    required this.updatedAtUtc,
    required this.resolvedAtUtc,
    required this.transaction,
    required this.notes,
  });

  final String id;
  final String transactionId;
  final String status;
  final String openedBySub;
  final String openedByRole;
  final String? escalationReason;
  final String? resolutionRationale;
  final String? resolvedBySub;
  final String? resolvedByRole;
  final String createdAtUtc;
  final String updatedAtUtc;
  final String? resolvedAtUtc;
  final TransactionVerdict? transaction;
  final List<CaseNote> notes;

  factory AnalystCaseDetail.fromJson(Map<String, dynamic> json) =>
      AnalystCaseDetail(
        id: json['id'] as String,
        transactionId: json['transaction_id'] as String,
        status: json['status'] as String,
        openedBySub: json['opened_by_sub'] as String,
        openedByRole: json['opened_by_role'] as String,
        escalationReason: json['escalation_reason'] as String?,
        resolutionRationale: json['resolution_rationale'] as String?,
        resolvedBySub: json['resolved_by_sub'] as String?,
        resolvedByRole: json['resolved_by_role'] as String?,
        createdAtUtc: json['created_at_utc'] as String,
        updatedAtUtc: json['updated_at_utc'] as String,
        resolvedAtUtc: json['resolved_at_utc'] as String?,
        transaction: json['transaction'] == null
            ? null
            : TransactionVerdict.fromJson(
                json['transaction'] as Map<String, dynamic>,
              ),
        notes: ((json['notes'] as List<dynamic>?) ?? [])
            .map((e) => CaseNote.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class CopilotSummary {
  const CopilotSummary({
    required this.caseId,
    required this.lang,
    required this.summary,
    required this.verificationChecklist,
    required this.source,
    required this.disclaimer,
  });

  final String caseId;
  final String lang;
  final String summary;
  final List<String> verificationChecklist;
  final String source;
  final String disclaimer;

  factory CopilotSummary.fromJson(Map<String, dynamic> json) => CopilotSummary(
        caseId: json['case_id'] as String,
        lang: json['lang'] as String,
        summary: json['summary'] as String,
        verificationChecklist:
            (json['verification_checklist'] as List<dynamic>)
                .map((e) => e as String)
                .toList(),
        source: json['source'] as String,
        disclaimer: json['disclaimer'] as String,
      );
}
