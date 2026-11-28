import 'package:flutter/foundation.dart';

import '../models/payshield_models.dart';
import '../repositories/payshield_api_client.dart';

class VerdictDetailViewModel extends ChangeNotifier {
  VerdictDetailViewModel({required this.api});

  final PayShieldApi api;

  TransactionVerdict? _verdict;
  bool _isLoading = false;
  bool _isOpeningCase = false;
  String? _errorMessage;

  TransactionVerdict? get verdict => _verdict;
  bool get isLoading => _isLoading;
  bool get isOpeningCase => _isOpeningCase;
  String? get errorMessage => _errorMessage;

  Future<void> load(String transactionId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _verdict = await api.getTransaction(transactionId);
    } on ApiException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = 'Failed to load transaction: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<AnalystCaseDetail?> openCase({
    required String transactionId,
    String? escalationReason,
  }) async {
    _isOpeningCase = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final created = await api.openCase(
        transactionId: transactionId,
        escalationReason: escalationReason,
      );
      _verdict = await api.getTransaction(transactionId);
      return created;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (e) {
      _errorMessage = 'Failed to open case: $e';
      return null;
    } finally {
      _isOpeningCase = false;
      notifyListeners();
    }
  }

  void reset() {
    _verdict = null;
    _isLoading = false;
    _isOpeningCase = false;
    _errorMessage = null;
    notifyListeners();
  }
}
