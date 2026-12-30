import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/paged_list.dart';
import '../../core/session/providers.dart';
import '../../core/ui/components.dart';
import '../../core/ui/paged_view.dart';
import '../../core/ui/state_views.dart';
import 'user_detail_page.dart';

class UsersNotifier extends PagedNotifier {
  UsersNotifier(this.search);

  final String search;

  @override
  Future<Paged> fetch(int page) async {
    final data = await ref.watch(apiProvider).get('user', {
      'page': page,
      'itemsPerPage': 30,
      if (search.isNotEmpty) 'search': search,
    });

    return Paged.fromJson(data as Json);
  }
}

final usersProvider = AsyncNotifierProvider.autoDispose.family<UsersNotifier, Paged, String>(
  UsersNotifier.new,
  dependencies: [apiProvider],
);

class UsersPage extends ConsumerStatefulWidget {
  const UsersPage({super.key});

  @override
  ConsumerState<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends ConsumerState<UsersPage> {
  final _field = TextEditingController();
  Timer? _debounce;
  String _search = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _field.dispose();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => setState(() => _search = value.trim()));
  }

  void _clearSearch() {
    _debounce?.cancel();
    _field.clear();
    setState(() => _search = '');
  }

  @override
  Widget build(BuildContext context) {
    final provider = usersProvider(_search);
    // Detay ucu backend'de `edit-user` izni istiyor.
    final canOpen = ref.watch(currentSessionProvider).can('edit-user');

    return Scaffold(
      appBar: AppBar(title: const Text('Danışanlar')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _field,
              onChanged: _onSearch,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(hintText: 'Ad ya da e-posta ara', prefixIcon: Icon(Icons.search)),
            ),
          ),
          Expanded(
            child: AsyncBody<Paged>(
              value: ref.watch(provider),
              onRetry: () => ref.refresh(provider.future),
              builder: (paged) => PagedView(
                paged: paged,
                onLoadMore: () => ref.read(provider.notifier).loadMore(),
                emptyIcon: Icons.person_search_outlined,
                emptyText: 'Danışan bulunamadı.',
                emptyActionLabel: _search.isEmpty ? null : 'Aramayı temizle',
                onEmptyAction: _clearSearch,
                itemBuilder: (user) => Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    leading: Hero(
                      tag: 'user-${user['id']}',
                      child: InitialsAvatar('${user['first_name']} ${user['last_name']}'),
                    ),
                    title: Text('${user['first_name']} ${user['last_name']}'),
                    subtitle: Text(user['email'] as String? ?? ''),
                    trailing: canOpen ? const Icon(Icons.chevron_right) : null,
                    onTap: canOpen
                        ? () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => UserDetailPage(
                                id: user['id'] as int,
                                name: '${user['first_name']} ${user['last_name']}',
                              ),
                            ),
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
