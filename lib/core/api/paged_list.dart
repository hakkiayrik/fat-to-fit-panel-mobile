import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';

class Paged {
  const Paged({required this.items, required this.total, required this.page});

  /// Panel koleksiyonlarının biçimi: `{data: [...], links: {current_page, total, per_page}}`.
  factory Paged.fromJson(Json json) {
    final links = json['links'] as Json;

    return Paged(
      items: (json['data'] as List).cast<Json>(),
      total: links['total'] as int,
      page: links['current_page'] as int,
    );
  }

  final List<Json> items;
  final int total;
  final int page;

  bool get hasMore => items.length < total;
}

/// Sonsuz kaydırmalı liste durumu; alt sınıf yalnız tek sayfayı nasıl çekeceğini söyler.
abstract class PagedNotifier extends AsyncNotifier<Paged> {
  bool _loadingMore = false;

  Future<Paged> fetch(int page);

  @override
  Future<Paged> build() => fetch(1);

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || _loadingMore || state.isLoading) return;

    _loadingMore = true;
    try {
      final next = await fetch(current.page + 1);
      // Bu sırada liste kapandıysa (arama/sekme değişti) ya da yenilendiyse eski sayfayı ekleme.
      if (!ref.mounted || state.value != current) return;
      state = AsyncData(Paged(items: [...current.items, ...next.items], total: next.total, page: next.page));
    } finally {
      _loadingMore = false;
    }
  }
}
