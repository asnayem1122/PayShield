// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/payshield_models.dart';
import '../theme/sentinel_theme.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/case_workspace_viewmodel.dart';
import '../widgets/sentinel_badges.dart';

class CaseWorkspaceScreen extends StatefulWidget {
  const CaseWorkspaceScreen({
    super.key,
    required this.caseId,
    required this.viewModel,
    required this.authViewModel,
    this.embedded = false,
  });

  final String caseId;
  final CaseWorkspaceViewModel viewModel;
  final AuthViewModel authViewModel;
  final bool embedded;

  @override
  State<CaseWorkspaceScreen> createState() => _CaseWorkspaceScreenState();
}

class _CaseWorkspaceScreenState extends State<CaseWorkspaceScreen> {
  final _noteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.viewModel.load(widget.caseId);
    });
  }

  @override
  void didUpdateWidget(covariant CaseWorkspaceScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.caseId != widget.caseId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.viewModel.load(widget.caseId);
      });
    }
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _promptResolve(String targetStatus) async {
    final controller = TextEditingController();
    final rationale = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Resolve as $targetStatus'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Mandatory resolution rationale',
            hintText: 'Document verification outcome...',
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
            child: const Text('Confirm Resolution'),
          ),
        ],
      ),
    );
    if (rationale != null && rationale.isNotEmpty) {
      await widget.viewModel.resolveCase(
        status: targetStatus,
        rationale: rationale,
      );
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
        final detail = widget.viewModel.caseDetail;
        if (detail == null) {
          return Center(
            child: Text(widget.viewModel.errorMessage ?? 'Case not found.'),
          );
        }

        final isOpsLead = widget.authViewModel.currentRole == UserRole.opsLead;
        final txDecision = detail.transaction?.decision ?? Decision.review;
        final canResolve =
            txDecision == Decision.review || isOpsLead;
        final copilot = widget.viewModel.copilotSummary;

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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          CaseStatusBadge(status: detail.status),
                          if (detail.transaction != null)
                            DecisionBadge(decision: detail.transaction!.decision),
                          Text(
                            'Opened by ${detail.openedBySub}',
                            style: const TextStyle(
                              color: SentinelColors.inkSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (detail.status == 'OPEN')
                        FilledButton.icon(
                          onPressed: widget.viewModel.isMutating
                              ? null
                              : widget.viewModel.startReview,
                          icon: const Icon(Icons.play_arrow_outlined),
                          label: const Text('Start Review (IN_REVIEW)'),
                        )
                      else if (detail.status == 'IN_REVIEW')
                        if (!canResolve)
                          const OutlinedButton(
                            onPressed: null,
                            child: Text(
                              'Ops Lead Required to Resolve BLOCK/APPROVE Case',
                            ),
                          )
                        else
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              FilledButton(
                                onPressed: widget.viewModel.isMutating
                                    ? null
                                    : () => _promptResolve('RESOLVED_SAFE'),
                                child: const Text('Resolve Safe'),
                              ),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: SentinelColors.crimsonDanger,
                                ),
                                onPressed: widget.viewModel.isMutating
                                    ? null
                                    : () => _promptResolve('RESOLVED_FRAUD'),
                                child: const Text('Resolve Fraud'),
                              ),
                            ],
                          )
                      else if (detail.resolutionRationale != null)
                        Text(
                          'Resolution Rationale: ${detail.resolutionRationale}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Read-Only AI Copilot Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Read-Only AI Copilot',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(value: 'en', label: Text('EN')),
                              ButtonSegment(value: 'bn', label: Text('BN')),
                            ],
                            selected: {widget.viewModel.copilotLang},
                            onSelectionChanged: (s) =>
                                widget.viewModel.setCopilotLang(s.first),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: widget.viewModel.isLoadingCopilot
                            ? null
                            : widget.viewModel.generateCopilotSummary,
                        icon: const Icon(Icons.summarize_outlined),
                        label: const Text('Generate Evidence Summary'),
                      ),
                      if (copilot != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: SentinelColors.amberBadgeBg,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Source: ${copilot.source}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: SentinelColors.amberBadgeFg,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(copilot.summary),
                        const SizedBox(height: 8),
                        ...copilot.verificationChecklist.map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text('• $item'),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          copilot.disclaimer,
                          style: const TextStyle(
                            fontSize: 12,
                            color: SentinelColors.inkSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Append-Only Notes Timeline
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Analyst Notes',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      if (detail.notes.isEmpty)
                        const Text(
                          'No notes yet.',
                          style: TextStyle(color: SentinelColors.inkSecondary),
                        )
                      else
                        ...detail.notes.map(
                          (n) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(n.body),
                            subtitle: Text(
                              '${n.authorSub} (${n.authorRole}) • ${n.createdAtUtc}',
                            ),
                          ),
                        ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _noteController,
                              decoration: const InputDecoration(
                                hintText: 'Add investigation note...',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: widget.viewModel.isMutating
                                ? null
                                : () async {
                                    final text = _noteController.text;
                                    if (await widget.viewModel.addNote(text)) {
                                      _noteController.clear();
                                    }
                                  },
                            child: const Text('Add'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: const Text('Analyst Case Workspace')),
      body: body,
    );
  }
}
