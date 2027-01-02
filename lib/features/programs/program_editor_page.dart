import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/session/providers.dart';
import '../../core/ui/components.dart';
import '../../core/ui/fields_dialog.dart';
import '../../core/ui/state_views.dart';
import 'program_draft.dart';
import 'programs_page.dart';

typedef _ProgramRef = ({int userId, int programId});

final programProvider = FutureProvider.autoDispose.family<Json, _ProgramRef>(
  (ref, id) async => await ref.watch(apiProvider).get('user/${id.userId}/program/${id.programId}') as Json,
  dependencies: [apiProvider],
);

const _dayFields = [FieldSpec('title', 'Gün başlığı'), FieldSpec('notes', 'Not', lines: 4, max: 5000)];
const _sectionFields = [
  FieldSpec('title', 'Bölüm adı (Kahvaltı, Isınma...)', required: true),
  FieldSpec('time_label', 'Saat / zaman', max: 50),
  FieldSpec('description', 'Açıklama', lines: 4, max: 5000),
];
const _itemFields = [
  FieldSpec('title', 'Besin / hareket', required: true),
  FieldSpec('amount', 'Miktar', number: true),
  FieldSpec('unit', 'Birim (gr, adet, tekrar...)', max: 50),
  FieldSpec('description', 'Açıklama', lines: 4, max: 5000),
];

/// `programId` verilmezse yeni program oluşturur.
class ProgramEditorPage extends ConsumerWidget {
  const ProgramEditorPage({super.key, required this.userId, this.programId});

  final int userId;
  final int? programId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = programId;
    if (id == null) return _Editor(userId: userId);

    final provider = programProvider((userId: userId, programId: id));

