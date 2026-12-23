import 'dart:io';
import 'dart:typed_data';

import 'package:eazyware/repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test(
    'v3 upgrade, icons, image bytes, reset, active order protection',
    () async {
      final dir = Directory.systemTemp.createTempSync();
      final path = '${dir.path}/products.db';
      var repo = await Repository.open(databaseFactoryFfi, path);
      addTearDown(() async {
        await repo.db.close();
        dir.deleteSync(recursive: true);
      });
      await repo.db.execute('DROP TABLE product_art');
      await repo.db.setVersion(3);
      await repo.db.close();
      repo = await Repository.open(databaseFactoryFfi, path);
      expect((await repo.all()).first['avatar'], isNull);
      await repo.save('NEW', 'Widget', 'A-01', 5, 0, avatar: 'MS');
      await repo.db.close();
      repo = await Repository.open(databaseFactoryFfi, path);
      expect((await repo.all()).first['avatar'], 'MS');
      final bytes = Uint8List.fromList([137, 80, 78, 71, 0, 255]);
      await repo.save('NEW', 'Widget', 'A-01', 5, 0, edit: true, avatar: bytes);
      final id = await repo.create({'NEW': 1});
      await repo.db.close();
      repo = await Repository.open(databaseFactoryFfi, path);
      expect((await repo.lines(id)).single['avatar'], bytes);
      await expectLater(
        repo.save('NEW', 'Widget', 'A-01', 5, 0, edit: true, resetAvatar: true),
        throwsA(Fault.active),
      );
      expect((await repo.all()).first['avatar'], bytes);
      await repo.cancel(id);
      await repo.save(
        'NEW',
        'Widget',
        'A-01',
        5,
        0,
        edit: true,
        resetAvatar: true,
      );
      expect((await repo.all()).first['avatar'], isNull);
    },
  );
}
