import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import 'auth_repository.dart';
import 'session.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) => AuthRepository());

/// null → giriş yapılmamış.
class SessionController extends AsyncNotifier<Session?> {
  @override
  Future<Session?> build() => ref.read(authRepositoryProvider).restore();

  /// Hata giriş ekranında gösterildiği için state'e yazılmaz, fırlatılır.
  Future<void> login(String username, String password, {String? address}) async {
    final session = await ref.read(authRepositoryProvider).login(username, password, address: address);
    state = AsyncData(session);
  }

  Future<void> logout() async {
    final session = state.value;
    if (session != null) await ref.read(authRepositoryProvider).logout(session);
    state = const AsyncData(null);
  }

  Future<void> expire() async {
    await ref.read(authRepositoryProvider).clear();
    state = const AsyncData(null);
  }
}

final sessionProvider = AsyncNotifierProvider<SessionController, Session?>(
  SessionController.new,
  // Açılışta hata olursa otomatik tekrar yerine ekranda "Tekrar dene" gösterilir.
  retry: (_, _) => null,
);

/// Giriş yapılmış oturum; değeri `PanelApp` içindeki ProviderScope verir.
final currentSessionProvider = Provider<Session>((ref) => throw StateError('Oturum yok'), dependencies: const []);

final apiProvider = Provider<ApiClient>((ref) {
  final session = ref.watch(currentSessionProvider);

  return ApiClient(
    baseUrl: session.baseUrl,
    token: session.token,
    onSessionExpired: (_) => ref.read(sessionProvider.notifier).expire(),
  );
}, dependencies: [currentSessionProvider]);
