import 'package:flutter/material.dart';

class FieldSpec {
  const FieldSpec(this.key, this.label, {this.required = false, this.number = false, this.lines = 1, this.max = 255});

  final String key;
  final String label;
  final bool required;
  final bool number;
  final int lines;
  final int max;
}

/// Birkaç metin alanını tek pencerede düzenler. Boş alanlar `null` döner; vazgeçilirse sonuç `null`.
Future<Map<String, String?>?> showFieldsDialog(
  BuildContext context, {
  required String title,
  required List<FieldSpec> fields,
  Map<String, dynamic> initial = const {},
}) => showDialog<Map<String, String?>>(
  context: context,
  builder: (_) => _FieldsDialog(title: title, fields: fields, initial: initial),
);

class _FieldsDialog extends StatefulWidget {
  const _FieldsDialog({required this.title, required this.fields, required this.initial});

  final String title;
  final List<FieldSpec> fields;
  final Map<String, dynamic> initial;

  @override
  State<_FieldsDialog> createState() => _FieldsDialogState();
}

class _FieldsDialogState extends State<_FieldsDialog> {
  final _form = GlobalKey<FormState>();
  late final _controllers = {
    for (final field in widget.fields)
      field.key: TextEditingController(text: widget.initial[field.key]?.toString() ?? ''),
  };

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String _text(FieldSpec field) {
    final text = _controllers[field.key]!.text.trim();

    return field.number ? text.replaceAll(',', '.') : text;
  }

  String? _validate(FieldSpec field) {
    final text = _text(field);
    if (text.isEmpty) return field.required ? 'Bu alan zorunlu' : null;
    if (!field.number) return null;
    final number = double.tryParse(text);

    return number == null || number < 0 || number > 99999 ? '0 ile 99999 arası bir sayı gir' : null;
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(context, <String, String?>{
      for (final field in widget.fields) field.key: _text(field).isEmpty ? null : _text(field),
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    scrollable: true,
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, field) in widget.fields.indexed) ...[
            if (index > 0) const SizedBox(height: 12),
            TextFormField(
              controller: _controllers[field.key],
              autofocus: index == 0,
              minLines: 1,
              maxLines: field.lines,
              maxLength: field.number ? null : field.max,
              keyboardType: field.number
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : (field.lines > 1 ? TextInputType.multiline : TextInputType.text),
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: field.label, counterText: ''),
              validator: (_) => _validate(field),
            ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
      FilledButton(onPressed: _submit, child: const Text('Tamam')),
    ],
  );
}
