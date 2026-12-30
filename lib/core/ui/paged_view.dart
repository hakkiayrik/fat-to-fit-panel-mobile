import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/paged_list.dart';
import 'motion.dart';
import 'state_views.dart';

/// Sona yaklaşınca sonraki sayfayı isteyen liste.
class PagedView extends StatelessWidget {
  const PagedView({
    super.key,
    required this.paged,
    required this.onLoadMore,
    required this.itemBuilder,
    required this.emptyIcon,
    required this.emptyText,
    this.emptyActionLabel,
    this.onEmptyAction,
  });

  final Paged paged;
  final Future<void> Function() onLoadMore;
  final Widget Function(Json item) itemBuilder;
  final IconData emptyIcon;
  final String emptyText;
  final String? emptyActionLabel;
  final VoidCallback? onEmptyAction;

  Future<void> _loadMore(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await onLoadMore();
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (paged.items.isEmpty) {
      return MessageView(icon: emptyIcon, message: emptyText, actionLabel: emptyActionLabel, onAction: onEmptyAction);
    }

    return NotificationListener<ScrollEndNotification>(
      onNotification: (notification) {
        if (notification.metrics.extentAfter < 300) _loadMore(context);
        return false;
      },
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: paged.items.length + (paged.hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) => index < paged.items.length
            ? KeyedSubtree(
                key: ValueKey(paged.items[index]['id']),
                child: Entrance(index: index, child: itemBuilder(paged.items[index])),
              )
            // Liste ekrana sığıyorsa kaydırma olmaz; bu yüzden buton da var.
            : TextButton(onPressed: () => _loadMore(context), child: const Text('Daha fazla göster')),
      ),
    );
  }
}
