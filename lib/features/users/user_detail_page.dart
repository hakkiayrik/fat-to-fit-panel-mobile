import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/session/providers.dart';
import '../../core/ui/components.dart';
import '../../core/ui/contact_buttons.dart';
import '../../core/ui/state_views.dart';

final userProvider = FutureProvider.autoDispose.family<Json, int>(
  (ref, id) async => await ref.watch(apiProvider).get('user/$id') as Json,
  dependencies: [apiProvider],
);

/// Salt okunur danışan kartı: iletişim bilgisi ve özellikler.
class UserDetailPage extends ConsumerWidget {
  const UserDetailPage({super.key, required this.id, required this.name});

  final int id;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = userProvider(id);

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
