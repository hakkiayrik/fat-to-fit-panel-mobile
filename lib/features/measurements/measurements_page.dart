import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/session/providers.dart';
import '../../core/ui/components.dart';
import '../../core/ui/state_views.dart';
import 'measurement_form_page.dart';

/// Son bir yılın ölçüm günleri, en yeni üstte: `(tarih, o günün değerleri)`.
final measurementsProvider = FutureProvider.autoDispose.family<List<(String, List<Json>)>, int>((ref, userId) async {
  final data = await ref.watch(apiProvider).get('user/$userId/body-metric/dashboard', {'weeks': 52});
  // Hiç ölçüm yoksa backend boş nesne yerine boş liste döner.
  if (data is! Map) return const [];

  final days = [for (final entry in data.entries) (entry.key as String, (entry.value as List).cast<Json>())];
  return days..sort((a, b) => b.$1.compareTo(a.$1));
}, dependencies: [apiProvider]);

class MeasurementsPage extends ConsumerWidget {
  const MeasurementsPage({super.key, required this.userId, required this.name});

  final int userId;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = measurementsProvider(userId);
    final session = ref.watch(currentSessionProvider);
    // Form, parametre listesi için görüntüleme iznini de ister.
    final canCreate = session.can('create-body-metric') && session.can('access-body-metric');

    return Scaffold(
      appBar: AppBar(title: Text('$name · Ölçümler')),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: () async {
                final saved = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(builder: (_) => MeasurementFormPage(userId: userId)),
                );
                if (saved == true) ref.invalidate(provider);
              },
              icon: const Icon(Icons.add),
              label: const Text('Ölçüm ekle'),
            )
          : null,
      body: AsyncBody<List<(String, List<Json>)>>(
        value: ref.watch(provider),
        onRetry: () => ref.refresh(provider.future),
        builder: (days) => days.isEmpty
            ? const MessageView(icon: Icons.straighten, message: 'Son bir yılda ölçüm yok.')
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                children: [
                  for (final (date, values) in days)
                    SectionCard(
                      title: formatDateTime(date, 'd MMMM y'),
                      children: [
                        for (final value in values)
                          ListTile(
                            title: Text((value['param'] as Json?)?['label'] as String? ?? ''),
                            trailing: Text(
                              '${value['value']} ${(value['param'] as Json?)?['unit'] ?? ''}'.trim(),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
      ),
    );
  }
}
