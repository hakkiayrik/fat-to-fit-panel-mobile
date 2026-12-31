import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/session/providers.dart';
import '../../core/ui/components.dart';
import '../../core/ui/contact_buttons.dart';
import '../../core/ui/motion.dart';
import '../../core/ui/state_views.dart';
import '../appointments/appointments_data.dart';
import '../users/user_detail_page.dart';

final dashboardProvider = FutureProvider.autoDispose<Json>(
  // Hiçbir bölüme izni olmayan yöneticide backend boş dizi (`[]`) döner.
  (ref) async {
    final data = await ref.watch(apiProvider).get('dashboard');

    return data is Map ? Json.from(data) : <String, dynamic>{};
  },
  dependencies: [apiProvider],
);

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key, this.onOpenAppointments, this.onOpenUsers});

  /// İzin yoksa null gelir ve kutular dokunulmaz olur.
  final void Function(AppointmentFilter filter)? onOpenAppointments;
  final VoidCallback? onOpenUsers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(currentSessionProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: AsyncBody<Json>(
          value: ref.watch(dashboardProvider),
          onRetry: () => ref.refresh(dashboardProvider.future),
          builder: (data) {
            final appointments = data['appointments'] as Json?;
            final users = data['users'] as Json?;
            final followUp = data['follow_up'] as Json?;
            final waiting = (appointments?['waiting'] as List?)?.cast<Json>() ?? const [];
            final today = (appointments?['today'] as List?)?.cast<Json>() ?? const [];

            VoidCallback? open(AppointmentFilter filter) =>
                onOpenAppointments == null ? null : () => onOpenAppointments!(filter);
            final hasWaiting = (int.tryParse('${appointments?['waiting_count']}') ?? 0) > 0;

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Entrance(index: 0, child: _Header(session.tenant.name, session.tenant.logoUrl, session.admin.name)),
                const SizedBox(height: 16),
                _StatGrid([
                  if (appointments != null) ...[
                    (
                      icon: Icons.today_outlined,
                      label: 'Bugünkü randevu',
                      value: appointments['today_count'],
                      highlight: false,
                      onTap: open(AppointmentFilter.approved),
                    ),
                    (
                      icon: Icons.pending_actions_outlined,
                      label: 'Onay bekleyen',
                      value: appointments['waiting_count'],
                      highlight: hasWaiting,
                      onTap: open(AppointmentFilter.waiting),
                    ),
                    (
                      icon: Icons.date_range_outlined,
                      label: '7 gün içinde',
                      value: appointments['week_count'],
                      highlight: false,
                      onTap: open(AppointmentFilter.approved),
                    ),
                  ],
                  if (users != null) ...[
                    (
                      icon: Icons.people_outline,
                      label: 'Aktif danışan',
                      value: users['active'],
                      highlight: false,
                      onTap: onOpenUsers,
                    ),
                    (
                      icon: Icons.person_add_alt_outlined,
                      label: 'Bu ay yeni',
                      value: users['new_this_month'],
                      highlight: false,
                      onTap: onOpenUsers,
                    ),
                  ],
                ]),
                if (appointments != null) ...[
                  _AppointmentSection('Bugün', today, 'Bugün randevu yok.', open(AppointmentFilter.approved)),
                  _AppointmentSection(
                    'Onay bekleyenler',
                    waiting,
                    'Bekleyen talep yok.',
                    open(AppointmentFilter.waiting),
                  ),
                ],
                if (followUp != null) _FollowUpSection(followUp, canOpenUser: session.can('edit-user')),
                if (appointments == null && users == null) const Text('Görüntüleyebileceğin bir özet bulunmuyor.'),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.tenantName, this.logoUrl, this.adminName);

  final String tenantName;
  final String? logoUrl;
  final String adminName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onPrimary = HeroCard.foreground(theme.colorScheme);
    final fallback = CircleAvatar(
      radius: 24,
      backgroundColor: onPrimary,
      child: Icon(Icons.apartment_outlined, color: HeroCard.background(theme.colorScheme)),
    );

    return HeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (logoUrl == null)
                fallback
              else
                ClipOval(
                  child: Image.network(
                    logoUrl!,
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => fallback,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(tenantName, style: theme.textTheme.titleMedium?.copyWith(color: onPrimary)),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text('Merhaba, $adminName', style: theme.textTheme.headlineSmall?.copyWith(color: onPrimary)),
          const SizedBox(height: 4),
          Text(formatDateTime(DateTime.now().toIso8601String(), 'd MMMM y, EEEE')),
        ],
      ),
    );
  }
}

