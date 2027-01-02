# Fat to Fit Panel (mobil)

Kurum yöneticileri ve personeli için Flutter uygulaması. Backend: `fat-to-fit-backend`, `/api/v1/panel`.

## Çalıştırma

```bash
flutter run --dart-define=GATEWAY_URL=http://demo.localhost:8000
```

- `GATEWAY_URL`: ortak panel giriş adresi (backend `DEMO_PANEL_DOMAIN`). Release derlemesinde yalnız https kabul edilir; varsayılan http adresle giriş yapılamaz.
- Kendi domain'i olan kurum: sunucu `demo_closed` döner, uygulama o adrese geçer. Giriş ekranında adres elle de girilebilir.
- Android emülatör `*.localhost` adreslerini bilgisayara çözmez; test için erişilebilir bir adres gerekir.

## Kapsam (v1)

Giriş/çıkış, kurum teması, izinlere göre menü, özet (ölçüm takip listesiyle), randevular (onayla, reddet, tamamla,
iptal), danışan listesi ve danışan kartı, ölçüm girişi, diyet/spor programı ekleme ve düzenleme, telefonla arama ve WhatsApp, profil. Yalnız Türkçe.

Henüz yok: randevu oluşturma ve takvim, ölçüm ve program silme, bildirimler, şifre sıfırlama, mağaza ikon ve imzası.

## Kontrol

```bash
flutter analyze
flutter test
```
