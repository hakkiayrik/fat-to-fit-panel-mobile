import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fat_to_fit_panel/core/api/api_client.dart';
import 'package:fat_to_fit_panel/core/session/providers.dart';
import 'package:fat_to_fit_panel/core/session/session.dart';
import 'package:fat_to_fit_panel/core/ui/contact_buttons.dart';
import 'package:fat_to_fit_panel/features/appointments/appointments_page.dart';
import 'package:fat_to_fit_panel/features/dashboard/dashboard_page.dart';
import 'package:fat_to_fit_panel/features/users/user_detail_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// İstekleri kaydeden sahte panel sunucusu.
class Server implements HttpClientAdapter {
  final requests = <Uri>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? stream, Future<void>? cancel) async {
    requests.add(options.uri);
    final path = options.uri.path.split('/panel/').last;

    final Object data = switch (path) {
      'appointment' => {
        'data': [
          {
            'id': 1,
            'status': 'approved',
            'user': {'id': 7, 'first_name': 'Ali', 'last_name': 'Kaya', 'phone': '0555 111 22 33'},
          },
        ],
        'links': {'total': 1, 'current_page': 1},
      },
      'dashboard' => {
        'follow_up': {
          'days': 30,
          'count': 1,
          'users': [
            {'id': 7, 'name': 'Ali Kaya', 'phone': '+905551112233', 'last_measured_at': '2026-10-01T10:00:00+03:00'},
          ],
        },
      },
      _ => {'first_name': 'Ali', 'last_name': 'Kaya', 'phone': null},
    };

    return ResponseBody.fromString(
      jsonEncode({'success': true, 'data': data}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const session = Session(
  baseUrl: 'http://localhost',
  token: 'jwt',
  admin: Admin(name: 'Ayşe', email: 'a@example.com', roleName: 'Admin', permissions: {'edit-user'}),
  tenant: Tenant(name: 'Ayşe Diyet', logoUrl: null, themeColor: 0xFF2E7D32),
);

Widget signedIn(Server server, Widget page) => ProviderScope(
  retry: (_, _) => null,
  overrides: [
    currentSessionProvider.overrideWithValue(session),
    apiProvider.overrideWithValue(
      ApiClient(baseUrl: session.baseUrl, token: session.token, dio: Dio()..httpClientAdapter = server),
    ),
  ],
  child: MaterialApp(home: page),
);

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('tr'));

  test('telefon numarası ülke kodlu biçime çevrilir', () {
    for (final value in ['0555 111 22 33', '5551112233', '+90 (555) 111-22-33', '00905551112233']) {
      expect(normalizePhone(value), '+905551112233', reason: value);
    }
    for (final value in [null, '', '123', 'abc', '0000000']) {
      expect(normalizePhone(value), isNull, reason: '$value');
    }
  });

  testWidgets('sekmeler randevuları tarihe göre ayırır', (tester) async {
    final server = Server();
    await tester.pumpWidget(signedIn(server, const AppointmentsPage()));
    await settle(tester);
    expect(server.requests.last.queryParameters, contains('start'));
    expect(server.requests.last.queryParameters, isNot(contains('end')));

    await tester.tap(find.text('Sonuç bekleyen'));
    await settle(tester);
    final overdue = server.requests.last;
    expect(overdue.queryParameters, containsPair('start', '2000-01-01T00:00:00Z'));
    expect(overdue.queryParameters, contains('end'));
    expect(overdue.queryParametersAll['status[]'], ['waiting', 'approved']);

    await tester.tap(find.text('Geçmiş'));
    await settle(tester);
    expect(server.requests.last.queryParameters, isNot(contains('start')));
    expect(server.requests.last.queryParameters, isNot(contains('end')));
  });

  testWidgets('randevu kartından danışan kartı açılır', (tester) async {
    await tester.pumpWidget(signedIn(Server(), const AppointmentsPage()));
    await settle(tester);
    expect(find.byTooltip('Ali Kaya: ara'), findsOneWidget);

    await tester.tap(find.text('Ali Kaya'));
    await settle(tester);

    expect(find.byType(UserDetailPage), findsOneWidget);
  });

  testWidgets('özet ekranı ölçüm takip listesini gösterir', (tester) async {
    await tester.pumpWidget(signedIn(Server(), const DashboardPage()));
    await settle(tester);

    expect(find.text('30 gündür ölçüm girmeyenler (1)'), findsOneWidget);
    expect(find.text('Son ölçüm: 1 Ekim 2026'), findsOneWidget);
    expect(find.byTooltip('Ali Kaya: WhatsApp'), findsOneWidget);
  });
}
