import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fat_to_fit_panel/core/api/api_client.dart';
import 'package:fat_to_fit_panel/core/session/providers.dart';
import 'package:fat_to_fit_panel/core/session/session.dart';
import 'package:fat_to_fit_panel/features/appointments/appointments_page.dart';
import 'package:fat_to_fit_panel/features/users/users_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Gecikmeli sahte sunucu; POST yanıtı sekme değiştirmeye yetecek kadar yavaştır.
class SlowServer implements HttpClientAdapter {
  final log = <String>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? stream, Future<void>? cancel) async {
    final path = options.uri.path.split('/panel/').last;
    final page = int.parse(options.uri.queryParameters['page'] ?? '1');
    log.add('${options.method} $path');

    await Future<void>.delayed(Duration(milliseconds: options.method == 'POST' ? 1500 : 300));

    Object data = {};
    if (path == 'appointment') {
      final waiting = options.uri.query.contains('waiting');
      data = {
        'data': [
          if (waiting)
            {
              'id': 1,
              'status': 'waiting',
              'user': {'first_name': 'A', 'last_name': 'B'},
            },
        ],
        'links': {'total': waiting ? 1 : 0, 'current_page': 1},
      };
    } else if (path == 'user') {
      data = {
        'data': [
          {'id': page, 'first_name': 'U', 'last_name': 'V'},
        ],
        'links': {'total': 5, 'current_page': page},
      };
    }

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
  admin: Admin(name: 'Ayşe', email: 'a@example.com', roleName: 'Admin', permissions: {'edit-appointment'}),
  tenant: Tenant(name: 'Ayşe Diyet', logoUrl: null, themeColor: 0xFF2E7D32),
);

/// `PanelApp` gibi: oturuma bağlı provider'lar `builder` içindeki ikinci ProviderScope'ta yaşar.
Widget signedIn(SlowServer server, Widget page) => ProviderScope(
  retry: (_, _) => null,
  child: MaterialApp(
    builder: (context, child) => ProviderScope(
      retry: (_, _) => null,
      overrides: [
        currentSessionProvider.overrideWithValue(session),
        apiProvider.overrideWithValue(
          ApiClient(baseUrl: session.baseUrl, token: session.token, dio: Dio()..httpClientAdapter = server),
        ),
      ],
      child: child!,
    ),
    home: page,
  ),
);

/// Sahte sunucunun gecikmeleri ve animasyonlar tamamlansın.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('tr'));

  testWidgets('onay sürerken sekme değişirse liste yine yenilenir', (tester) async {
    final server = SlowServer();
    await tester.pumpWidget(signedIn(server, const AppointmentsPage()));
    await settle(tester);

    await tester.tap(find.text('Onayla'));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.tap(find.text('Geçmiş'));
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('İşlem tamamlandı.'), findsOneWidget);
  });

  testWidgets('onay sürerken uygulama kapanırsa hata oluşmaz', (tester) async {
    await tester.pumpWidget(signedIn(SlowServer(), const AppointmentsPage()));
    await settle(tester);

    await tester.tap(find.text('Onayla'));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pumpWidget(const SizedBox());
    await settle(tester);

    expect(tester.takeException(), isNull);
  });

  testWidgets('sayfa yüklenirken arama değişirse hata gösterilmez', (tester) async {
    await tester.pumpWidget(signedIn(SlowServer(), const UsersPage()));
    await settle(tester);

    await tester.enterText(find.byType(TextField), 'a');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.text('Daha fazla göster'));
    await settle(tester);

    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('boş liste üstten aşağı çekilince yenilenir', (tester) async {
    final server = SlowServer();
    await tester.pumpWidget(signedIn(server, const AppointmentsPage()));
    await settle(tester);
    await tester.tap(find.text('Yaklaşan'));
    await settle(tester);
    final before = server.log.length;

    await tester.dragFrom(const Offset(400, 200), const Offset(0, 350));
    await settle(tester);

    expect(server.log.length, before + 1);
  });
}