typedef _StatData = ({IconData icon, String label, Object? value, bool highlight, VoidCallback? onTap});

/// İki sütun; tek kalan son kutu satırı doldurur.
class _StatGrid extends StatelessWidget {
  const _StatGrid(this.stats);

  final List<_StatData> stats;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < stats.length; i += 2) ...[
        if (i > 0) const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Entrance(index: i + 1, child: _Stat(stats[i])),
              ),
              if (i + 1 < stats.length) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: Entrance(index: i + 2, child: _Stat(stats[i + 1])),
                ),
              ],
            ],
          ),
        ),
      ],
    ],
  );
}

class _Stat extends StatelessWidget {
  const _Stat(this.stat);

  final _StatData stat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (:icon, :label, :value, :highlight, :onTap) = stat;
    final scheme = theme.colorScheme;
    // Aksiyon bekleyen kutu renk, ikon ve etiketle ayrışır.
    final foreground = highlight ? scheme.onTertiaryContainer : null;

    // Sayı, etiket ve dokunma ekran okuyucuda tek bir buton olur.
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        child: Card(
          color: highlight ? scheme.tertiaryContainer : null,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      CountUp(
                        int.tryParse('${value ?? 0}') ?? 0,
                        style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, color: foreground),
                      ),
                      Icon(highlight ? Icons.notification_important : icon, color: foreground ?? scheme.primary),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    style: theme.textTheme.bodyMedium?.copyWith(color: foreground ?? scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AppointmentSection extends StatelessWidget {
  const _AppointmentSection(this.title, this.items, this.emptyText, this.onOpen);

  final String title;
  final List<Json> items;
  final String emptyText;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => SectionCard(
    title: title,
    children: [
      if (items.isEmpty)
        ListTile(
          leading: const Icon(Icons.event_available_outlined),
          title: Text(emptyText),
          trailing: onOpen == null ? null : const Icon(Icons.chevron_right),
          onTap: onOpen,
        ),
      for (final item in items)
        ListTile(
          onTap: onOpen,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          leading: DateBadge(item['starts_at'] as String?),
          title: Text((item['user'] as Json?)?['name'] as String? ?? 'Danışan'),
          subtitle: Text(formatDateTime(item['starts_at'] as String?, 'EEEE, HH:mm')),
        ),
    ],
  );
}

/// Bir süredir ölçüm girmeyen danışanlar; buradan aranır ya da yazılır.
class _FollowUpSection extends StatelessWidget {
  const _FollowUpSection(this.data, {required this.canOpenUser});

  final Json data;
  final bool canOpenUser;

  @override
  Widget build(BuildContext context) {
    final users = (data['users'] as List?)?.cast<Json>() ?? const [];
    if (users.isEmpty) return const SizedBox.shrink();

    return SectionCard(
      title: '${data['days']} gündür ölçüm girmeyenler (${data['count']})',
      children: [
        for (final user in users)
          ListTile(
            onTap: canOpenUser
                ? () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => UserDetailPage(id: user['id'] as int, name: user['name'] as String? ?? ''),
                    ),
                  )
                : null,
            title: Text(user['name'] as String? ?? 'Danışan'),
            subtitle: Text('Son ölçüm: ${formatDateTime(user['last_measured_at'] as String?, 'd MMMM y')}'),
            trailing: ContactButtons(user['phone'] as String?, name: user['name'] as String? ?? 'Danışan'),
          ),
      ],
    );
  }
}
