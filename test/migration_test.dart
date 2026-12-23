import 'dart:io';

import 'package:eazyware/repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> createV1(String path) async {
  final db = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 1,
      onConfigure: (d) => d.execute('PRAGMA foreign_keys=ON'),
      onCreate: (d, v) async {
        await d.execute(
          'CREATE TABLE products(code TEXT PRIMARY KEY,name TEXT,shelf TEXT,stock INTEGER CHECK(stock>=0),seq INTEGER)',
        );
        await d.execute('CREATE INDEX location ON products(shelf,seq)');
        await d.execute(
          'CREATE TABLE orders(id INTEGER PRIMARY KEY,done INTEGER DEFAULT 0)',
        );
        await d.execute(
          'CREATE TABLE lines(oid INTEGER REFERENCES orders(id),code TEXT REFERENCES products(code),name TEXT,shelf TEXT,seq INTEGER,stock INTEGER,need INTEGER,got INTEGER,reason TEXT,PRIMARY KEY(oid,code))',
        );
        await d.execute('CREATE TABLE prefs(key TEXT PRIMARY KEY,value TEXT)');
        for (final row in [
          ['KB01', 'Bàn phím / Keyboard', 'A-01', 12, 1],
          ['MS02', 'Chuột / Mouse', 'A-01', 3, 2],
          ['CB03', 'Cáp USB / USB cable', 'B-02', 24, 3],
          ['HD04', 'Tai nghe / Headphones', 'C-03', 8, 4],
          ['CH05', 'Củ sạc / Charger', 'C-03', 0, 5],
        ]) {
          await d.rawInsert('INSERT INTO products VALUES(?,?,?,?,?)', row);
        }
        await d.insert('orders', {'id': 5, 'done': 0});
        await d.insert('orders', {'id': 9, 'done': 1});
        await d.rawInsert(
          'INSERT INTO lines(oid,code,name,shelf,seq,stock,need,got,reason) VALUES(?,?,?,?,?,?,?,?,?)',
          [5, 'KB01', 'Bàn phím / Keyboard', 'A-01', 1, 12, 2, 2, ''],
        );
        await d.rawInsert(
          'INSERT INTO lines(oid,code,name,shelf,seq,stock,need,got,reason) VALUES(?,?,?,?,?,?,?,?,?)',
          [5, 'MS02', 'Chuột / Mouse', 'A-01', 2, 3, 5, null, null],
        );
        await d.rawInsert(
          'INSERT INTO lines(oid,code,name,shelf,seq,stock,need,got,reason) VALUES(?,?,?,?,?,?,?,?,?)',
          [9, 'CB03', 'Cáp USB / USB cable', 'B-02', 3, 24, 1, 1, ''],
        );
        await d.insert('prefs', {'key': 'language', 'value': 'en'});
        await d.insert('prefs', {'key': 'theme', 'value': 'dark'});
      },
    ),
  );
  await db.close();
}

