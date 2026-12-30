import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/session/providers.dart';
import '../appointments/appointments_data.dart';
import '../appointments/appointments_page.dart';
import '../dashboard/dashboard_page.dart';
import '../profile/profile_page.dart';
import '../users/users_page.dart';

/// Alt menü yöneticinin izinlerine göre kurulur.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _index = 0;
  int _appointmentTab = 0;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(currentSessionProvider);
    final canAppointments = session.can('access-appointment');
    final canUsers = session.can('access-user');
    // Alt menü sırası: Özet, (Randevular), (Danışanlar), Profil.
    const appointmentsIndex = 1;
    final usersIndex = canAppointments ? 2 : 1;
    final tabs = <({String label, IconData icon, IconData active, Widget page})>[
      (
        label: 'Özet',
        icon: Icons.space_dashboard_outlined,
        active: Icons.space_dashboard,
        page: DashboardPage(
          onOpenAppointments: canAppointments
              ? (AppointmentFilter filter) => setState(() {
                  _appointmentTab = filter.index;
                  _index = appointmentsIndex;
                })
              : null,
          onOpenUsers: canUsers ? () => setState(() => _index = usersIndex) : null,
        ),
      ),
      if (canAppointments)
        (
          label: 'Randevular',
          icon: Icons.event_outlined,
          active: Icons.event,
          page: AppointmentsPage(initialTab: _appointmentTab),
        ),
      if (canUsers) (label: 'Danışanlar', icon: Icons.people_outline, active: Icons.people, page: const UsersPage()),
      (label: 'Profil', icon: Icons.person_outline, active: Icons.person, page: const ProfilePage()),
    ];

    return Scaffold(
      body: tabs[_index].page,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() {
          _index = index;
          _appointmentTab = 0;
        }),
        destinations: [
          for (final tab in tabs)
            NavigationDestination(icon: Icon(tab.icon), selectedIcon: Icon(tab.active), label: tab.label),
        ],
      ),
    );
  }
}
