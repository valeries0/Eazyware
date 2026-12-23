// Run with flutter test tool/slip_samples.dart to regenerate demo evidence.
import 'dart:io';

import 'package:eazyware/repository.dart';
import 'package:eazyware/sample_store.dart';
import 'package:eazyware/slips.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  test('Create sample count and dispatch PDFs from the same demo', () async {
    final repo = await Repository.open(
      databaseFactoryFfi,
      inMemoryDatabasePath,
      isolated: true,
    );
    addTearDown(repo.db.close);
    await seedDemo(repo);
    final order = (await repo.orders()).first;
    final at = DateTime.now();
    final count = countItems(await repo.all(), await repo.racks(), '');
    for (final dispatch in [true, false]) {
      final pdf = await buildSlipPdf(
        dispatch ? await repo.lines(order['id']) : count,
        order: dispatch ? order : null,
        english: false,
        demo: true,
        at: at,
      );
      await File('docs/v23/${dispatch ? 'dispatch' : 'count'}.pdf')
          .writeAsBytes(pdf);
    }
  });
}
