import 'package:flutter_test/flutter_test.dart';
import 'package:eazyware/repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'dart:io';

void main() {
  sqfliteFfiInit();
  test('R1–6 atomic picking across restarts', () async {
    final dir = Directory.systemTemp.createTempSync();
    Future<Repository> open() =>
        Repository.open(databaseFactoryFfi, '${dir.path}/db');
    var r = await open();
    addTearDown(() async {
      await r.db.close();
      dir.deleteSync(recursive: true);
    });
    await r.pref('language', 'en');
    await expectLater(r.save('kb01', 'a', 'b', 1, 1), throwsA(Fault.duplicate));
    await expectLater(r.save('test', 'a', 'b', -1, 1), throwsA(Fault.invalid));
    final id = await r.create({'CB03': 1, 'MS02': 5, 'KB01': 2});
    expect((await r.lines(id)).map((p) => p['code']), ['KB01', 'MS02', 'CB03']);
    await expectLater(r.finish(id), throwsA(Fault.changed));
    await expectLater(r.pick(id, 'KB01', 'B-02', 2, ''), throwsA(Fault.shelf));
    await expectLater(r.pick(id, 'KB01', 'A-01', 3, ''), throwsA(Fault.amount));
    await r.pick(id, 'KB01', 'A-01', 2, '');
    await r.db.close();
    r = await open();
    expect((await r.prefs())['language'], 'en');
    expect(
      (await r.lines(id)).firstWhere((l) => l['got'] == null)['code'],
      'MS02',
    );
    await expectLater(r.pick(id, 'MS02', 'A-01', 4, ''), throwsA(Fault.amount));
    await expectLater(r.pick(id, 'MS02', 'A-01', 3, ''), throwsA(Fault.reason));
    await r.pick(id, 'MS02', 'A-01', 3, 'Thiếu');
    await r.pick(id, 'CB03', 'B-02', 1, '');
    await Future.wait([r.finish(id), r.finish(id)]);
    await r.db.close();
    r = await open();
    await r.finish(id);
    expect((await r.all()).take(3).map((p) => p['stock']), [10, 0, 23]);
    expect((await r.lines(id))[1]['reason'], 'Thiếu');
  });
}
