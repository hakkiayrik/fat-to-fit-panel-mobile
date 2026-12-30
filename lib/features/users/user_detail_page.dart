import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/session/providers.dart';
import '../../core/ui/state_views.dart';

final userProvider = FutureProvider.autoDispose.family<Json, int>(
  (ref, id) async => await ref.watch(apiProvider).get('user/$id') as Json,
  dependencies: [apiProvider],
);

/// Salt okunur danışan kartı: iletişim bilgisi ve özellikler.
class UserDetailPage extends ConsumerWidget {
  const UserDetailPage({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = userProvider(id);

    return Scaffold(
      appBar: AppBar(title: const Text('Danışan')),
      body: AsyncBody<Json>(
        value: ref.watch(provider),
        onRetry: () => ref.refresh(provider.future),
        builder: (user) {
          final theme = Theme.of(context);
          final groups = (user['attributeGroups'] as List?)?.cast<Json>() ?? const [];

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Text('${user['first_name']} ${user['last_name']}', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 12),
              _Row('E-posta', user['email']),
              _Row('Telefon', user['phone']),
              for (final group in groups) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 24, bottom: 4),
                  child: Text(group['name'] as String? ?? '', style: theme.textTheme.titleMedium),
                ),
                for (final attribute in (group['attributes'] as List).cast<Json>())
                  _Row(attribute['label'] as String? ?? '', attribute['value']),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final Object? value;

  @override
  Widget build(BuildContext context) {
    final text = value?.toString() ?? '';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          const SizedBox(width: 12),
          Expanded(child: SelectableText(text.isEmpty ? '-' : text)),
        ],
      ),
    );
  }
}
