import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fat_to_fit_panel/core/api/api_client.dart';
import 'package:fat_to_fit_panel/core/session/providers.dart';
import 'package:fat_to_fit_panel/features/measurements/measurement_form_page.dart';
import 'package:fat_to_fit_panel/features/programs/program_editor_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Yazma isteklerini kaydeden sahte panel sunucusu.
class Server implements HttpClientAdapter {
  final writes = <(String, String, Map<String, dynamic>)>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? stream, Future<void>? cancel) async {
    final path = options.uri.path.split('/panel/').last;
    if (options.method != 'GET') writes.add((options.method, path, options.data as Map<String, dynamic>));

    final Object data = switch (path) {
      'body-metric-param' => {
        'data': [
          {'id': 1, 'label': 'Kilo', 'unit': 'kg', 'type': 'number', 'status': 1},
          {'id': 2, 'label': 'Eski', 'unit': null, 'type': 'number', 'status': 0},
        ],
      },
      'user/7/program/3' => {
        'id': 3,
        'type': 'workout',
        'title': 'Kuvvet',
        'description': null,
        'start_date': '2026-12-01',
        'end_date': null,
        'status': 'active',
        'days': [
          {
            'id': 5,
            'day_number': 1,
            'title': null,
            'notes': null,
            'display_order': 0,
            'sections': [
              {
                'id': 6,
                'title': 'Isınma',
                'display_order': 0,
                'items': [
                  {'id': 8, 'title': 'Koşu', 'amount': '10.00', 'unit': 'dk', 'meta': null, 'display_order': 0},
                ],
              },
            ],
          },
        ],
      },
      _ => <String, dynamic>{},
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

Widget app(Server server, Widget page) => ProviderScope(
  retry: (_, _) => null,
  overrides: [
    apiProvider.overrideWithValue(ApiClient(baseUrl: 'http://localhost', dio: Dio()..httpClientAdapter = server)),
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

  testWidgets('ölçüm yalnız aktif parametrelerle ve noktalı sayıyla gönderilir', (tester) async {
    final server = Server();
    await tester.pumpWidget(app(server, const MeasurementFormPage(userId: 7)));
    await settle(tester);

    expect(find.text('Eski'), findsNothing);
    await tester.enterText(find.byType(TextFormField), '72,5');
    await tester.tap(find.text('Kaydet'));
    await settle(tester);

    final (method, path, body) = server.writes.single;
    expect((method, path), ('POST', 'user/7/body-metric'));
    expect(body['values'], [
      {'body_metric_param_id': 1, 'value': '72.5'},
    ]);
    expect(body['measured_at'], matches(r'^\d{4}-\d{2}-\d{2}$'));
  });

  testWidgets('yeni program gün, bölüm ve maddeyle gönderilir', (tester) async {
    final server = Server();
    await tester.pumpWidget(app(server, const ProgramEditorPage(userId: 7)));
    await settle(tester);

    Future<void> tap(String text) async {
      await tester.ensureVisible(find.text(text).last);
      await settle(tester);
      await tester.tap(find.text(text).last);
      await settle(tester);
    }

    Future<void> enter(String label, String value) async {
      await tester.enterText(find.widgetWithText(TextFormField, label), value);
    }

    await enter('Başlık', 'Hafta 1');
    await tap('Gün ekle');
    await tap('1. gün');
    // Yeni program ekranında gün kartı kapalı gelebilir; bölüm düğmesi görünene kadar açılır.
    if (find.text('Bölüm ekle').evaluate().isEmpty) await tap('1. gün');
    await tap('Bölüm ekle');
    await enter('Bölüm adı (Kahvaltı, Isınma...)', 'Kahvaltı');
    await tap('Tamam');
    await tap('Madde ekle');
    await enter('Besin / hareket', 'Yumurta');
    await enter('Miktar', '1,5');
    await tap('Tamam');
    await tap('Kaydet');

    final (method, path, body) = server.writes.single;
    expect((method, path), ('POST', 'user/7/program'));
    expect(body['title'], 'Hafta 1');
    expect(body['type'], 'diet');
    final section = ((body['days'] as List).single as Map)['sections'] as List;
    final item = ((section.single as Map)['items'] as List).single as Map;
    expect((item['title'], item['amount']), ('Yumurta', '1.5'));
  });

  testWidgets('düzenlenen program mevcut ağacıyla güncellenir', (tester) async {
    final server = Server();
    await tester.pumpWidget(app(server, const ProgramEditorPage(userId: 7, programId: 3)));
    await settle(tester);

    await tester.tap(find.widgetWithText(TextButton, 'Kaydet'));
    await settle(tester);

    final (method, path, body) = server.writes.single;
    expect((method, path), ('PUT', 'user/7/program/3'));
    expect((body['days'] as List).single, {
      'day_number': 1,
      'title': null,
      'notes': null,
      'sections': [
        {
          'title': 'Isınma',
          'items': [
            {'title': 'Koşu', 'amount': '10.00', 'unit': 'dk', 'meta': null},
          ],
        },
      ],
    });
  });
}
