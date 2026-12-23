import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;

import 'dart:io';

import 'package:eazyware/backup.dart';
import 'package:eazyware/sample_store.dart';
import 'package:eazyware/demand.dart';
import 'package:eazyware/main.dart';
import 'package:eazyware/repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfiNoIsolate;
  test(
    'Demo is repeatable and stock reconciles with most recent snapshots',
    () async {
      final db = await Repository.open(
        factory,
        inMemoryDatabasePath,
        isolated: true,
      );
      addTearDown(db.db.close);
      await seedDemo(db);
      final orders = await db.orders();
      expect(orders.length, greaterThan(30));
      await seedDemo(db);
      expect((await db.orders()).length, orders.length);
      final items = await db.all();
      expect(items, hasLength(144));
      expect(items.where((p) => p['avatar'] != null), hasLength(56));
      expect({
        for (final p in items) (p['shelf'], p['level'], p['bin']),
      }, hasLength(144));
      expect(
        items.singleWhere((p) => p['code'] == 'F130')['name'],
        contains('Arabica'),
      );
      expect((await db.racks()).length, greaterThanOrEqualTo(28));
      expect(
        await db.db.rawQuery(
          "SELECT p.code FROM products p LEFT JOIN racks r ON r.code=p.shelf WHERE r.code IS NULL",
        ),
        isEmpty,
      );
      expect(
        await db.db.rawQuery('''SELECT l.code FROM lines l JOIN orders o ON l.oid=o.id JOIN products p ON l.code=p.code
 WHERE o.done=1 AND l.oid=(SELECT ll.oid FROM lines ll JOIN orders oo ON ll.oid=oo.id WHERE ll.code=l.code AND oo.done=1 ORDER BY oo.completedAt DESC, oo.id DESC LIMIT 1)
 AND l.stock-l.got<>p.stock'''),
        isEmpty,
      );
      final now = DateTime.now();
      for (final p in DemandPeriod.values) {
        final period = DemandWindow(p, now);
        expect(await period.ranking(db), isNotEmpty);
        expect(await period.events(db), isNotEmpty);
      }
    },
  );
  test('Demo reopens, resumes and restores only its own backups', () async {
    final dir = Directory.systemTemp.createTempSync();
    final path = '${dir.path}/demo.db';
    Future<Repository> open() => Repository.open(factory, path, isolated: true);
    var demo = await open();
    final main = await Repository.open(
      factory,
      inMemoryDatabasePath,
      isolated: true,
    );
    addTearDown(() async {
      await main.db.close();
      await demo.db.close();
      dir.deleteSync(recursive: true);
    });
    await seedDemo(demo, initialPrefs: {'language': 'vi'});
    final snapshot = await WarehouseBackup.parse(
      await WarehouseBackup.export(demo, demo: true),
    );
    final real = await WarehouseBackup.parse(
      await WarehouseBackup.export(main),
    );
    await expectLater(snapshot.restore(main), throwsA(BackupIssue.invalid));
    await expectLater(
      real.restore(demo, destinationDemo: true),
      throwsA(BackupIssue.invalid),
    );
    expect((await main.all()).length, 40);
    final id = await demo.create({'KB01': 2, 'MS02': 5, 'CB03': 1});
    await demo.pick(id, 'KB01', 'A-01', 2, '');
    await demo.db.close();
    demo = await open();
    await seedDemo(demo, initialPrefs: {'language': 'en'});
    expect((await demo.prefs())['language'], 'vi');
    expect(
      (await demo.lines(id)).firstWhere((l) => l['got'] == null)['code'],
      'MS02',
    );
    await demo.pick(id, 'MS02', 'A-01', 3, 'Hết hàng');
    await demo.pick(id, 'CB03', 'B-02', 1, '');
    await demo.finish(id);
    await demo.finish(id);
    expect((await demo.all()).take(3).map((p) => p['stock']), [10, 0, 23]);
    await snapshot.restore(demo, destinationDemo: true);
    expect((await demo.orders()).length, 210);
    expect((await demo.all()).take(3).map((p) => p['stock']), [12, 3, 24]);
  });
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'Demo stock, reports and settings remain independent on $platform',
      (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final primary = await Repository.open(
          factory,
          inMemoryDatabasePath,
          isolated: true,
        );
        addTearDown(primary.db.close);
        await primary.setRackNote('A-01', 'Kho thật');
        await tester.binding.setSurfaceSize(const Size(360, 760));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          Eazyware(repository: primary, demoFactory: factory),
        );
        await tester.pumpAndSettle();
        Future<void> tap(Finder f) async {
          await tester.ensureVisible(f.first);
          await tester.pumpAndSettle();
          await tester.tap(f.first);
          await tester.pumpAndSettle();
        }

        await tester.drag(find.byType(ListView).first, const Offset(0, -650));
        await tester.pumpAndSettle();
        expect(find.text('Khám phá kho demo'), findsNothing);
        await tap(find.text('Cài đặt'));
        final enter = find.text('Khám phá kho demo');
        await tester.scrollUntilVisible(
          enter,
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tap(enter);
        await tap(find.text('Mở demo'));
        expect(find.text('Kho demo'), findsOneWidget);
        await tap(find.byTooltip('Thống kê'));
        expect(find.text('Nhu cầu'), findsOneWidget);
        await tap(find.text('Nhật ký lấy'));
        expect(find.textContaining('Theo thời điểm'), findsOneWidget);
        await tap(find.byType(BackButton));
        await tap(find.text('Cài đặt'));
        await tap(find.text('Giao diện tối'));
        expect(await primary.prefs(), isEmpty);
        await tester.scrollUntilVisible(
          find.text('Tạo lại dữ liệu mẫu'),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Xuất bản sao lưu'), findsOneWidget);
        expect(find.text('Nhập bản sao lưu'), findsOneWidget);
        await tap(find.text('Tạo lại dữ liệu mẫu'));
        await tap(find.text('Hủy'));
        await tap(find.text('Thoát demo'));
        expect(find.text('Kho demo'), findsNothing);
        expect((await primary.racks()).first['note'], 'Kho thật');
        expect(await primary.orders(), isEmpty);
        expect((await primary.all()).length, 40);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  }
}