void main() {
  sqfliteFfiInit();

  test(
    'fresh database seeds 40 products with original five and MS02 position',
    () async {
      final dir = Directory.systemTemp.createTempSync();
      final repo = await Repository.open(databaseFactoryFfi, '${dir.path}/db');
      addTearDown(() async {
        await repo.db.close();
        dir.deleteSync(recursive: true);
      });

      final products = await repo.all();
      expect(products, hasLength(40));
      expect(products.take(5).map((p) => p['code']), [
        'KB01',
        'MS02',
        'CB03',
        'HD04',
        'CH05',
      ]);
      expect(products.take(5).map((p) => p['stock']), [12, 3, 24, 8, 0]);
      expect(products.map((p) => p['seq']).toSet(), hasLength(40));
      for (final product in products) {
        expect(product['level'], inInclusiveRange(1, 4));
        expect(product['bin'], inInclusiveRange(1, 4));
      }
      final ms02 = products.firstWhere((p) => p['code'] == 'MS02');
      expect(ms02['shelf'], 'A-01');
      expect(ms02['level'], 2);
      expect(ms02['bin'], 3);
    },
  );

  test('save validates and stores nullable level and bin', () async {
    final dir = Directory.systemTemp.createTempSync();
    final repo = await Repository.open(databaseFactoryFfi, '${dir.path}/db');
    addTearDown(() async {
      await repo.db.close();
      dir.deleteSync(recursive: true);
    });

    await expectLater(
      repo.save('T01', 'Test', 'A-01', 1, 41, level: 0, bin: 1),
      throwsA(Fault.invalid),
    );
    await expectLater(
      repo.save('T01', 'Test', 'A-01', 1, 41, level: 1, bin: 5),
      throwsA(Fault.invalid),
    );
    await repo.save('T01', 'Test', 'A-01', 1, 41);
    var saved = (await repo.all()).firstWhere((p) => p['code'] == 'T01');
    expect(saved['level'], isNull);
    expect(saved['bin'], isNull);
    await repo.save('T01', 'Test', 'A-01', 2, 41, edit: true, level: 4, bin: 2);
    saved = (await repo.all()).firstWhere((p) => p['code'] == 'T01');
    expect(saved['stock'], 2);
    expect(saved['level'], 4);
    expect(saved['bin'], 2);
  });

  test('orders include timestamps and cancel does not deduct stock', () async {
    final dir = Directory.systemTemp.createTempSync();
    final repo = await Repository.open(databaseFactoryFfi, '${dir.path}/db');
    addTearDown(() async {
      await repo.db.close();
      dir.deleteSync(recursive: true);
    });

    final before = DateTime.now().millisecondsSinceEpoch;
    final id = await repo.create({'KB01': 2, 'MS02': 5, 'CB03': 1});
    final after = DateTime.now().millisecondsSinceEpoch;
    await repo.pick(id, 'KB01', 'A-01', 2, '');
    var order = (await repo.orders()).single;
    expect(order['id'], id);
    expect(order['done'], 0);
    expect(order['createdAt'], inInclusiveRange(before, after));
    expect(order['completedAt'], isNull);

    await repo.cancel(id);
    order = (await repo.orders()).single;
    expect(order['done'], 2);
    expect(order['createdAt'], inInclusiveRange(before, after));
    expect(order['completedAt'], isNull);
    expect(
      (await repo.lines(id)).firstWhere((l) => l['code'] == 'KB01')['got'],
      2,
    );
    expect((await repo.all()).first['stock'], 12);

    await repo.finish(id);
    expect((await repo.orders()).single['done'], 2);
    expect((await repo.all()).first['stock'], 12);
    await expectLater(
      repo.pick(id, 'MS02', 'A-01', 3, ''),
      throwsA(Fault.changed),
    );

    final second = await repo.create({'KB01': 1});
    await repo.pick(second, 'KB01', 'A-01', 1, '');
    await repo.finish(second);
    final completed = (await repo.orders()).firstWhere(
      (o) => o['id'] == second,
    );
    expect(completed['done'], 1);
    expect(completed['createdAt'], isA<int>());
    expect(completed['completedAt'], isA<int>());
    final completedAt = completed['completedAt'];
    expect((await repo.all()).first['stock'], 11);

    await repo.cancel(second);
    final stillCompleted = (await repo.orders()).firstWhere(
      (o) => o['id'] == second,
    );
    expect(stillCompleted['done'], 1);
    expect(stillCompleted['completedAt'], completedAt);
  });

  test(
    'revise edits confirmed lines only on active orders atomically',
    () async {
      final dir = Directory.systemTemp.createTempSync();
      final repo = await Repository.open(databaseFactoryFfi, '${dir.path}/db');
      addTearDown(() async {
        await repo.db.close();
        dir.deleteSync(recursive: true);
      });

      final id = await repo.create({'KB01': 2, 'MS02': 5});
      await expectLater(
        repo.pick(id, 'KB01', 'A-01', 1, 'Short', revise: true),
        throwsA(Fault.changed),
      );
      await repo.pick(id, 'KB01', 'A-01', 2, '');
      await expectLater(
        repo.pick(id, 'KB01', 'A-01', 1, 'Short'),
        throwsA(Fault.changed),
      );
      await expectLater(
        repo.pick(id, 'KB01', 'A-01', 1, '', revise: true),
        throwsA(Fault.reason),
      );
      await expectLater(
        repo.pick(id, 'KB01', 'A-01', 3, 'Short', revise: true),
        throwsA(Fault.amount),
      );
      await expectLater(
        repo.pick(id, 'KB01', 'B-02', 1, 'Short', revise: true),
        throwsA(Fault.shelf),
      );
      var line = (await repo.lines(id)).firstWhere((l) => l['code'] == 'KB01');
      expect(line['got'], 2);
      expect(line['reason'], '');

      await repo.pick(id, 'KB01', 'A-01', 1, 'Short', revise: true);
      line = (await repo.lines(id)).firstWhere((l) => l['code'] == 'KB01');
      expect(line['got'], 1);
      expect(line['reason'], 'Short');
      await repo.pick(id, 'KB01', 'A-01', 2, '', revise: true);
      line = (await repo.lines(id)).firstWhere((l) => l['code'] == 'KB01');
      expect(line['got'], 2);
      expect(line['reason'], '');

      await repo.pick(id, 'MS02', 'A-01', 2, 'Thiếu');
      await repo.pick(id, 'MS02', 'A-01', 3, 'Thiếu', revise: true);
      await repo.finish(id);
      await repo.finish(id);
      final stocks = (await repo.all()).take(2).map((p) => p['stock']).toList();
      expect(stocks, [10, 0]);
      await expectLater(
        repo.pick(id, 'KB01', 'A-01', 1, 'Short', revise: true),
        throwsA(Fault.changed),
      );
    },
  );

  test(
    'migration preserves v1 data and reopening keeps schema and rows',
    () async {
      final dir = Directory.systemTemp.createTempSync();
      final path = '${dir.path}/db';
      await createV1(path);
      var repo = await Repository.open(databaseFactoryFfi, path);
      addTearDown(() async {
        await repo.db.close();
        dir.deleteSync(recursive: true);
      });

      Future<void> verify() async {
        expect(await repo.db.getVersion(), 4);
        final products = await repo.all();
        expect(products, hasLength(5));
        expect(products.map((p) => p['code']), [
          'KB01',
          'MS02',
          'CB03',
          'HD04',
          'CH05',
        ]);
        expect(products.map((p) => p['stock']), [12, 3, 24, 8, 0]);
        expect(products.map((p) => p['shelf']), [
          'A-01',
          'A-01',
          'B-02',
          'C-03',
          'C-03',
        ]);
        expect(
          products.every((p) => p['level'] == null && p['bin'] == null),
          isTrue,
        );
        final prefs = await repo.prefs();
        expect(prefs['language'], 'en');
        expect(prefs['theme'], 'dark');
        final orders = await repo.orders();
        expect(orders.map((o) => o['id']), [9, 5]);
        final active = orders.firstWhere((o) => o['id'] == 5);
        expect(active['done'], 0);
        expect(active['createdAt'], isNull);
        expect(active['completedAt'], isNull);
        expect(active['total'], 2);
        expect(active['picked'], 1);
        expect(active['units'], 7);
        final history = orders.firstWhere((o) => o['id'] == 9);
        expect(history['done'], 1);
        expect(history['createdAt'], isNull);
        expect(history['completedAt'], isNull);
        final activeLines = await repo.lines(5);
        expect(activeLines.map((l) => l['code']), ['KB01', 'MS02']);
        expect(activeLines[0]['got'], 2);
        expect(activeLines[1]['got'], isNull);
        expect(activeLines[1]['reason'], isNull);
        expect(
          activeLines.every((l) => l['level'] == null && l['bin'] == null),
          isTrue,
        );
        final historyLines = await repo.lines(9);
        expect(historyLines.single['code'], 'CB03');
        expect(historyLines.single['got'], 1);
        expect(historyLines.single['shelf'], 'B-02');
      }

      await verify();
      await repo.db.close();
      repo = await Repository.open(databaseFactoryFfi, path);
      await verify();
      await repo.db.close();
      repo = await Repository.open(databaseFactoryFfi, path);
      await verify();
    },
  );
}
