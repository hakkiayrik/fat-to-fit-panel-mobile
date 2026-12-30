/// Derleme anında verilen ayarlar (`--dart-define=KEY=value`).
abstract final class AppConfig {
  /// Ortak panel giriş adresi (backend'de `DEMO_PANEL_DOMAIN`). Kendi domain'i olan kurum burada
  /// `demo_closed` yanıtı alır; uygulama yanıttaki adrese otomatik geçer.
  static const gatewayUrl = String.fromEnvironment('GATEWAY_URL', defaultValue: 'http://demo.localhost:8080');
}
