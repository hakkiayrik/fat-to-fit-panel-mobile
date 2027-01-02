import '../../core/api/api_client.dart';

/// Düzenlenen programın gün → bölüm → madde ağacı.
///
/// Güncellemede sunucu tüm ağacı gelenle değiştirir; bu yüzden ekranda gösterilmeyen alanlar
/// (`meta` gibi) da haritalarda tutulup geri gönderilir.
List<Json> children(Json node, String key) =>
    (node[key] ??= <Json>[]) is List<Json> ? node[key] as List<Json> : node[key] = _copy(node[key] as List);

List<Json> _copy(List<dynamic> list) => [for (final item in list) Json.of(item as Json)];

/// Sıra dizideki yerdir: eski `display_order` kalırsa silme sonrası eklenenler araya girer.
Json toPayload(Json node) => {
  for (final entry in node.entries)
    if (!const {'id', 'display_order', 'created_at', 'updated_at'}.contains(entry.key))
      entry.key: const {'days', 'sections', 'items'}.contains(entry.key)
          ? [for (final child in entry.value as List? ?? const []) toPayload(child as Json)]
          : entry.value,
};

int nextDayNumber(List<Json> days) =>
    days.fold(0, (max, day) => (day['day_number'] as int) > max ? day['day_number'] as int : max) + 1;

/// `"150.00"` → `"150"`, `"1.50"` → `"1.5"`.
String formatAmount(Object? amount) {
  final text = amount?.toString() ?? '';

  return text.contains('.') ? text.replaceFirst(RegExp(r'\.?0+$'), '') : text;
}
