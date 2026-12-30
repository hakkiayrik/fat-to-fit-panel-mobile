import '../api/api_client.dart';

class Admin {
  const Admin({required this.name, required this.email, required this.roleName, required this.permissions});

  factory Admin.fromJson(Json json) {
    final role = json['role'] as Json?;

    return Admin(
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      roleName: role?['name'] as String? ?? '',
      permissions: {...?(role?['permissions'] as List?)?.cast<String>()},
    );
  }

  final String name;
  final String email;
  final String roleName;

  /// Kapalı modüllerin izinleri backend'de zaten çıkarılır; menü yalnız bu listeye bakar.
  final Set<String> permissions;
}

class Tenant {
  const Tenant({required this.name, required this.logoUrl, required this.themeColor});

  factory Tenant.fromJson(Json json) => Tenant(
    name: json['name'] as String? ?? '',
    logoUrl: json['logo'] as String?,
    themeColor: parseColor(json['theme_color'] as String?),
  );

  final String name;
  final String? logoUrl;
  final int themeColor;

  static const defaultColor = 0xFF1976D2;

  /// `#RRGGBB` → ARGB; geçersiz değerde varsayılan renk.
  static int parseColor(String? hex) {
    final digits = hex?.replaceFirst('#', '') ?? '';
    final value = digits.length == 6 ? int.tryParse(digits, radix: 16) : null;

    return value == null ? defaultColor : 0xFF000000 | value;
  }
}

class Session {
  const Session({required this.baseUrl, required this.token, required this.admin, required this.tenant});

  final String baseUrl;
  final String token;
  final Admin admin;
  final Tenant tenant;

  bool can(String permission) => admin.permissions.contains(permission);
}
