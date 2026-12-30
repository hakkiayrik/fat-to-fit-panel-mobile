import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/session/providers.dart';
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

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(currentSessionProvider);
    final tabs = <({String label, IconData icon, Widget page})>[
      (label: 'Özet', icon: Icons.space_dashboard_outlined, page: const DashboardPage()),
      if (session.can('access-appointment'))
        (label: 'Randevular', icon: Icons.event_outlined, page: const AppointmentsPage()),
      if (session.can('access-user')) (label: 'Danışanlar', icon: Icons.people_outline, page: const UsersPage()),
      (label: 'Profil', icon: Icons.person_outline, page: const ProfilePage()),
    ];

    return Scaffold(
      body: tabs[_index].page,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: [for (final tab in tabs) NavigationDestination(icon: Icon(tab.icon), label: tab.label)],
      ),
    );
  }
}
