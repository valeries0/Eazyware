import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:eazyware/backup.dart';
import 'package:eazyware/repository.dart';
import 'package:eazyware/sample_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  Future<Repository> open() async {
    final r = await Repository.open(
      databaseFactoryFfi,
      inMemoryDatabasePath,
      isolated: true,
    );
    addTearDown(r.db.close);
    return r;
  }

  test('Backup transfers demo history, photo, notes, settings and pending manual route', () async {
    final a = await open();
    final b = await open();
    await seedDemo(a);
    await a.pref('language', 'en');
    await a.setRackNote('A-01', 'Hàng ưu tiên');
    final icon = await File(
      'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png',
    ).readAsBytes();
    await a.save('TEST', 'Ảnh', 'B-02', 10, 987, avatar: icon);
    final id = await a.create({'KB01': 1, 'TEST': 2}, route: ['TEST', 'KB01']);
    await a.pick(id, 'TEST', 'B-02', 1, 'Thiếu');
    final backup = await WarehouseBackup.parse(await WarehouseBackup.export(a));
    expect(backup.active, isTrue);
    expect(backup.products, 145);
    expect(backup.orders, 211);
    await backup.restore(b);
    expect(await b.prefs(), await a.prefs());
    expect(await b.racks(), await a.racks());
    expect(await b.all(), await a.all());
    expect(await b.orders(), await a.orders());
    expect(await b.db.query('pick_events'), await a.db.query('pick_events'));
    expect(await b.lines(id), await a.lines(id));
    expect((await b.lines(id)).first['code'], 'TEST');
    await b.pick(id, 'KB01', 'A-01', 1, '');
    await b.finish(id);
    await b.finish(id);
    expect((await b.all()).last['stock'], 9);
  });

  test(
    'Modified file and invalid references leave the destination intact',
    () async {
      final a = await open();
      final b = await open();
      await b.pref('theme', 'dark');
      await b.create({'MS02': 1});
      final before = await b.orders();
      final bytes = await WarehouseBackup.export(a);
      final modified = utf8.encode(
        utf8.decode(bytes).replaceFirst('Keyboard', 'Edited'),
      );
      for (final bad in [modified, Uint8List(2)]) {
        await expectLater(
          WarehouseBackup.parse(bad),
          throwsA(BackupIssue.invalid),
        );
      }
      await a.db.execute('PRAGMA foreign_keys=OFF');
      await a.db.insert('product_art', {'code': 'MISSING', 'avatar': 'KB'});
      final invalid = await WarehouseBackup.parse(
        await WarehouseBackup.export(a),
      );
      await expectLater(invalid.restore(b), throwsA(isA<DatabaseException>()));
      expect(await b.orders(), before);
      expect((await b.prefs())['theme'], 'dark');
      expect((await b.all()).length, 40);
    },
  );
}
