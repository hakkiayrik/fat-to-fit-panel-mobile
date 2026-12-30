import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../config.dart';
import 'session.dart';

typedef ApiClientFactory = ApiClient Function(String baseUrl, String? token);

class AuthRepository {
  AuthRepository({FlutterSecureStorage? storage, ApiClientFactory? clientFactory, this.requireHttps = kReleaseMode})
    : _storage = storage ?? const FlutterSecureStorage(),
      _client = clientFactory ?? ((baseUrl, token) => ApiClient(baseUrl: baseUrl, token: token));

  final FlutterSecureStorage _storage;
  final ApiClientFactory _client;

  /// Release'de şifre ve token yalnız https üzerinden gönderilir.
  final bool requireHttps;

  static const _tokenKey = 'token';
  static const _baseUrlKey = 'base_url';

  /// Kayıtlı oturumu geri yükler; yoksa ya da token artık geçersizse null.
  Future<Session?> restore() async {
    final token = await _storage.read(key: _tokenKey);
    final baseUrl = await _storage.read(key: _baseUrlKey);
    if (token == null || baseUrl == null) return null;
    if (!_isAllowed(baseUrl)) {
      await clear();
      return null;
    }

    final client = _client(baseUrl, token);
    try {
      final profile = await client.get('profile') as Json;
      final tenant = await client.get('tenant/current') as Json;

      return Session(
        baseUrl: baseUrl,
        token: token,
        admin: Admin.fromJson(profile['user'] as Json),
        tenant: Tenant.fromJson(tenant),
      );
    } on ApiException catch (e) {
      if (e.status == 401 || e.status == 403) {
        await clear();
        return null;
      }
      rethrow;
    }
  }

  /// [address] boşsa ortak giriş adresi kullanılır. Kendi domain'i olan kurum için sunucu
  /// `demo_closed` + `panel_url` döner (yalnız şifre doğruysa); o adreste bir kez daha denenir.
  Future<Session> login(String username, String password, {String? address}) async {
    final typed = address?.trim() ?? '';
    var baseUrl = typed.isEmpty ? AppConfig.gatewayUrl : normalizeAddress(typed);
    if (baseUrl == null) throw const ApiException('Kurum adresi geçersiz.');
    if (!_isAllowed(baseUrl)) throw const ApiException('Güvenli olmayan (http) adrese giriş yapılamaz.');

    final body = {'username': username, 'password': password};
    Json data;

    try {
      data = await _client(baseUrl, null).post('auth/login', body) as Json;
    } on ApiException catch (e) {
      final panelUrl = e.code == 'demo_closed' ? e.errors['panel_url'] as String? : null;
      final redirected = normalizeAddress(panelUrl);
      if (redirected == null || !_isAllowed(redirected)) rethrow;

      baseUrl = redirected;
      data = await _client(baseUrl, null).post('auth/login', body) as Json;
    }

    final session = Session(
      baseUrl: baseUrl,
      token: data['token'] as String,
      admin: Admin.fromJson(data['admin'] as Json),
      tenant: Tenant.fromJson(data['tenant'] as Json),
    );

    await _storage.write(key: _tokenKey, value: session.token);
    await _storage.write(key: _baseUrlKey, value: session.baseUrl);

    return session;
  }

  Future<void> clear() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _baseUrlKey);
  }

  Future<void> logout(Session session) async {
    try {
      await _client(session.baseUrl, session.token).post('logout');
    } on ApiException {
      // Sunucuya ulaşılamasa da cihazdaki oturum silinir.
    }
    await clear();
  }

  bool _isAllowed(String baseUrl) => !requireHttps || baseUrl.startsWith('https://');

  /// IPv6 adresinde `:` bulunur; `%` (boşluk, Türkçe harf) ve diğer işaretler reddedilir.
  static final _host = RegExp(r'^[a-z0-9._:-]+$');

  /// "ayse.com" ya da "https://ayse.com/panel" → "https://ayse.com"; boş/geçersizse null.
  static String? normalizeAddress(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;

    final uri = Uri.tryParse(text.contains('://') ? text : 'https://$text');

    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https')) || !_host.hasMatch(uri.host)) return null;

    return uri.origin;
  }
}
