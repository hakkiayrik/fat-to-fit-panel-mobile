import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/api/paged_list.dart';
import '../../core/session/providers.dart';
import '../../core/ui/components.dart';
import '../../core/ui/contact_buttons.dart';
import '../../core/ui/motion.dart';
import '../../core/ui/paged_view.dart';
import '../../core/ui/state_views.dart';
import '../users/user_detail_page.dart';
import 'appointments_data.dart';

class AppointmentsPage extends StatelessWidget {
  const AppointmentsPage({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: AppointmentFilter.values.length,
    initialIndex: initialTab,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Randevular'),
        bottom: TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [for (final f in AppointmentFilter.values) Tab(text: f.label)],
        ),
      ),
      body: TabBarView(children: [for (final f in AppointmentFilter.values) _AppointmentList(f)]),
    ),
  );
}

class _AppointmentList extends ConsumerWidget {
  const _AppointmentList(this.filter);

  final AppointmentFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = appointmentsProvider(filter);

    return AsyncBody<Paged>(
      value: ref.watch(provider),
      onRetry: () => ref.refresh(provider.future),
      builder: (paged) => PagedView(
        paged: paged,
        onLoadMore: () => ref.read(provider.notifier).loadMore(),
        emptyIcon: Icons.event_available_outlined,
        emptyText: 'Randevu yok.',
        emptyActionLabel: filter == AppointmentFilter.waiting ? 'Yaklaşan randevuları gör' : null,
        onEmptyAction: () => DefaultTabController.of(context).animateTo(AppointmentFilter.approved.index),
        itemBuilder: (item) => _AppointmentCard(item),
      ),
    );
  }
}

class _AppointmentCard extends ConsumerStatefulWidget {
  const _AppointmentCard(this.item);

  final Json item;

  @override
  ConsumerState<_AppointmentCard> createState() => _AppointmentCardState();
}

class _AppointmentCardState extends ConsumerState<_AppointmentCard> {
  bool _busy = false;

  String _name(Object? person) {
    final json = person as Json?;

    return json == null ? '-' : '${json['first_name']} ${json['last_name']}';
  }

  Future<void> _run(String action, {Json? body}) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final overlay = Overlay.of(context, rootOverlay: true);
    // İstek sürerken sekme değişirse kart kapanır ve `ref` kullanılamaz; container yaşamaya devam eder.
    final container = ProviderScope.containerOf(context, listen: false);

    try {
      await ref.read(apiProvider).post('appointment/${widget.item['id']}/$action', body);
      // Çıkış yapıldıysa container da messenger da artık yok.
      if (!messenger.mounted) return;
      // Randevu başka sekmeye geçtiği için bütün listeler yenilenir.
      container.invalidate(appointmentsProvider);
      if (action == 'approve' || action == 'complete') celebrate(overlay);
      messenger.showSnackBar(const SnackBar(content: Text('İşlem tamamlandı.')));
    } on ApiException catch (e) {
      if (messenger.mounted) messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Red ve iptalde neden listeden seçilir.
  Future<void> _runWithReason(String action) async {
    final messenger = ScaffoldMessenger.of(context);
    final List<Json> reasons;

    try {
      final all = await ref.read(reasonsProvider.future);
      reasons = all.where((r) => r['type'] == action).toList();
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      return;
    }
    if (!mounted) return;

    final reasonId = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                reasons.isEmpty ? 'Tanımlı neden bulunmuyor.' : 'Neden seç',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final reason in reasons)
              ListTile(
                title: Text(reason['title'] as String? ?? '-'),
                onTap: () => Navigator.pop(context, reason['id'] as int),
              ),
          ],
        ),
      ),
    );

    if (reasonId != null && mounted) await _run(action, body: {'reason_id': reasonId});
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final theme = Theme.of(context);
    final session = ref.watch(currentSessionProvider);
    final canEdit = session.can('edit-appointment');
    final user = item['user'] as Json?;
    final userId = user?['id'] as int?;
    // Detay ucu backend'de `edit-user` izni istiyor.
    final canOpenUser = userId != null && session.can('edit-user');
    final status = item['status'] as String?;

    final note = item['note'] as String? ?? '';
    final startsAt = item['starts_at'] as String?;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: canOpenUser
                  ? () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => UserDetailPage(id: userId, name: _name(user)),
                      ),
                    )
                  : null,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DateBadge(startsAt),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_name(item['user']), style: theme.textTheme.titleMedium),
                        const SizedBox(height: 2),
                        Text(formatDateTime(startsAt, 'EEEE, HH:mm'), style: theme.textTheme.bodyMedium),
                        Text(
                          'Uzman: ${_name(item['admin'])}',
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  if (canOpenUser) const Icon(Icons.chevron_right),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                StatusChip(status: status, label: item['status_label'] as String? ?? ''),
                const Spacer(),
                ContactButtons(user?['phone'] as String?, name: _name(user)),
              ],
            ),
            if (note.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(note),
              ),
            ],
            if (canEdit && (status == 'waiting' || status == 'approved')) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _busy ? null : () => _runWithReason(status == 'waiting' ? 'reject' : 'cancel'),
                      child: Text(status == 'waiting' ? 'Reddet' : 'İptal et'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: _busy ? null : () => _run(status == 'waiting' ? 'approve' : 'complete'),
                      child: Text(status == 'waiting' ? 'Onayla' : 'Tamamlandı'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
