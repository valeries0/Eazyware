import 'dart:convert';

import 'package:eazyware/repository.dart';
import 'package:eazyware/slips.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final items = <RecordMap>[
    for (int i = 0; i < 144; i++)
      {
        'code': 'SKU-$i',
        'name': i == 0 ? 'A' * 650 : 'Chuột / Mouse',
        'shelf': i == 0 ? 'B-01' : 'A-01',
        'stock': 12,
        'oid': 3,
        'need': 8,
        'got': i % 5,
      },
  ];
  final at = DateTime(2026, 12, 23);
  test('Count uses location order and category search without changing original rows', () {
    final result = countItems(items, [
      {'code': 'A-01'},
      {'code': 'B-01', 'note': 'Đồ điện'},
    ], 'do dien');
    expect(result.single['code'], 'SKU-0');
    expect(
      countItems(items, [
        {'code': 'A-01'},
        {'code': 'B-01'},
      ], '').first['shelf'],
      'A-01',
    );
    expect(items.first['shelf'], 'B-01');
  });
  test(
    'Do not dispatch drafts, cancelled orders or lines from another order',
    () async {
      for (final o in [
        {'id': 3, 'done': 0},
        {'id': 3, 'done': 2},
        {'id': 4, 'done': 1},
      ]) {
        await expectLater(
          buildSlipPdf(items, order: o, english: false, demo: true, at: at),
          throwsStateError,
        );
      }
    },
  );
  test('Vietnamese count and English dispatch paginate with embedded offline fonts', () async {
    for (final dispatch in [true, false]) {
      final bytes = await buildSlipPdf(
        items,
        order: dispatch ? {'id': 3, 'done': 1} : null,
        english: dispatch,
        demo: true,
        at: at,
      );
      final pdf = latin1.decode(bytes);
      expect(pdf, startsWith('%PDF-'));
      expect(RegExp(r'/Type\s*/Page\b').allMatches(pdf).length, greaterThan(1));
      expect(pdf, contains('/FontFile2'));
    }
  });
}
