import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/paged_list.dart';
import '../../core/session/providers.dart';

enum AppointmentFilter {
  waiting('Onay bekleyen', ['waiting']),
  approved('Yaklaşan', ['approved']),
  // Saati geçtiği halde onaylanmamış ya da tamamlandı işaretlenmemiş randevular.
  overdue('Sonuç bekleyen', ['waiting', 'approved']),
  past('Geçmiş', ['completed', 'cancelled', 'rejected']);

  const AppointmentFilter(this.label, this.statuses);

  final String label;
  final List<String> statuses;
}

class AppointmentsNotifier extends PagedNotifier {
  AppointmentsNotifier(this.filter);

  final AppointmentFilter filter;

  /// Sayfalar arasında sınır kaymasın diye liste yenilenene kadar sabit kalır.
  late String _now;

  @override
  Future<Paged> build() {
    _now = DateTime.now().toUtc().toIso8601String();
    return super.build();
  }

  /// Backend `start` için bitişi sonra, `end` için başlangıcı önce olanları döner; bu yüzden
  /// süren randevu hem yaklaşan hem sonuç bekleyen listesinde görünür.
  Json get _range => switch (filter) {
    AppointmentFilter.waiting || AppointmentFilter.approved => {'start': _now},
    // `end` doğrulaması `start` ister; alt sınır olarak çok eski bir tarih verilir.
    AppointmentFilter.overdue => {'start': '2000-01-01T00:00:00Z', 'end': _now},
    AppointmentFilter.past => {},
  };

  @override
  Future<Paged> fetch(int page) async {
    final data = await ref.watch(apiProvider).get('appointment', {
      'page': page,
      'itemsPerPage': 20,
      'status': filter.statuses,
      ..._range,
      'sortBy': ['starts_at'],
      // Saati geçenlerde en yeni, yaklaşanlarda en yakın önce.
      'sortDesc': [filter == AppointmentFilter.past || filter == AppointmentFilter.overdue ? 1 : 0],
    });

    return Paged.fromJson(data as Json);
  }
}

final appointmentsProvider = AsyncNotifierProvider.autoDispose.family<AppointmentsNotifier, Paged, AppointmentFilter>(
  AppointmentsNotifier.new,
  dependencies: [apiProvider],
);

/// Red/iptal nedenleri; `type` değeri `reject` ya da `cancel`.
final reasonsProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  final data = await ref.watch(apiProvider).get('appointment-reason/list');

  return (data as List).cast<Json>();
}, dependencies: [apiProvider]);
