// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/bdt_utils.dart';
import '../models/payshield_models.dart';
import '../theme/sentinel_theme.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/verdict_detail_viewmodel.dart';
import '../widgets/sentinel_badges.dart';

class VerdictDetailScreen extends StatefulWidget {
  const VerdictDetailScreen({
    super.key,
    required this.transactionId,
    required this.viewModel,
    required this.authViewModel,
    this.embedded = false,
    this.onCaseOpened,
  });

  final String transactionId;
  final VerdictDetailViewModel viewModel;
  final AuthViewModel authViewModel;
  final bool embedded;
  final ValueChanged<String>? onCaseOpened;

  @override
  State<VerdictDetailScreen> createState() => _VerdictDetailScreenState();
}

class _VerdictDetailScreenState extends State<VerdictDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.viewModel.load(widget.transactionId);
    });
  }

  @override
  void didUpdateWidget(covariant VerdictDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.transactionId != widget.transactionId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.viewModel.load(widget.transactionId);
      });
    }
  }

  Future<void> _handleOpenCase(TransactionVerdict verdict) async {
    String? escalationReason;
    if (verdict.decision == Decision.approve) {
      final controller = TextEditingController();
      escalationReason = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Post-Hoc Audit Escalation'),
          content: TextField(
            controller: controller,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Mandatory escalation reason',
              hintText: 'Why is this APPROVE transaction being audited?',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (controller.text.trim().isNotEmpty) {
                  Navigator.of(ctx).pop(controller.text.trim());
                }
              },
              child: const Text('Open Audit Case'),
            ),
          ],
        ),
      );
      if (escalationReason == null || escalationReason.isEmpty) return;
    }

    final created = await widget.viewModel.openCase(
      transactionId: verdict.id,
      escalationReason: escalationReason,
    );
    if (!mounted || created == null) return;
    if (widget.onCaseOpened != null) {
      widget.onCaseOpened!(created.id);
    } else {
      context.push('/cases/${created.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final body = ListenableBuilder(
      listenable: Listenable.merge([widget.viewModel, widget.authViewModel]),
      builder: (context, _) {
        if (widget.viewModel.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }
        final verdict = widget.viewModel.verdict;
        if (verdict == null) {
          return Center(
            child: Text(
              widget.viewModel.errorMessage ?? 'Transaction not found.',
              style: const TextStyle(color: SentinelColors.inkSecondary),
            ),
          );
        }

        final isOpsLead = widget.authViewModel.currentRole == UserRole.opsLead;
        final canOpenApprove = isOpsLead;
        final existingCase = verdict.analystCase;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.viewModel.errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: SentinelColors.crimsonBadgeBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: SentinelColors.crimsonDanger),
                  ),
                  child: Text(
                    widget.viewModel.errorMessage!,
                    style: const TextStyle(color: SentinelColors.crimsonBadgeFg),
                  ),
                ),
              ],
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    spacing: 16,
                    runSpacing: 12,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      RiskScoreCard(
                        score: verdict.riskScore,
                        decision: verdict.decision,
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DecisionBadge(decision: verdict.decision),
                          const SizedBox(height: 8),
                          Text(
                            formatBdt(verdict.amountBdt),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: SentinelColors.inkPrimary,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Dhaka: ${verdict.txTimestampDhaka}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: SentinelColors.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Transaction Metadata',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: SentinelColors.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text('Account: ${verdict.accountId}'),
                      Text('Device: ${verdict.deviceId}'),
                      Text('Counterparty: ${verdict.counterpartyId}'),
                      Text('Ruleset: ${verdict.rulesetVersion}'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Triggered Heuristic Evidence',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: SentinelColors.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (verdict.triggeredRules.isEmpty)
                        const Text(
                          'No risk rules triggered.',
                          style: TextStyle(color: SentinelColors.inkSecondary),
                        )
                      else
                        ...verdict.triggeredRules.map(
                          (r) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: SentinelColors.amberBadgeBg,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    '+${r.weight}',
                                    style: const TextStyle(
                                      color: SentinelColors.amberBadgeFg,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        r.code,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        r.reason,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: SentinelColors.inkSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (existingCase != null)
                FilledButton.icon(
                  onPressed: () {
                    if (widget.onCaseOpened != null) {
                      widget.onCaseOpened!(existingCase.id);
                    } else {
                      context.push('/cases/${existingCase.id}');
                    }
                  },
                  icon: const Icon(Icons.folder_open_outlined),
                  label: Text('View Case Workspace (${existingCase.status})'),
                )
              else if (verdict.decision == Decision.approve && !canOpenApprove)
                OutlinedButton.icon(
                  onPressed: null,
                  icon: const Icon(Icons.lock_outline),
                  label: const Text('Ops Lead Required for APPROVE Audit Case'),
                )
              else
                FilledButton.icon(
                  onPressed: widget.viewModel.isOpeningCase
                      ? null
                      : () => _handleOpenCase(verdict),
                  icon: const Icon(Icons.add_task_outlined),
                  label: Text(
                    verdict.decision == Decision.approve
                        ? 'Open Post-Hoc Audit Case'
                        : 'Open AnalystCase',
                  ),
                ),
            ],
          ),
        );
      },
    );

    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: const Text('Risk Verdict Detail')),
      body: body,
    );
  }
}
