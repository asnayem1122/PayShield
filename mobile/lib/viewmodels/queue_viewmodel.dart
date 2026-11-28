import 'package:flutter/foundation.dart';

import '../models/payshield_models.dart';
import '../repositories/payshield_api_client.dart';

enum QueueFilter { all, untriagedReview, review, block, approve }

class QueueViewModel extends ChangeNotifier {
  QueueViewModel({required this.api});

  final PayShieldApi api;

  DashboardSummary? _summary;
  List<TransactionVerdict> _items = [];
  int _total = 0;
  QueueFilter _filter = QueueFilter.all;
  String _accountQuery = '';
  String? _selectedTransactionId;
  bool _isLoading = false;
  String? _errorMessage;

  DashboardSummary? get summary => _summary;
  List<TransactionVerdict> get items => _items;
  int get total => _total;
  QueueFilter get filter => _filter;
  String get accountQuery => _accountQuery;
  String? get selectedTransactionId => _selectedTransactionId;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  void selectTransaction(String? id) {
    _selectedTransactionId = id;
    notifyListeners();
  }

  Future<void> setFilter(QueueFilter filter) async {
    _filter = filter;
    await refresh();
  }

  Future<void> setAccountQuery(String query) async {
    _accountQuery = query;
    await refresh();
  }

  Future<void> refresh() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      Decision? decision;
      var untriagedOnly = false;
      switch (_filter) {
        case QueueFilter.all:
          break;
        case QueueFilter.untriagedReview:
          untriagedOnly = true;
        case QueueFilter.review:
          decision = Decision.review;
        case QueueFilter.block:
          decision = Decision.block;
        case QueueFilter.approve:
          decision = Decision.approve;
      }
      final results = await Future.wait([
        api.getDashboardSummary(),
        api.listTransactions(
          limit: 50,
          offset: 0,
          decision: decision,
          untriagedOnly: untriagedOnly,
          accountId: _accountQuery.isEmpty ? null : _accountQuery,
        ),
      ]);
      _summary = results[0] as DashboardSummary;
      final page = results[1] as TransactionListPage;
      _items = page.items;
      _total = page.total;
    } on ApiException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = 'Failed to load queue: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void reset() {
    _summary = null;
    _items = [];
    _total = 0;
    _filter = QueueFilter.all;
    _accountQuery = '';
    _selectedTransactionId = null;
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }
}
