import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/session/providers.dart';
import '../../core/ui/state_views.dart';

final dashboardProvider = FutureProvider.autoDispose<Json>(
  // Hiçbir bölüme izni olmayan yöneticide backend boş dizi (`[]`) döner.
  (ref) async {
    final data = await ref.watch(apiProvider).get('dashboard');

    return data is Map ? Json.from(data) : <String, dynamic>{};
  },
  dependencies: [apiProvider],
);

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(currentSessionProvider);

    return Scaffold(
      appBar: AppBar(title: Text(session.tenant.name)),
      body: AsyncBody<Json>(
        value: ref.watch(dashboardProvider),
        onRetry: () => ref.refresh(dashboardProvider.future),
        builder: (data) {
          final appointments = data['appointments'] as Json?;
          final users = data['users'] as Json?;
          final waiting = (appointments?['waiting'] as List?)?.cast<Json>() ?? const [];
          final today = (appointments?['today'] as List?)?.cast<Json>() ?? const [];

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Text('Merhaba, ${session.admin.name}', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  if (appointments != null) ...[
                    _Stat('Bugünkü randevu', appointments['today_count']),
                    _Stat('Onay bekleyen', appointments['waiting_count']),
                    _Stat('7 gün içinde', appointments['week_count']),
                  ],
                  if (users != null) ...[
                    _Stat('Aktif danışan', users['active']),
                    _Stat('Bu ay yeni', users['new_this_month']),
                  ],
                ],
              ),
              if (appointments != null) ...[
                _AppointmentSection('Bugün', today, 'Bugün randevu yok.'),
                _AppointmentSection('Onay bekleyenler', waiting, 'Bekleyen talep yok.'),
              ],
              if (appointments == null && users == null) const Text('Görüntüleyebileceğin bir özet bulunmuyor.'),
            ],
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);

  final String label;
  final Object? value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 150),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${value ?? 0}', style: theme.textTheme.headlineMedium?.copyWith(color: theme.colorScheme.primary)),
              Text(label, style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppointmentSection extends StatelessWidget {
  const _AppointmentSection(this.title, this.items, this.emptyText);

  final String title;
  final List<Json> items;
  final String emptyText;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Text(title, style: Theme.of(context).textTheme.titleMedium),
      ),
      if (items.isEmpty) Text(emptyText),
      for (final item in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            child: ListTile(
              title: Text((item['user'] as Json?)?['name'] as String? ?? 'Danışan'),
              subtitle: Text(formatDateTime(item['starts_at'] as String?)),
            ),
          ),
        ),
    ],
  );
}
