import 'package:flutter/foundation.dart';

import '../models/payshield_models.dart';
import '../repositories/payshield_api_client.dart';

class CaseWorkspaceViewModel extends ChangeNotifier {
  CaseWorkspaceViewModel({required this.api});

  final PayShieldApi api;

  AnalystCaseDetail? _caseDetail;
  CopilotSummary? _copilotSummary;
  String _copilotLang = 'en';
  bool _isLoading = false;
  bool _isMutating = false;
  bool _isLoadingCopilot = false;
  String? _errorMessage;

  AnalystCaseDetail? get caseDetail => _caseDetail;
  CopilotSummary? get copilotSummary => _copilotSummary;
  String get copilotLang => _copilotLang;
  bool get isLoading => _isLoading;
  bool get isMutating => _isMutating;
  bool get isLoadingCopilot => _isLoadingCopilot;
  String? get errorMessage => _errorMessage;

  Future<void> load(String caseId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _caseDetail = await api.getCase(caseId);
    } on ApiException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = 'Failed to load case: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> startReview() async {
    final current = _caseDetail;
    if (current == null) return false;
    _isMutating = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _caseDetail = await api.startReview(current.id);
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } finally {
      _isMutating = false;
      notifyListeners();
    }
  }

  Future<bool> addNote(String body) async {
    final current = _caseDetail;
    if (current == null || body.trim().isEmpty) return false;
    _isMutating = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await api.addCaseNote(caseId: current.id, body: body.trim());
      _caseDetail = await api.getCase(current.id);
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } finally {
      _isMutating = false;
      notifyListeners();
    }
  }

  Future<bool> resolveCase({
    required String status,
    required String rationale,
  }) async {
    final current = _caseDetail;
    if (current == null) return false;
    _isMutating = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _caseDetail = await api.resolveCase(
        caseId: current.id,
        status: status,
        resolutionRationale: rationale.trim(),
      );
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } finally {
      _isMutating = false;
      notifyListeners();
    }
  }

  void setCopilotLang(String lang) {
    _copilotLang = lang;
    notifyListeners();
  }

  Future<void> generateCopilotSummary() async {
    final current = _caseDetail;
    if (current == null) return;
    _isLoadingCopilot = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _copilotSummary = await api.getCopilotSummary(
        caseId: current.id,
        lang: _copilotLang,
      );
    } on ApiException catch (e) {
      _errorMessage = e.message;
    } finally {
      _isLoadingCopilot = false;
      notifyListeners();
    }
  }

  void reset() {
    _caseDetail = null;
    _copilotSummary = null;
    _copilotLang = 'en';
    _isLoading = false;
    _isMutating = false;
    _isLoadingCopilot = false;
    _errorMessage = null;
    notifyListeners();
  }
}