    return ref
        .watch(provider)
        .when(
          data: (program) => _Editor(userId: userId, program: program),
          loading: () => Scaffold(appBar: AppBar(), body: const SkeletonList()),
          error: (error, _) => Scaffold(
            appBar: AppBar(),
            body: MessageView(
              icon: Icons.cloud_off_outlined,
              message: error.toString(),
              actionLabel: 'Tekrar dene',
              onAction: () => ref.invalidate(provider),
            ),
          ),
        );
  }
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({required this.userId, this.program});

  final int userId;
  final Json? program;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  final _form = GlobalKey<FormState>();

  late final Json _draft = {
    'type': widget.program?['type'] ?? 'diet',
    'status': widget.program?['status'] ?? 'active',
    'start_date': widget.program?['start_date'] ?? _day(DateTime.now()),
    'end_date': widget.program?['end_date'],
    'days': widget.program?['days'] ?? <Json>[],
  };
  late final _title = TextEditingController(text: widget.program?['title'] as String? ?? '');
  late final _description = TextEditingController(text: widget.program?['description'] as String? ?? '');

  bool _dirty = false;
  bool _busy = false;

  static String _day(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  void _change(VoidCallback change) => setState(() {
    change();
    _dirty = true;
  });

  Future<void> _edit(Json node, String title, List<FieldSpec> fields) async {
    final result = await showFieldsDialog(
      context,
      title: title,
      fields: fields,
      initial: {...node, if (node['amount'] != null) 'amount': formatAmount(node['amount'])},
    );
    if (result != null && mounted) _change(() => node.addAll(result));
  }

  Future<void> _add(List<Json> list, String title, List<FieldSpec> fields, [Json base = const {}]) async {
    final result = await showFieldsDialog(context, title: title, fields: fields);
    if (result != null && mounted) _change(() => list.add({...base, ...result}));
  }

  Future<bool> _confirm(String message, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(message),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(action)),
          ],
        ),
      ) ??
      false;

  Future<void> _remove(List<Json> list, Json node, String label) async {
    if (await _confirm('$label silinsin mi?', 'Sil') && mounted) _change(() => list.remove(node));
  }

  Future<void> _pickDate(String key) async {
    final start = DateTime.parse(_draft['start_date'] as String);
    final current = DateTime.tryParse(_draft[key] as String? ?? '') ?? start;
    final first = key == 'end_date' ? start : DateTime(2000);
    final picked = await showDatePicker(
      context: context,
      initialDate: current.isBefore(first) ? first : current,
      firstDate: first,
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;

    _change(() {
      _draft[key] = _day(picked);
      // Bitiş başlangıçtan önce kalamaz.
      final end = _draft['end_date'] as String?;
      if (end != null && end.compareTo(_draft['start_date'] as String) < 0) _draft['end_date'] = null;
    });
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;

    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final api = ref.read(apiProvider);
    final path = 'user/${widget.userId}/program';
    final id = widget.program?['id'] as int?;
    final body = toPayload({
      ..._draft,
      'title': _title.text.trim(),
      'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
    });

    try {
      await (id == null ? api.post(path, body) : api.put('$path/$id', body));
      messenger.showSnackBar(const SnackBar(content: Text('Program kaydedildi.')));
      if (id != null) ref.invalidate(programProvider((userId: widget.userId, programId: id)));
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _dateButton(String key, String label) {
    final value = _draft[key] as String?;

    return OutlinedButton.icon(
      onPressed: () => _pickDate(key),
      icon: const Icon(Icons.event),
      label: Text(value == null ? label : '$label: ${formatDateTime(value, 'd MMM y')}'),
    );
  }

  Widget _menu(String tooltip, VoidCallback onEdit, VoidCallback onDelete) => PopupMenuButton<VoidCallback>(
    tooltip: tooltip,
    onSelected: (action) => action(),
    itemBuilder: (_) => [
      PopupMenuItem(value: onEdit, child: const Text('Düzenle')),
      PopupMenuItem(value: onDelete, child: const Text('Sil')),
    ],
  );

  Widget _dayCard(List<Json> days, Json day) {
    final sections = children(day, 'sections');
    final name = '${day['day_number']}. gün';
    final title = day['title'] as String?;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        key: ObjectKey(day),
        initiallyExpanded: widget.program == null,
        shape: const Border(),
        title: Text(title == null ? name : '$name · $title'),
        subtitle: day['notes'] == null
            ? null
            : Text(day['notes'] as String, maxLines: 2, overflow: TextOverflow.ellipsis),
        childrenPadding: const EdgeInsets.only(bottom: 8),
        children: [
          for (final section in sections) ..._sectionRows(sections, section),
          OverflowBar(
            alignment: MainAxisAlignment.center,
            children: [
              if (sections.length < 10)
                TextButton.icon(
                  onPressed: () => _add(sections, 'Yeni bölüm', _sectionFields),
                  icon: const Icon(Icons.add),
                  label: const Text('Bölüm ekle'),
                ),
              TextButton(onPressed: () => _edit(day, name, _dayFields), child: const Text('Günü düzenle')),
              TextButton(onPressed: () => _remove(days, day, name), child: const Text('Günü sil')),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _sectionRows(List<Json> sections, Json section) {
    final items = children(section, 'items');
    final title = section['title'] as String? ?? '';
    final time = section['time_label'] as String?;

    return [
      const Divider(height: 1),
      ListTile(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: time == null ? null : Text(time),
        trailing: _menu(
          'Bölüm işlemleri',
          () => _edit(section, 'Bölüm', _sectionFields),
          () => _remove(sections, section, title),
        ),
      ),
      for (final item in items)
        ListTile(
          dense: true,
          contentPadding: const EdgeInsets.only(left: 32, right: 24),
          title: Text(item['title'] as String? ?? ''),
          subtitle: Text('${formatAmount(item['amount'])} ${item['unit'] ?? ''}'.trim()),
          onTap: () => _edit(item, 'Madde', _itemFields),
          trailing: IconButton(
            tooltip: 'Maddeyi sil',
            icon: const Icon(Icons.close),
            onPressed: () => _remove(items, item, item['title'] as String? ?? 'Madde'),
          ),
        ),
      if (items.length < 30)
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 20),
            child: TextButton.icon(
              onPressed: () => _add(items, 'Yeni madde', _itemFields),
              icon: const Icon(Icons.add),
              label: const Text('Madde ekle'),
            ),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final days = children(_draft, 'days');

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirm('Kaydedilmemiş değişiklikler silinsin mi?', 'Çık')) navigator.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.program == null ? 'Yeni program' : 'Programı düzenle'),
          actions: [TextButton(onPressed: _busy ? null : _save, child: const Text('Kaydet'))],
        ),
        body: Form(
          key: _form,
          // Başlık alanı ekran dışında kalsa da doğrulanabilsin diye tembel liste kullanılmaz.
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<String>(
                  segments: [
                    for (final type in programTypes.entries) ButtonSegment(value: type.key, label: Text(type.value)),
                  ],
                  selected: {_draft['type'] as String},
                  onSelectionChanged: (selected) => _change(() => _draft['type'] = selected.first),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _title,
                  maxLength: 255,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => _dirty ? null : _change(() {}),
                  decoration: const InputDecoration(labelText: 'Başlık', counterText: ''),
                  validator: (value) => (value?.trim().isEmpty ?? true) ? 'Bu alan zorunlu' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _description,
                  maxLength: 5000,
                  minLines: 1,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => _dirty ? null : _change(() {}),
                  decoration: const InputDecoration(labelText: 'Açıklama', counterText: ''),
                ),
                const SizedBox(height: 12),
                _dateButton('start_date', 'Başlangıç'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: _dateButton('end_date', 'Bitiş')),
                    if (_draft['end_date'] != null)
                      IconButton(
                        tooltip: 'Bitiş tarihini kaldır',
                        onPressed: () => _change(() => _draft['end_date'] = null),
                        icon: const Icon(Icons.close),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _draft['status'] as String,
                  decoration: const InputDecoration(labelText: 'Durum', helperText: 'Pasif programı danışan görmez'),
                  items: [
                    for (final status in programStatuses.entries)
                      DropdownMenuItem(value: status.key, child: Text(status.value)),
                  ],
                  onChanged: (value) => _change(() => _draft['status'] = value!),
                ),
                const SizedBox(height: 20),
                for (final day in days) _dayCard(days, day),
                if (days.length < 90)
                  OutlinedButton.icon(
                    onPressed: () => _change(() => days.add({'day_number': nextDayNumber(days)})),
                    icon: const Icon(Icons.add),
                    label: const Text('Gün ekle'),
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _busy ? null : _save,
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
}
