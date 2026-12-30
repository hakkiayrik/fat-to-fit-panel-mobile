import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/paged_list.dart';
import '../../core/session/providers.dart';

enum AppointmentFilter {
  waiting('Onay bekleyen', ['waiting']),
  approved('Onaylı', ['approved']),
  past('Geçmiş', ['completed', 'cancelled', 'rejected']);

  const AppointmentFilter(this.label, this.statuses);

  final String label;
  final List<String> statuses;
}

class AppointmentsNotifier extends PagedNotifier {
  AppointmentsNotifier(this.filter);

  final AppointmentFilter filter;

  @override
  Future<Paged> fetch(int page) async {
    final data = await ref.watch(apiProvider).get('appointment', {
      'page': page,
      'itemsPerPage': 20,
      'status': filter.statuses,
      'sortBy': ['starts_at'],
      // Geçmişte en yeni, diğerlerinde en yakın önce.
      'sortDesc': [filter == AppointmentFilter.past ? 1 : 0],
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
