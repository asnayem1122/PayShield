// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/bdt_utils.dart';
import '../theme/sentinel_theme.dart';
import '../viewmodels/evaluator_viewmodel.dart';

class EvaluatorScreen extends StatefulWidget {
  const EvaluatorScreen({
    super.key,
    required this.viewModel,
    required this.onEvaluated,
  });

  final EvaluatorViewModel viewModel;
  final VoidCallback onEvaluated;

  @override
  State<EvaluatorScreen> createState() => _EvaluatorScreenState();
}

class _EvaluatorScreenState extends State<EvaluatorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _accountCtrl = TextEditingController(text: 'ACC-BD-1001');
  final _deviceCtrl = TextEditingController(text: 'DEV-A1');
  final _cpCtrl = TextEditingController(text: 'CP-M1');
  final _amountCtrl = TextEditingController(text: '49000.00');
  final _timestampCtrl = TextEditingController(
    text: formatDhakaIso(nowInDhaka()),
  );
  final _idemCtrl = TextEditingController(
    text: 'eval-${DateTime.now().millisecondsSinceEpoch}',
  );

  @override
  void dispose() {
    _accountCtrl.dispose();
    _deviceCtrl.dispose();
    _cpCtrl.dispose();
    _amountCtrl.dispose();
    _timestampCtrl.dispose();
    _idemCtrl.dispose();
    super.dispose();
  }

  void _applyPreset({
    required String account,
    required String device,
    required String cp,
    required String amount,
    required String timestamp,
  }) {
    setState(() {
      _accountCtrl.text = account;
      _deviceCtrl.text = device;
      _cpCtrl.text = cp;
      _amountCtrl.text = amount;
      _timestampCtrl.text = timestamp;
      _idemCtrl.text = 'eval-${DateTime.now().microsecondsSinceEpoch}';
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final verdict = await widget.viewModel.submit(
      idempotencyKey: _idemCtrl.text,
      accountId: _accountCtrl.text,
      deviceId: _deviceCtrl.text,
      counterpartyId: _cpCtrl.text,
      amountBdt: _amountCtrl.text,
      txTimestamp: _timestampCtrl.text,
    );
    if (!mounted || verdict == null) return;
    widget.onEvaluated();
    context.push('/transactions/${verdict.id}');
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListenableBuilder(
            listenable: widget.viewModel,
            builder: (context, _) {
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Transaction Evaluator',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: SentinelColors.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton(
                              onPressed: () => _applyPreset(
                                account: 'ACC-BD-1001',
                                device: 'DEV-A1',
                                cp: 'CP-M1',
                                amount: '5000.00',
                                timestamp: mostRecentPastOffHoursDhaka(),
                              ),
                              child: const Text('Preset: Off-Hours (APPROVE)'),
                            ),
                            OutlinedButton(
                              onPressed: () => _applyPreset(
                                account: 'ACC-BD-1001',
                                device: 'DEV-NEW-99',
                                cp: 'CP-M1',
                                amount: '49000.00',
                                timestamp: mostRecentPastOffHoursDhaka(),
                              ),
                              child: const Text('Preset: Structuring (REVIEW)'),
                            ),
                            OutlinedButton(
                              onPressed: () => _applyPreset(
                                account: 'ACC-BD-1001',
                                device: 'DEV-NEW-99',
                                cp: 'CP-NEW-99',
                                amount: '120000.00',
                                timestamp: mostRecentPastOffHoursDhaka(),
                              ),
                              child: const Text('Preset: High-Risk (BLOCK)'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        if (widget.viewModel.errorMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: SentinelColors.crimsonBadgeBg,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: SentinelColors.crimsonDanger,
                              ),
                            ),
                            child: Text(
                              widget.viewModel.errorMessage!,
                              style: const TextStyle(
                                color: SentinelColors.crimsonBadgeFg,
                              ),
                            ),
                          ),
                        ],
                        TextFormField(
                          controller: _accountCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Account ID',
                          ),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? 'Required' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _deviceCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Device ID',
                          ),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? 'Required' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _cpCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Counterparty ID',
                          ),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? 'Required' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _amountCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Amount (BDT)',
                            hintText: '49000.00',
                          ),
                          validator: validateBdtAmount,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _timestampCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Asia/Dhaka Timestamp (+06:00)',
                          ),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? 'Required' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _idemCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Idempotency Key',
                          ),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? 'Required' : null,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: widget.viewModel.isSubmitting
                              ? null
                              : _submit,
                          icon: const Icon(Icons.analytics_outlined),
                          label: Text(
                            widget.viewModel.isSubmitting
                                ? 'Evaluating...'
                                : 'Evaluate Transaction',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
