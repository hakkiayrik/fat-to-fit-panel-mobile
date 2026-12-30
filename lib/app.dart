import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/session/providers.dart';
import 'core/session/session.dart';
import 'core/theme/app_theme.dart';
import 'core/ui/state_views.dart';
import 'features/auth/login_page.dart';
import 'features/shell/home_shell.dart';

class PanelApp extends ConsumerWidget {
  const PanelApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final seed = Color(session.value?.tenant.themeColor ?? Tenant.defaultColor);

    return MaterialApp(
      // Oturum değişince Navigator yığını sıfırlanır; açık detay sayfası girişin üstünde kalmaz.
      key: ValueKey(session.value?.token),
      title: 'Fat to Fit Panel',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(seed, Brightness.light),
      darkTheme: buildTheme(seed, Brightness.dark),
      locale: const Locale('tr'),
      supportedLocales: const [Locale('tr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // Oturuma bağlı provider'lar yalnız giriş yapılmışken var olur; çıkışta tüm veriler silinir.
      builder: (context, child) => session.value == null
          ? child!
          : ProviderScope(
              key: ValueKey(session.value!.token),
              retry: (_, _) => null,
              overrides: [currentSessionProvider.overrideWithValue(session.value!)],
              child: child!,
            ),
      home: session.when(
        skipLoadingOnReload: true,
        data: (value) => value == null ? const LoginPage() : const HomeShell(),
        loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
        error: (error, _) => Scaffold(
          body: MessageView(
            icon: Icons.cloud_off_outlined,
            message: error.toString(),
            actionLabel: 'Tekrar dene',
            onAction: () => ref.invalidate(sessionProvider),
          ),
        ),
      ),
    );
  }
}
