import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/session/providers.dart';
import '../../core/ui/components.dart';
import '../../core/ui/contact_buttons.dart';
import '../../core/ui/state_views.dart';
import '../measurements/measurements_page.dart';
import '../programs/programs_page.dart';

final userProvider = FutureProvider.autoDispose.family<Json, int>(
  (ref, id) async => await ref.watch(apiProvider).get('user/$id') as Json,
  dependencies: [apiProvider],
);

/// Danışan kartı: iletişim bilgisi, özellikler, ölçüm ve program girişleri.
class UserDetailPage extends ConsumerWidget {
  const UserDetailPage({super.key, required this.id, required this.name});

  final int id;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = userProvider(id);
    final session = ref.watch(currentSessionProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Danışan')),
      body: AsyncBody<Json>(
        value: ref.watch(provider),
        onRetry: () => ref.refresh(provider.future),
        loading: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _DetailHeader(id, name),
            const Center(child: CircularProgressIndicator()),
          ],
        ),
        builder: (user) {
          final groups = (user['attributeGroups'] as List?)?.cast<Json>() ?? const [];
          final fullName = '${user['first_name']} ${user['last_name']}';

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              _DetailHeader(id, fullName),
              Center(child: ContactButtons(user['phone'] as String?, name: fullName)),
              const SizedBox(height: 12),
              if (session.can('access-body-metric') || session.can('access-program')) ...[
                SectionCard(
                  children: [
                    if (session.can('access-body-metric'))
                      _Link(Icons.straighten, 'Ölçümler', MeasurementsPage(userId: id, name: fullName)),
                    if (session.can('access-program'))
                      _Link(Icons.event_note_outlined, 'Programlar', ProgramsPage(userId: id, name: fullName)),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              SectionCard(children: [_Row('E-posta', user['email']), _Row('Telefon', user['phone'])]),
              for (final group in groups)
                SectionCard(
                  title: group['name'] as String? ?? '',
                  children: [
                    for (final attribute in (group['attributes'] as List).cast<Json>())
                      _Row(attribute['label'] as String? ?? '', attribute['value']),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}

class _DetailHeader extends StatelessWidget {
  const _DetailHeader(this.id, this.name);

  final int id;
  final String name;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      children: [
        Hero(tag: 'user-$id', child: InitialsAvatar(name, size: 88)),
        const SizedBox(height: 12),
        Text(name, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
      ],
    ),
  );
}

class _Link extends StatelessWidget {
  const _Link(this.icon, this.label, this.page);

  final IconData icon;
  final String label;
  final Widget page;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(label),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page)),
  );
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final Object? value;

  @override
  Widget build(BuildContext context) {
    final text = value?.toString() ?? '';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          const SizedBox(width: 12),
          Expanded(flex: 3, child: SelectableText(text.isEmpty ? '-' : text, textAlign: TextAlign.end)),
        ],
      ),
    );
  }
}
