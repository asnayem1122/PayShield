// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/bdt_utils.dart';
import '../theme/sentinel_theme.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/case_workspace_viewmodel.dart';
import '../viewmodels/queue_viewmodel.dart';
import '../viewmodels/verdict_detail_viewmodel.dart';
import '../widgets/sentinel_badges.dart';
import 'case_workspace_screen.dart';
import 'verdict_detail_screen.dart';

class QueueScreen extends StatefulWidget {
  const QueueScreen({
    super.key,
    required this.queueViewModel,
    required this.detailViewModel,
    required this.caseViewModel,
    required this.authViewModel,
  });

  final QueueViewModel queueViewModel;
  final VerdictDetailViewModel detailViewModel;
  final CaseWorkspaceViewModel caseViewModel;
  final AuthViewModel authViewModel;

  @override
  State<QueueScreen> createState() => _QueueScreenState();
}

class _QueueScreenState extends State<QueueScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.queueViewModel.refresh();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 840;
        return ListenableBuilder(
          listenable: widget.queueViewModel,
          builder: (context, _) {
            final listPane = _buildQueuePane(context, isWide: isWide);
            if (!isWide) return listPane;

            final selectedId = widget.queueViewModel.selectedTransactionId;
            final selectedCaseId = widget.queueViewModel.selectedCaseId;

            Widget rightPane;
            if (selectedCaseId != null) {
              rightPane = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: const BoxDecoration(
                      color: SentinelColors.surfaceCard,
                      border: Border(
                        bottom: BorderSide(color: SentinelColors.borderSubtle),
                      ),
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () =>
                            widget.queueViewModel.selectCase(null),
                        icon: const Icon(Icons.arrow_back, size: 18),
                        label: const Text('Back to Verdict'),
                      ),
                    ),
                  ),
                  Expanded(
                    child: CaseWorkspaceScreen(
                      caseId: selectedCaseId,
                      viewModel: widget.caseViewModel,
                      authViewModel: widget.authViewModel,
                      embedded: true,
                    ),
                  ),
                ],
              );
            } else if (selectedId != null) {
              rightPane = VerdictDetailScreen(
                transactionId: selectedId,
                viewModel: widget.detailViewModel,
                authViewModel: widget.authViewModel,
                embedded: true,
                onCaseOpened: (caseId) =>
                    widget.queueViewModel.selectCase(caseId),
              );
            } else {
              rightPane = const Center(
                child: Text(
                  'Select a transaction to inspect verdict & 0..1 case.',
                  style: TextStyle(color: SentinelColors.inkSecondary),
                ),
              );
            }

            return Row(
              children: [
                Expanded(flex: 5, child: listPane),
                const VerticalDivider(
                  width: 1,
                  color: SentinelColors.borderSubtle,
                ),
                Expanded(flex: 6, child: rightPane),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildQueuePane(BuildContext context, {required bool isWide}) {
    final summary = widget.queueViewModel.summary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (summary != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _KpiChip(
                  label: 'APPROVE',
                  count: summary.approveCount,
                  bg: SentinelColors.emeraldBadgeBg,
                  fg: SentinelColors.emeraldBadgeFg,
                ),
                _KpiChip(
                  label: 'REVIEW (${summary.untriagedReviewCount} Untriaged)',
                  count: summary.reviewCount,
                  bg: SentinelColors.amberBadgeBg,
                  fg: SentinelColors.amberBadgeFg,
                ),
                _KpiChip(
                  label: 'BLOCK',
                  count: summary.blockCount,
                  bg: SentinelColors.crimsonBadgeBg,
                  fg: SentinelColors.crimsonBadgeFg,
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              labelText: 'Filter by Account ID',
              hintText: 'e.g. ACC-BD-1002',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchCtrl.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear account filter',
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchCtrl.clear();
                        widget.queueViewModel.setAccountQuery('');
                      },
                    ),
            ),
            onSubmitted: widget.queueViewModel.setAccountQuery,
            onChanged: (value) {
              setState(() {});
              if (value.isEmpty) {
                widget.queueViewModel.setAccountQuery('');
              }
            },
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              _filterChip('All', QueueFilter.all),
              const SizedBox(width: 8),
              _filterChip('Untriaged REVIEW', QueueFilter.untriagedReview),
              const SizedBox(width: 8),
              _filterChip('REVIEW', QueueFilter.review),
              const SizedBox(width: 8),
              _filterChip('BLOCK', QueueFilter.block),
              const SizedBox(width: 8),
              _filterChip('APPROVE', QueueFilter.approve),
            ],
          ),
        ),
        if (widget.queueViewModel.isLoading)
          const LinearProgressIndicator()
        else if (widget.queueViewModel.errorMessage != null)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              widget.queueViewModel.errorMessage!,
              style: const TextStyle(color: SentinelColors.crimsonDanger),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: widget.queueViewModel.refresh,
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: widget.queueViewModel.items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final tx = widget.queueViewModel.items[index];
                final selected =
                    isWide && widget.queueViewModel.selectedTransactionId == tx.id;
                return Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(
                      color: selected
                          ? SentinelColors.emeraldPrimary
                          : SentinelColors.borderSubtle,
                      width: selected ? 1.5 : 1,
                    ),
                  ),
                  child: ListTile(
                    onTap: () {
                      if (isWide) {
                        widget.queueViewModel.selectTransaction(tx.id);
                      } else {
                        context.push('/transactions/${tx.id}');
                      }
                    },
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            formatBdt(tx.amountBdt),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        DecisionBadge(decision: tx.decision),
                      ],
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${tx.accountId} • Score ${tx.riskScore}/100',
                            style: const TextStyle(
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          if (tx.analystCase != null)
                            CaseStatusBadge(status: tx.analystCase!.status),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _filterChip(String label, QueueFilter filter) {
    final selected = widget.queueViewModel.filter == filter;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => widget.queueViewModel.setFilter(filter),
    );
  }
}

class _KpiChip extends StatelessWidget {
  const _KpiChip({
    required this.label,
    required this.count,
    required this.bg,
    required this.fg,
  });

  final String label;
  final int count;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: SentinelColors.borderSubtle),
      ),
      child: Text(
        '$label: $count',
        style: TextStyle(
          color: fg,
          fontWeight: FontWeight.w700,
          fontSize: 12,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
