// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/payshield_models.dart';
import '../screens/case_workspace_screen.dart';
import '../screens/evaluator_screen.dart';
import '../screens/login_screen.dart';
import '../screens/queue_screen.dart';
import '../screens/verdict_detail_screen.dart';
import '../theme/sentinel_theme.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/case_workspace_viewmodel.dart';
import '../viewmodels/evaluator_viewmodel.dart';
import '../viewmodels/queue_viewmodel.dart';
import '../viewmodels/verdict_detail_viewmodel.dart';
import '../widgets/sentinel_badges.dart';

GoRouter buildAppRouter({
  required AuthViewModel authViewModel,
  required QueueViewModel queueViewModel,
  required EvaluatorViewModel evaluatorViewModel,
  required VerdictDetailViewModel verdictDetailViewModel,
  required CaseWorkspaceViewModel caseWorkspaceViewModel,
}) {
  return GoRouter(
    initialLocation: '/queue',
    refreshListenable: authViewModel,
    redirect: (context, state) {
      final loggedIn = authViewModel.isAuthenticated;
      final onLogin = state.matchedLocation == '/login';
      if (!loggedIn && !onLogin) return '/login';
      if (loggedIn && onLogin) return '/queue';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => LoginScreen(authViewModel: authViewModel),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _SentinelShell(
            navigationShell: navigationShell,
            authViewModel: authViewModel,
          );
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/queue',
                builder: (context, state) => QueueScreen(
                  queueViewModel: queueViewModel,
                  detailViewModel: verdictDetailViewModel,
                  caseViewModel: caseWorkspaceViewModel,
                  authViewModel: authViewModel,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/evaluate',
                builder: (context, state) => EvaluatorScreen(
                  viewModel: evaluatorViewModel,
                  onEvaluated: queueViewModel.refresh,
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/transactions/:id',
        builder: (context, state) => VerdictDetailScreen(
          transactionId: state.pathParameters['id']!,
          viewModel: verdictDetailViewModel,
          authViewModel: authViewModel,
        ),
      ),
      GoRoute(
        path: '/cases/:caseId',
        builder: (context, state) => CaseWorkspaceScreen(
          caseId: state.pathParameters['caseId']!,
          viewModel: caseWorkspaceViewModel,
          authViewModel: authViewModel,
        ),
      ),
    ],
  );
}

class _SentinelShell extends StatelessWidget {
  const _SentinelShell({
    required this.navigationShell,
    required this.authViewModel,
  });

  final StatefulNavigationShell navigationShell;
  final AuthViewModel authViewModel;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final useRail = width >= 600;
    final extendedRail = width >= 840;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'PayShield — Precision Sentinel',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
        actions: [
          if (authViewModel.currentRole != null) ...[
            RoleBadge(role: authViewModel.currentRole!),
            const SizedBox(width: 8),
            PopupMenuButton<String>(
              tooltip: 'Role & Session',
              icon: const Icon(Icons.swap_horiz_outlined),
              onSelected: (value) {
                if (value == 'analyst') {
                  authViewModel.loginAs(UserRole.fraudAnalyst);
                } else if (value == 'ops') {
                  authViewModel.loginAs(UserRole.opsLead);
                } else {
                  authViewModel.logout();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'analyst',
                  child: Text('Switch to Fraud Analyst'),
                ),
                PopupMenuItem(
                  value: 'ops',
                  child: Text('Switch to Ops Lead'),
                ),
                PopupMenuDivider(),
                PopupMenuItem(value: 'logout', child: Text('Sign Out')),
              ],
            ),
          ],
        ],
      ),
      body: useRail
          ? Row(
              children: [
                NavigationRail(
                  extended: extendedRail,
                  backgroundColor: SentinelColors.surfaceCard,
                  selectedIndex: navigationShell.currentIndex,
                  onDestinationSelected: navigationShell.goBranch,
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.inbox_outlined),
                      selectedIcon: Icon(Icons.inbox),
                      label: Text('Risk Queue'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.analytics_outlined),
                      selectedIcon: Icon(Icons.analytics),
                      label: Text('Evaluator'),
                    ),
                  ],
                ),
                const VerticalDivider(
                  width: 1,
                  color: SentinelColors.borderSubtle,
                ),
                Expanded(child: navigationShell),
              ],
            )
          : navigationShell,
      bottomNavigationBar: useRail
          ? null
          : NavigationBar(
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: navigationShell.goBranch,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.inbox_outlined),
                  selectedIcon: Icon(Icons.inbox),
                  label: 'Queue',
                ),
                NavigationDestination(
                  icon: Icon(Icons.analytics_outlined),
                  selectedIcon: Icon(Icons.analytics),
                  label: 'Evaluate',
                ),
              ],
            ),
    );
  }
}
