// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/payshield_models.dart';
import '../theme/sentinel_theme.dart';
import '../viewmodels/auth_viewmodel.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key, required this.authViewModel});

  final AuthViewModel authViewModel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ListenableBuilder(
              listenable: authViewModel,
              builder: (context, _) {
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: SentinelColors.emeraldBadgeBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: SentinelColors.emeraldAccent,
                                ),
                              ),
                              child: const Icon(
                                Icons.shield_outlined,
                                color: SentinelColors.emeraldBadgeFg,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'PayShield',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: SentinelColors.inkPrimary,
                                    ),
                                  ),
                                  Text(
                                    'Precision Sentinel — Fraud Operations Console',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: SentinelColors.inkSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'Select a demo role to authenticate via HS256 JWT:',
                          style: TextStyle(
                            fontSize: 14,
                            color: SentinelColors.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (authViewModel.errorMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: SentinelColors.crimsonBadgeBg,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: SentinelColors.crimsonDanger,
                              ),
                            ),
                            child: Text(
                              authViewModel.errorMessage!,
                              style: const TextStyle(
                                color: SentinelColors.crimsonBadgeFg,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        FilledButton.icon(
                          onPressed: authViewModel.isLoading
                              ? null
                              : () => authViewModel.loginAs(UserRole.fraudAnalyst),
                          icon: const Icon(Icons.fact_check_outlined),
                          label: const Text('Sign in as Fraud Analyst'),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: authViewModel.isLoading
                              ? null
                              : () => authViewModel.loginAs(UserRole.opsLead),
                          icon: const Icon(Icons.admin_panel_settings_outlined),
                          label: const Text('Sign in as Ops Lead'),
                        ),
                        if (authViewModel.isLoading) ...[
                          const SizedBox(height: 16),
                          const LinearProgressIndicator(),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
