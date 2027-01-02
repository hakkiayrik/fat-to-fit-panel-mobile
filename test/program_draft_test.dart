import 'package:fat_to_fit_panel/core/api/api_client.dart';
import 'package:fat_to_fit_panel/features/programs/program_draft.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('gönderilen ağaç sunucu alanlarını atar, gösterilmeyenleri korur', () {
    final program = <String, dynamic>{
      'title': 'Diyet',
      'days': <dynamic>[
        <String, dynamic>{
          'id': 1,
          'day_number': 2,
          'display_order': 0,
          'sections': <dynamic>[
            <String, dynamic>{
              'title': 'Kahvaltı',
              'items': <dynamic>[
                <String, dynamic>{
                  'id': 9,
                  'title': 'Yumurta',
                  'meta': {'set': 3},
                  'display_order': 4,
                },
              ],
            },
          ],
        },
      ],
    };

    final days = children(program, 'days');
    children(children(days.single, 'sections').single, 'items').add(<String, dynamic>{'title': 'Peynir'});
    final payload = toPayload(program);

    expect((payload['days'] as List).single, {
      'day_number': 2,
      'sections': [
        {
          'title': 'Kahvaltı',
          'items': [
            {
              'title': 'Yumurta',
              'meta': {'set': 3},
            },
            {'title': 'Peynir'},
          ],
        },
      ],
    });
    expect(nextDayNumber(days), 3);
    expect(nextDayNumber(<Json>[]), 1);
  });

  test('miktardaki gereksiz sıfırlar atılır', () {
    expect(formatAmount('150.00'), '150');
    expect(formatAmount('1.50'), '1.5');
    expect(formatAmount('100'), '100');
    expect(formatAmount(null), '');
  });
}
