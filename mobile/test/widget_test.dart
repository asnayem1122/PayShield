// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:payshield_mobile/app.dart';
import 'package:payshield_mobile/models/payshield_models.dart';
import 'package:payshield_mobile/repositories/payshield_api_client.dart';
import 'package:payshield_mobile/screens/case_workspace_screen.dart';
import 'package:payshield_mobile/screens/verdict_detail_screen.dart';
import 'package:payshield_mobile/theme/sentinel_theme.dart';
import 'package:payshield_mobile/viewmodels/auth_viewmodel.dart';
import 'package:payshield_mobile/viewmodels/case_workspace_viewmodel.dart';
import 'package:payshield_mobile/viewmodels/verdict_detail_viewmodel.dart';

class _FakePayShieldApi implements PayShieldApi {
  _FakePayShieldApi();

  String _caseStatus = 'OPEN';
  final List<CaseNote> _notes = [];

  final _txApprove = const TransactionVerdict(
    id: 'tx-approve',
    idempotencyKey: 'k-1',
    accountId: 'ACC-1',
    deviceId: 'DEV-1',
    counterpartyId: 'CP-1',
    amountBdt: '4500.00',
    txTimestampUtc: '2026-11-20T04:00:00.000000Z',
    txTimestampDhaka: '2026-11-20T10:00:00+06:00',
    riskScore: 0,
    decision: Decision.approve,
    rulesetVersion: 'HEURISTIC_RULES_V1',
    triggeredRules: [],
    analystCase: null,
    createdAtUtc: '2026-11-20T04:00:00.000000Z',
  );

  final _txBlock = const TransactionVerdict(
    id: 'tx-block',
    idempotencyKey: 'k-2',
    accountId: 'ACC-3',
    deviceId: 'DEV-9',
    counterpartyId: 'CP-9',
    amountBdt: '100000.00',
    txTimestampUtc: '2026-11-19T20:10:00.000000Z',
    txTimestampDhaka: '2026-11-20T02:10:00+06:00',
    riskScore: 100,
    decision: Decision.block,
    rulesetVersion: 'HEURISTIC_RULES_V1',
    triggeredRules: [
      TriggeredRule(code: 'AMT_HIGH', weight: 42, reason: 'High amount'),
    ],
    analystCase: AnalystCaseSummary(
      id: 'case-1',
      status: 'OPEN',
      openedBySub: 'demo-analyst',
      createdAtUtc: '2026-11-20T04:00:00.000000Z',
    ),
    createdAtUtc: '2026-11-20T04:00:00.000000Z',
  );

  @override
  Future<AuthSession> demoLogin(UserRole role) async => AuthSession(
        accessToken: 'tok-${role.apiValue}',
        expiresInSeconds: 28800,
        user: AuthUser(sub: 'demo-user', role: role),
      );

  @override
  Future<DashboardSummary> getDashboardSummary() async => const DashboardSummary(
        totalTransactions: 2,
        approveCount: 1,
        reviewCount: 0,
        blockCount: 1,
        untriagedReviewCount: 0,
        openCasesCount: 1,
      );

  @override
  Future<TransactionListPage> listTransactions({
    int limit = 50,
    int offset = 0,
    Decision? decision,
    bool untriagedOnly = false,
    String? accountId,
  }) async =>
      TransactionListPage(
        items: [_txApprove, _txBlock],
        total: 2,
        limit: limit,
        offset: offset,
      );

  @override
  Future<TransactionVerdict> getTransaction(String id) async =>
      id == 'tx-approve' ? _txApprove : _txBlock;

  @override
  Future<TransactionVerdict> evaluateTransaction({
    required String idempotencyKey,
    required String accountId,
    required String deviceId,
    required String counterpartyId,
    required String amountBdt,
    required String txTimestamp,
  }) async =>
      _txBlock;

  @override
  Future<AnalystCaseDetail> openCase({
    required String transactionId,
    String? escalationReason,
  }) async =>
      getCase('case-1');

  @override
  Future<AnalystCaseDetail> getCase(String caseId) async => AnalystCaseDetail(
        id: caseId,
        transactionId: _txBlock.id,
        status: _caseStatus,
        openedBySub: 'demo-analyst',
        openedByRole: 'FRAUD_ANALYST',
        escalationReason: null,
        resolutionRationale: null,
        resolvedBySub: null,
        resolvedByRole: null,
        createdAtUtc: '2026-11-20T04:00:00.000000Z',
        updatedAtUtc: '2026-11-20T04:00:00.000000Z',
        resolvedAtUtc: null,
        transaction: _txBlock,
        notes: List.of(_notes),
      );

  @override
  Future<AnalystCaseDetail> startReview(String caseId) async {
    _caseStatus = 'IN_REVIEW';
    return getCase(caseId);
  }

