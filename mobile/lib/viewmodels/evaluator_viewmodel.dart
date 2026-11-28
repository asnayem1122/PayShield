import 'package:flutter/foundation.dart';

import '../core/bdt_utils.dart';
import '../models/payshield_models.dart';
import '../repositories/payshield_api_client.dart';

class EvaluatorViewModel extends ChangeNotifier {
  EvaluatorViewModel({required this.api});

  final PayShieldApi api;

  bool _isSubmitting = false;
  String? _errorMessage;
  TransactionVerdict? _lastVerdict;

  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  TransactionVerdict? get lastVerdict => _lastVerdict;

  Future<TransactionVerdict?> submit({
    required String idempotencyKey,
    required String accountId,
    required String deviceId,
    required String counterpartyId,
    required String amountBdt,
    required String txTimestamp,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final verdict = await api.evaluateTransaction(
        idempotencyKey: idempotencyKey.trim(),
        accountId: accountId.trim(),
        deviceId: deviceId.trim(),
        counterpartyId: counterpartyId.trim(),
        amountBdt: normalizeBdt2dp(amountBdt),
        txTimestamp: txTimestamp.trim(),
      );
      _lastVerdict = verdict;
      return verdict;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (e) {
      _errorMessage = 'Evaluation failed: $e';
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  void reset() {
    _isSubmitting = false;
    _errorMessage = null;
    _lastVerdict = null;
    notifyListeners();
  }
}
