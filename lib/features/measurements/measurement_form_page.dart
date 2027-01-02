import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/session/providers.dart';
import '../../core/ui/state_views.dart';

/// Kurumun aktif ölçüm parametreleri.
final metricParamsProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  final data = await ref.watch(apiProvider).get('body-metric-param') as Json;

  return (data['data'] as List).cast<Json>().where((p) => p['status'] == 1).toList();
}, dependencies: [apiProvider]);

class MeasurementFormPage extends ConsumerStatefulWidget {
  const MeasurementFormPage({super.key, required this.userId});

  final int userId;

  @override
  ConsumerState<MeasurementFormPage> createState() => _MeasurementFormPageState();
}

class _MeasurementFormPageState extends ConsumerState<MeasurementFormPage> {
  final _form = GlobalKey<FormState>();
  final _fields = <int, TextEditingController>{};
  DateTime _date = DateTime.now();
  bool _busy = false;

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  /// Türkçe klavyedeki virgül sunucunun beklediği noktaya çevrilir.
  static String _normalize(Json param, String text) =>
      param['type'] == 'text' ? text.trim() : text.trim().replaceAll(',', '.');

  Future<void> _save(List<Json> params) async {
    if (_busy || !_form.currentState!.validate()) return;

    final values = [
      for (final param in params)
        if (_fields[param['id']]?.text.trim() case final String text when text.isNotEmpty)
          {'body_metric_param_id': param['id'], 'value': _normalize(param, text)},
    ];
    final messenger = ScaffoldMessenger.of(context);
    if (values.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('En az bir değer gir.')));
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(apiProvider).post('user/${widget.userId}/body-metric', {
        'measured_at': DateFormat('yyyy-MM-dd').format(_date),
        'values': values,
      });
      messenger.showSnackBar(const SnackBar(content: Text('Ölçüm kaydedildi.')));
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Yeni ölçüm')),
    body: AsyncBody<List<Json>>(
      value: ref.watch(metricParamsProvider),
      onRetry: () => ref.refresh(metricParamsProvider.future),
      builder: (params) => params.isEmpty
          ? const MessageView(icon: Icons.straighten, message: 'Tanımlı ölçüm parametresi yok.')
          : Form(
              key: _form,
              // Tüm alanlar ağaçta kalsın: ekran dışındakiler de doğrulanır.
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.event),
                      label: Text(DateFormat('d MMMM y', 'tr').format(_date)),
                    ),
                    for (final param in params) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _fields.putIfAbsent(param['id'] as int, TextEditingController.new),
                        keyboardType: param['type'] == 'text'
                            ? TextInputType.text
                            : const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          labelText: param['label'] as String? ?? '',
                          suffixText: param['unit'] as String?,
                        ),
                        validator: (text) {
                          if (param['type'] == 'text' || (text ?? '').trim().isEmpty) return null;
                          final number = double.tryParse(_normalize(param, text!));

                          return number == null || number <= 0 ? 'Sıfırdan büyük bir sayı gir' : null;
                        },
                      ),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _busy ? null : () => _save(params),
                      child: _busy
                          ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('Kaydet'),
                    ),
                  ],
                ),
              ),
            ),
    ),
  );
}
