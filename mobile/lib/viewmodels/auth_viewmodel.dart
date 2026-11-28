import 'package:flutter/foundation.dart';

import '../models/payshield_models.dart';
import '../repositories/payshield_api_client.dart';

class AuthViewModel extends ChangeNotifier {
  AuthViewModel({required this.apiProvider});

  final PayShieldApi Function() apiProvider;
  VoidCallback? onSessionReset;

  AuthSession? _session;
  bool _isLoading = false;
  String? _errorMessage;

  AuthSession? get session => _session;
  AuthUser? get user => _session?.user;
  bool get isAuthenticated => _session != null;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  UserRole? get currentRole => _session?.user.role;
  String? get token => _session?.accessToken;

  Future<bool> loginAs(UserRole role) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final newSession = await apiProvider().demoLogin(role);
      _session = newSession;
      onSessionReset?.call();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (e) {
      _errorMessage = 'Connection error: $e';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void logout() {
    if (_session == null) return;
    _session = null;
    _errorMessage = null;
    onSessionReset?.call();
    notifyListeners();
  }
}
