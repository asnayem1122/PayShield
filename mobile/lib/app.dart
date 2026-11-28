// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core/config.dart';
import 'repositories/payshield_api_client.dart';
import 'routing/app_router.dart';
import 'theme/sentinel_theme.dart';
import 'viewmodels/auth_viewmodel.dart';
import 'viewmodels/case_workspace_viewmodel.dart';
import 'viewmodels/evaluator_viewmodel.dart';
import 'viewmodels/queue_viewmodel.dart';
import 'viewmodels/verdict_detail_viewmodel.dart';

class PayShieldApp extends StatefulWidget {
  const PayShieldApp({super.key, this.apiOverride});

  final PayShieldApi? apiOverride;

  @override
  State<PayShieldApp> createState() => _PayShieldAppState();
}

class _PayShieldAppState extends State<PayShieldApp> {
  late final AuthViewModel _authViewModel;
  late final PayShieldApi _api;
  late final QueueViewModel _queueViewModel;
  late final EvaluatorViewModel _evaluatorViewModel;
  late final VerdictDetailViewModel _verdictDetailViewModel;
  late final CaseWorkspaceViewModel _caseWorkspaceViewModel;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _authViewModel = AuthViewModel(apiProvider: () => _api);
    _api = widget.apiOverride ??
        HttpPayShieldApi(
          baseUrl: AppConfig.apiBaseUrl,
          tokenProvider: () => _authViewModel.token,
          onUnauthorized: _authViewModel.logout,
        );
    _queueViewModel = QueueViewModel(api: _api);
    _evaluatorViewModel = EvaluatorViewModel(api: _api);
    _verdictDetailViewModel = VerdictDetailViewModel(api: _api);
    _caseWorkspaceViewModel = CaseWorkspaceViewModel(api: _api);

    _authViewModel.onSessionReset = () {
      _queueViewModel.reset();
      _evaluatorViewModel.reset();
      _verdictDetailViewModel.reset();
      _caseWorkspaceViewModel.reset();
    };

    _router = buildAppRouter(
      authViewModel: _authViewModel,
      queueViewModel: _queueViewModel,
      evaluatorViewModel: _evaluatorViewModel,
      verdictDetailViewModel: _verdictDetailViewModel,
      caseWorkspaceViewModel: _caseWorkspaceViewModel,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'PayShield — Precision Sentinel',
      theme: buildPrecisionSentinelTheme(),
      routerConfig: _router,
      debugShowCheckedModeBanner: false,
    );
  }
}
