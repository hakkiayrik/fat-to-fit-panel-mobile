import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Yükleniyor / hata / veri durumlarını tek yerden yönetir; aşağı çekince yeniler.
class AsyncBody<T> extends StatelessWidget {
  const AsyncBody({super.key, required this.value, required this.onRetry, required this.builder});

  final AsyncValue<T> value;
  final Future<void> Function() onRetry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) => value.when(
    skipLoadingOnReload: true,
    data: (data) => RefreshIndicator(onRefresh: onRetry, child: builder(data)),
    loading: () => const Center(child: CircularProgressIndicator()),
    error: (error, _) => MessageView(
      icon: Icons.cloud_off_outlined,
      message: error.toString(),
      actionLabel: 'Tekrar dene',
      onAction: onRetry,
    ),
  );
}

/// Boş ve hata durumları.
class MessageView extends StatelessWidget {
  const MessageView({super.key, required this.icon, required this.message, this.actionLabel, this.onAction});

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  // İçerik ortalanır ama kaydırma alanı tüm yüksekliği kaplar; aşağı çekme her yerden çalışır.
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: constraints.maxWidth, minHeight: constraints.maxHeight),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 48, color: Theme.of(context).colorScheme.outline),
                const SizedBox(height: 16),
                Text(message, textAlign: TextAlign.center),
                if (actionLabel != null) ...[
                  const SizedBox(height: 16),
                  FilledButton.tonal(onPressed: onAction, child: Text(actionLabel!)),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// ISO 8601 tarihi cihazın saat diliminde biçimler.
String formatDateTime(String? iso, [String pattern = 'd MMMM EEEE, HH:mm']) {
  final date = DateTime.tryParse(iso ?? '')?.toLocal();

  return date == null ? '-' : DateFormat(pattern, 'tr').format(date);
}
