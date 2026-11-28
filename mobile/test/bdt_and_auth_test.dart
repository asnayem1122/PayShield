import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:payshield_mobile/core/bdt_utils.dart';
import 'package:payshield_mobile/models/payshield_models.dart';
import 'package:payshield_mobile/repositories/payshield_api_client.dart';
import 'package:payshield_mobile/viewmodels/auth_viewmodel.dart';
import 'package:payshield_mobile/viewmodels/queue_viewmodel.dart';

void main() {
  group('Zero-float BDT validator & formatter', () {
    test('rejects zero, negative, >2 decimals, and non-numeric strings', () {
      expect(validateBdtAmount(''), isNotNull);
      expect(validateBdtAmount('0'), isNotNull);
      expect(validateBdtAmount('0.00'), isNotNull);
      expect(validateBdtAmount('-100.00'), isNotNull);
      expect(validateBdtAmount('10.999'), isNotNull);
      expect(validateBdtAmount('abc'), isNotNull);
      expect(validateBdtAmount('49000.00'), isNull);
      expect(validateBdtAmount('500'), isNull);
    });

    test('formats canonical 2dp BDT strings with commas', () {
      expect(formatBdt('49000.00'), 'BDT 49,000.00');
      expect(formatBdt('500'), 'BDT 500.00');
      expect(formatBdt('1200000.5'), 'BDT 1,200,000.50');
    });
  });

  group('mostRecentPastOffHoursDhaka', () {
    test('picks yesterday 03:15:00+06:00 when Dhaka time is 01:30', () {
      final now0130 = DateTime.utc(2026, 11, 20, 1, 30, 0);
      expect(
        mostRecentPastOffHoursDhaka(nowDhaka: now0130),
        '2026-11-19T03:15:00+06:00',
      );
    });

    test('picks today 03:15:00+06:00 when Dhaka time is 14:00', () {
      final now1400 = DateTime.utc(2026, 11, 20, 14, 0, 0);
      expect(
        mostRecentPastOffHoursDhaka(nowDhaka: now1400),
        '2026-11-20T03:15:00+06:00',
      );
    });
  });

  group('DTO parsing, 401 logout, and role-switch ViewModel reset', () {
    test('401 response triggers logout and resets cached QueueViewModel',
        () async {
      var return401 = false;
      final mockHttp = MockClient((request) async {
        if (request.url.path.endsWith('/demo-login')) {
          return http.Response(
            jsonEncode({
              'access_token': 'tok-123',
              'token_type': 'bearer',
              'expires_in_seconds': 28800,
              'user': {'sub': 'demo-analyst', 'role': 'FRAUD_ANALYST'},
            }),
            200,
          );
        }
        if (return401) {
          return http.Response(
            jsonEncode({
              'error': {'code': 'TOKEN_EXPIRED', 'message': 'Expired', 'details': {}}
            }),
            401,
          );
        }
        return http.Response(
          jsonEncode({
            'total_transactions': 1,
            'approve_count': 1,
            'review_count': 0,
            'block_count': 0,
            'untriaged_review_count': 0,
            'open_cases_count': 0,
          }),
          200,
        );
      });

      late AuthViewModel authVm;
      late QueueViewModel queueVm;
      final api = HttpPayShieldApi(
        baseUrl: 'http://127.0.0.1:8000',
        tokenProvider: () => authVm.token,
        onUnauthorized: () => authVm.logout(),
        client: mockHttp,
      );
      authVm = AuthViewModel(apiProvider: () => api);
      queueVm = QueueViewModel(api: api);
      authVm.onSessionReset = queueVm.reset;

      expect(await authVm.loginAs(UserRole.fraudAnalyst), isTrue);
      expect(authVm.isAuthenticated, isTrue);

      return401 = true;
      await expectLater(
        api.getDashboardSummary(),
        throwsA(isA<ApiException>()),
      );
      expect(authVm.isAuthenticated, isFalse);
      expect(queueVm.items, isEmpty);
    });
  });
}
