// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/payshield_models.dart';
import '../theme/sentinel_theme.dart';

class DecisionBadge extends StatelessWidget {
  const DecisionBadge({super.key, required this.decision});

  final Decision decision;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border, icon) = switch (decision) {
      Decision.approve => (
          SentinelColors.emeraldBadgeBg,
          SentinelColors.emeraldBadgeFg,
          SentinelColors.emeraldAccent,
          Icons.verified_outlined,
        ),
      Decision.review => (
          SentinelColors.amberBadgeBg,
          SentinelColors.amberBadgeFg,
          SentinelColors.amberAccent,
          Icons.policy_outlined,
        ),
      Decision.block => (
          SentinelColors.crimsonBadgeBg,
          SentinelColors.crimsonBadgeFg,
          SentinelColors.crimsonDanger,
          Icons.gpp_bad_outlined,
        ),
    };

    return Semantics(
      label: 'Decision ${decision.apiValue}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: fg),
            const SizedBox(width: 5),
            Text(
              decision.apiValue,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w700,
                fontSize: 12,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RiskScoreCard extends StatelessWidget {
  const RiskScoreCard({
    super.key,
    required this.score,
    required this.decision,
  });

  final int score;
  final Decision decision;

  @override
  Widget build(BuildContext context) {
    final accent = switch (decision) {
      Decision.approve => SentinelColors.emeraldPrimary,
      Decision.review => SentinelColors.amberTextFill,
      Decision.block => SentinelColors.crimsonDanger,
    };

    return Semantics(
      label: 'Risk score $score out of 100',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: SentinelColors.surfaceCard,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: SentinelColors.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'RISK SCORE',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: SentinelColors.inkSecondary,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$score / 100',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: accent,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CaseStatusBadge extends StatelessWidget {
  const CaseStatusBadge({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      'OPEN' => (SentinelColors.amberBadgeBg, SentinelColors.amberBadgeFg),
      'IN_REVIEW' => (SentinelColors.amberBadgeBg, SentinelColors.amberBadgeFg),
      'RESOLVED_SAFE' => (
          SentinelColors.emeraldBadgeBg,
          SentinelColors.emeraldBadgeFg,
        ),
      'RESOLVED_FRAUD' => (
          SentinelColors.crimsonBadgeBg,
          SentinelColors.crimsonBadgeFg,
        ),
      _ => (SentinelColors.surfaceCanvas, SentinelColors.inkSecondary),
    };

    return Semantics(
      label: 'Case status $status',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: SentinelColors.borderSubtle),
        ),
        child: Text(
          status,
          style: TextStyle(
            color: fg,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class RoleBadge extends StatelessWidget {
  const RoleBadge({super.key, required this.role});

  final UserRole role;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Active role ${role.displayLabel}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: SentinelColors.emeraldBadgeBg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: SentinelColors.emeraldAccent),
        ),
        child: Text(
          role.apiValue,
          style: const TextStyle(
            color: SentinelColors.emeraldBadgeFg,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
