import 'dart:io';

import 'package:eazyware/repository.dart';
import 'package:eazyware/demand.dart';
import 'package:eazyware/warehouse.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test(
    'v2 legacy migration, rack directory, logs and demand after reopening',
    () async {
      final dir = Directory.systemTemp.createTempSync();
      final file = '${dir.path}/upgrade.db';
      final factory = databaseFactoryFfi;
      final old = await factory.openDatabase(
        file,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (d, _) async {
            for (final sql in [
              'CREATE TABLE products(code TEXT PRIMARY KEY,name TEXT,shelf TEXT,stock INTEGER,seq INTEGER,level INTEGER,bin INTEGER)',
              'CREATE TABLE orders(id INTEGER PRIMARY KEY,done INTEGER DEFAULT 0,createdAt INTEGER,completedAt INTEGER)',
              'CREATE TABLE lines(oid INTEGER,code TEXT,name TEXT,shelf TEXT,seq INTEGER,stock INTEGER,need INTEGER,got INTEGER,reason TEXT,level INTEGER,bin INTEGER,PRIMARY KEY(oid,code))',
              'CREATE TABLE prefs(key TEXT PRIMARY KEY,value TEXT)',
              "INSERT INTO products VALUES ('P','Sổ tay','OLD-09',12,1,2,1)",
              "INSERT INTO products VALUES ('Q','Bút','BÚT',8,2,null,null)",
              "INSERT INTO orders VALUES(1,0,100,null)",
              "INSERT INTO lines SELECT 1,code,name,shelf,seq,stock,3,null,null,level,bin FROM products WHERE code='P'",
            ]) {
              await d.execute(sql);
            }
          },
        ),
      );
      await old.close();
      var repo = await Repository.open(factory, file);
      addTearDown(() async {
        await repo.db.close();
        dir.deleteSync(recursive: true);
      });
      expect((await repo.all()).length, 2);
      await repo.addRacks('OLD', 2);
      await repo.setRowNote('OLD', 'Văn phòng');
      await repo.setRackNote('OLD-11', 'Sổ tay • Lô 1');
      await repo.save('Z', 'Vở', 'Z-19', 4, 3);
      await expectLater(repo.finish(1), throwsA(Fault.changed));
      expect(await repo.db.query('pick_events'), isEmpty);
      await repo.pick(1, 'P', 'OLD-09', 2, 'Short');
      await repo.pick(1, 'P', 'OLD-09', 3, '', revise: true);
      await Future.wait([repo.finish(1), repo.finish(1)]);
      await repo.cancel(1);
      await repo.db.close();
      repo = await Repository.open(factory, file);
      final racks = await repo.racks();
      final last = racks.singleWhere((e) => e['code'] == 'OLD-11');
      expect(last['rowNote'], 'Văn phòng');
      expect(last['note'], 'Sổ tay • Lô 1');
      final map = RackLayout(racks, await repo.all());
      expect(
        map.positions.keys,
        containsAll(['OLD-09', 'OLD-10', 'OLD-11', 'Z-19', 'BÚT']),
      );
      expect((await repo.all()).first['stock'], 9);
      final week = DemandWindow(DemandPeriod.week, DateTime.now());
      expect((await week.events(repo)).map((e) => e['kind']), [
        'finish',
        'revise',
        'pick',
      ]);
      final ranked = (await week.ranking(repo)).single;
      expect(
        [
          ranked['frequency'],
          ranked['requested'],
          ranked['picked'],
          ranked['missing'],
        ],
        [1, 3, 3, 0],
      );
    },
  );
}
