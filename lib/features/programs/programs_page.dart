import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/paged_list.dart';
import '../../core/session/providers.dart';
import '../../core/ui/paged_view.dart';
import '../../core/ui/state_views.dart';
import 'program_editor_page.dart';

class ProgramsNotifier extends PagedNotifier {
  ProgramsNotifier(this.userId);

  final int userId;

  @override
  Future<Paged> fetch(int page) async {
    final data = await ref.watch(apiProvider).get('user/$userId/program', {
      'page': page,
      'itemsPerPage': 20,
      'sortBy': ['start_date'],
      'sortDesc': [1],
    });

    return Paged.fromJson(data as Json);
  }
}

final programsProvider = AsyncNotifierProvider.autoDispose.family<ProgramsNotifier, Paged, int>(
  ProgramsNotifier.new,
  dependencies: [apiProvider],
);

const programTypes = {'diet': 'Diyet', 'workout': 'Spor'};
const programStatuses = {'active': 'Aktif', 'passive': 'Pasif', 'completed': 'Tamamlandı'};

class ProgramsPage extends ConsumerWidget {
  const ProgramsPage({super.key, required this.userId, required this.name});

  final int userId;
  final String name;

  Future<void> _open(BuildContext context, WidgetRef ref, [int? programId]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ProgramEditorPage(userId: userId, programId: programId),
      ),
    );
    if (saved == true) ref.invalidate(programsProvider(userId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = programsProvider(userId);
    final session = ref.watch(currentSessionProvider);

    return Scaffold(
      appBar: AppBar(title: Text('$name · Programlar')),
      floatingActionButton: session.can('create-program')
          ? FloatingActionButton.extended(
              onPressed: () => _open(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Program ekle'),
            )
          : null,
      body: AsyncBody<Paged>(
        value: ref.watch(provider),
        onRetry: () => ref.refresh(provider.future),
        builder: (paged) => PagedView(
          paged: paged,
          onLoadMore: () => ref.read(provider.notifier).loadMore(),
          emptyIcon: Icons.event_note_outlined,
          emptyText: 'Henüz program yok.',
          itemBuilder: (program) {
            // Düzenleme ekranı programı önce okur, sonra kaydeder.
            final canOpen = session.can('edit-program') && session.can('access-program');

            return Card(
              child: ListTile(
                leading: Icon(program['type'] == 'diet' ? Icons.restaurant_outlined : Icons.fitness_center),
                title: Text(program['title'] as String? ?? ''),
                subtitle: Text(
                  '${programTypes[program['type']] ?? ''} · ${programStatuses[program['status']] ?? ''} · '
                  '${formatDateTime(program['start_date'] as String?, 'd MMM y')}',
                ),
                trailing: canOpen ? const Icon(Icons.chevron_right) : null,
                onTap: canOpen ? () => _open(context, ref, program['id'] as int) : null,
              ),
            );
          },
        ),
      ),
    );
  }
}
