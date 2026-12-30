import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fat_to_fit_panel/app.dart';
import 'package:fat_to_fit_panel/core/api/api_client.dart';
import 'package:fat_to_fit_panel/core/api/api_exception.dart';
import 'package:fat_to_fit_panel/core/session/auth_repository.dart';
import 'package:fat_to_fit_panel/core/session/providers.dart';
import 'package:fat_to_fit_panel/core/session/session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// İsteğe göre sabit yanıt döndüren sahte HTTP katmanı.
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handler);

  final (int, Object) Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? stream, Future<void>? cancel) async {
    final (status, body) = handler(options);

    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

AuthRepository repository((int, Object) Function(RequestOptions) handler, {bool requireHttps = false}) =>
    AuthRepository(
      requireHttps: requireHttps,
      clientFactory: (baseUrl, token) =>
          ApiClient(baseUrl: baseUrl, token: token, dio: Dio()..httpClientAdapter = FakeAdapter(handler)),
    );

const loginData = {
  'success': true,
  'data': {
    'token': 'jwt',
    'admin': {
      'name': 'Ayşe Yılmaz',
      'email': 'ayse@example.com',
      'role': {
        'name': 'Admin',
        'permissions': ['access-appointment'],
      },
    },
    'tenant': {'name': 'Ayşe Diyet', 'logo': null, 'theme_color': '#2e7d32'},
  },
};

class _SignedIn extends SessionController {
  @override
  Future<Session?> build() async => const Session(
    baseUrl: 'http://localhost',
    token: 'jwt',
    admin: Admin(name: 'Ayşe', email: 'a@example.com', roleName: 'Admin', permissions: {'access-appointment'}),
    tenant: Tenant(name: 'Ayşe Diyet', logoUrl: null, themeColor: 0xFF2E7D32),
  );
}

void main() {
  setUpAll(() => initializeDateFormatting('tr'));
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('demo_closed yanıtında kurumun kendi adresinde tekrar dener', () async {
    final hosts = <String>[];
    final session = await repository((options) {
      hosts.add(options.uri.host);

      return options.uri.host == 'demo.localhost'
          ? (
              403,
              {
                'success': false,
                'message': 'x',
                'errors': {'code': 'demo_closed', 'panel_url': 'https://ayse.com/panel'},
              },
            )
          : (200, loginData);
    }).login('ayse', 'Secret123');

    expect(hosts, ['demo.localhost', 'ayse.com']);
    expect(session.baseUrl, 'https://ayse.com');
    expect(session.can('access-appointment'), isTrue);
    expect(session.tenant.themeColor, 0xFF2E7D32);
  });

  test('alan hatası mesajı ApiException olarak gelir', () async {
    final login = repository(
      (_) => (
        401,
        {
          'success': false,
          'message': '',
          'errors': {
            'username': ['Bilgiler hatalı.'],
          },
        },
      ),
    ).login('ayse', 'x');

    await expectLater(login, throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Bilgiler hatalı.')));
  });

  test('kurum adresi origin biçimine çevrilir', () {
    expect(AuthRepository.normalizeAddress(' ayse.com/panel '), 'https://ayse.com');
    expect(AuthRepository.normalizeAddress('http://demo.localhost:8080'), 'http://demo.localhost:8080');
    expect(AuthRepository.normalizeAddress(''), isNull);
  });

  test('geçersiz kurum adresi reddedilir', () {
    for (final value in ['ftp://a.com', 'exa mple.com', 'örnek.com', 'ayse,com']) {
      expect(AuthRepository.normalizeAddress(value), isNull, reason: value);
    }
    expect(AuthRepository.normalizeAddress('http://[::1]:8080'), 'http://[::1]:8080');
  });

  test('geçersiz adres girilince hiçbir sunucuya istek gitmez', () async {
    var requests = 0;
    final login = repository((_) {
      requests++;
      return (200, loginData);
    }).login('ayse', 'x', address: 'örnek.com');

    await expectLater(login, throwsA(isA<ApiException>()));
    expect(requests, 0);
  });

  test('https zorunluyken http adrese şifre gönderilmez', () async {
    var requests = 0;
    final auth = repository((_) {
      requests++;
      return (200, loginData);
    }, requireHttps: true);

    await expectLater(auth.login('ayse', 'x', address: 'http://ayse.com'), throwsA(isA<ApiException>()));
    // Varsayılan ortak adres de http.
    await expectLater(auth.login('ayse', 'x'), throwsA(isA<ApiException>()));
    expect(requests, 0);
  });

  test('https zorunluyken kayıtlı http oturumu silinir', () async {
    FlutterSecureStorage.setMockInitialValues({'token': 'jwt', 'base_url': 'http://ayse.com'});
    var requests = 0;
    final auth = repository((_) {
      requests++;
      return (200, loginData);
    }, requireHttps: true);

    expect(await auth.restore(), isNull);
    expect(await const FlutterSecureStorage().read(key: 'token'), isNull);
    expect(requests, 0);
  });

  testWidgets('oturum yoksa giriş ekranı açılır', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: PanelApp()));
    await tester.pumpAndSettle();

    expect(find.text('Yönetici girişi'), findsOneWidget);
  });

  testWidgets('alt menü izinlere göre kurulur', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [sessionProvider.overrideWith(_SignedIn.new)],
        child: const PanelApp(),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.widgetWithText(NavigationDestination, 'Randevular'), findsOneWidget);
    expect(find.widgetWithText(NavigationDestination, 'Danışanlar'), findsNothing);

    // Ana sayfanın isteğinden kalan HTTP zamanlayıcıları tamamlansın.
    await tester.pump(const Duration(minutes: 1));
  });
}
