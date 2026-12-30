import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/session/providers.dart';
import '../../core/ui/components.dart';

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(currentSessionProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          HeroCard(
            child: Column(
              children: [
                // Halka: avatar degrade zemine karışmasın.
                CircleAvatar(
                  radius: 43,
                  backgroundColor: HeroCard.foreground(theme.colorScheme),
                  child: InitialsAvatar(session.admin.name, size: 80),
                ),
                const SizedBox(height: 12),
                Text(
                  session.admin.name,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(color: HeroCard.foreground(theme.colorScheme)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            children: [
              ListTile(leading: const Icon(Icons.mail_outline), title: Text(session.admin.email)),
              ListTile(leading: const Icon(Icons.badge_outlined), title: Text(session.admin.roleName)),
              ListTile(leading: const Icon(Icons.apartment_outlined), title: Text(session.tenant.name)),
            ],
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error),
            onPressed: () => ref.read(sessionProvider.notifier).logout(),
            icon: const Icon(Icons.logout),
            label: const Text('Çıkış yap'),
          ),
        ],
      ),
    );
  }
}