  @override
  Future<CaseNote> addCaseNote({
    required String caseId,
    required String body,
  }) async {
    final note = CaseNote(
      id: 'n-${_notes.length + 1}',
      caseId: caseId,
      authorSub: 'demo-analyst',
      authorRole: 'FRAUD_ANALYST',
      body: body,
      createdAtUtc: '2026-11-20T04:01:00.000000Z',
    );
    _notes.add(note);
    return note;
  }

  @override
  Future<AnalystCaseDetail> resolveCase({
    required String caseId,
    required String status,
    required String resolutionRationale,
  }) async {
    _caseStatus = status;
    return getCase(caseId);
  }

  @override
  Future<CopilotSummary> getCopilotSummary({
    required String caseId,
    required String lang,
  }) async =>
      CopilotSummary(
        caseId: caseId,
        lang: lang,
        summary: lang == 'bn' ? 'বাংলা সারসংক্ষেপ' : 'English summary',
        verificationChecklist: const ['Check device'],
        source: 'deterministic_fallback',
        disclaimer: 'Read-only evidence summary.',
      );
}

void main() {
  testWidgets('Demo Login Gate signs in and renders Risk Queue + Role Badge',
      (tester) async {
    final api = _FakePayShieldApi();
    await tester.pumpWidget(PayShieldApp(apiOverride: api));
    await tester.pumpAndSettle();

    expect(find.text('Sign in as Fraud Analyst'), findsOneWidget);
    expect(find.text('Sign in as Ops Lead'), findsOneWidget);

    await tester.tap(find.text('Sign in as Fraud Analyst'));
    await tester.pumpAndSettle();

    expect(find.text('FRAUD_ANALYST'), findsOneWidget);
    expect(find.text('BDT 4,500.00'), findsOneWidget);
    expect(find.text('BDT 100,000.00'), findsOneWidget);
  });

  testWidgets('Verdict Detail separates score vs decision and gates APPROVE case',
      (tester) async {
    final api = _FakePayShieldApi();
    final authVm = AuthViewModel(apiProvider: () => api);
    await authVm.loginAs(UserRole.fraudAnalyst);
    final detailVm = VerdictDetailViewModel(api: api);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildPrecisionSentinelTheme(),
        home: VerdictDetailScreen(
          transactionId: 'tx-approve',
          viewModel: detailVm,
          authViewModel: authVm,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('0 / 100'), findsOneWidget);
    expect(find.text('APPROVE'), findsOneWidget);
    expect(find.text('Ops Lead Required for APPROVE Audit Case'), findsOneWidget);
  });

  testWidgets('Case Workspace enforces RBAC on BLOCK and renders EN/BN Copilot',
      (tester) async {
    final api = _FakePayShieldApi();
    final authVm = AuthViewModel(apiProvider: () => api);
    await authVm.loginAs(UserRole.fraudAnalyst);
    final caseVm = CaseWorkspaceViewModel(api: api);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildPrecisionSentinelTheme(),
        home: CaseWorkspaceScreen(
          caseId: 'case-1',
          viewModel: caseVm,
          authViewModel: authVm,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Start Review (OPEN -> IN_REVIEW)
    await tester.tap(find.text('Start Review (IN_REVIEW)'));
    await tester.pumpAndSettle();

    // Fraud Analyst cannot resolve BLOCK case
    expect(
      find.text('Ops Lead Required to Resolve BLOCK/APPROVE Case'),
      findsOneWidget,
    );

    // Invoke Copilot EN
    await tester.tap(find.text('Generate Evidence Summary'));
    await tester.pumpAndSettle();
    expect(find.text('Source: deterministic_fallback'), findsOneWidget);
    expect(find.text('English summary'), findsOneWidget);
  });

  testWidgets('Desktop >=840dp Queue renders account search and split-pane case swap',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final api = _FakePayShieldApi();
    await tester.pumpWidget(PayShieldApp(apiOverride: api));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign in as Fraud Analyst'));
    await tester.pumpAndSettle();

    // Account ID search field is visible
    expect(find.text('Filter by Account ID'), findsOneWidget);

    // Select BLOCK transaction on left pane -> VerdictDetail appears in right pane
    await tester.tap(find.text('BDT 100,000.00'));
    await tester.pumpAndSettle();
    expect(find.text('View Case Workspace (OPEN)'), findsOneWidget);

    // Click View Case Workspace -> swaps right pane to CaseWorkspace with Back to Verdict
    await tester.tap(find.text('View Case Workspace (OPEN)'));
    await tester.pumpAndSettle();
    expect(find.text('Back to Verdict'), findsOneWidget);
    expect(find.text('Start Review (IN_REVIEW)'), findsOneWidget);

    // Back to Verdict returns to VerdictDetail in right pane
    await tester.tap(find.text('Back to Verdict'));
    await tester.pumpAndSettle();
    expect(find.text('View Case Workspace (OPEN)'), findsOneWidget);
  });
}
