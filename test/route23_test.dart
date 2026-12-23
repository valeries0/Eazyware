import 'dart:io';

import 'package:eazyware/main.dart';
import 'package:eazyware/repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test(
    'Manual route survives restart and never changes product priorities',
    () async {
      final dir = Directory.systemTemp.createTempSync();
      Future<Repository> open() =>
          Repository.open(databaseFactoryFfi, '${dir.path}/db');
      var repo = await open();
      addTearDown(() async {
        await repo.db.close();
        dir.deleteSync(recursive: true);
      });
      final cart = {'KB01': 1, 'CB03': 1, 'MS02': 1};
      for (final bad in [
        ['KB01', 'CB03', 'KB01'],
        ['KB01', 'CB03', 'MS02'],
        ['MS02'],
      ]) {
        await expectLater(
          repo.create(cart, route: bad),
          throwsA(Fault.invalid),
        );
        expect(await repo.orders(), isEmpty);
      }
      final route = ['CB03', 'MS02', 'KB01'];
      final id = await repo.create(cart, route: route);
      await repo.pick(id, 'CB03', 'B-02', 1, '');
      await repo.db.close();
      repo = await open();
      final lines = await repo.lines(id);
      expect(lines.map((l) => l['code']), route);
      expect(lines.firstWhere((l) => l['got'] == null)['code'], 'MS02');
      for (final code in route.skip(1)) {
        await repo.pick(id, code, 'A-01', 1, '');
      }
      await repo.finish(id);
      expect((await repo.lines(id)).map((l) => l['code']), route);
      final next = await repo.create(cart);
      expect((await repo.lines(next)).map((l) => l['code']), [
        'KB01',
        'MS02',
        'CB03',
      ]);
    },
  );

  testWidgets(
    'Order search sorting keeps quantities and route drag changes pick order',
    (tester) async {
      final repo = await Repository.open(
        databaseFactoryFfiNoIsolate,
        inMemoryDatabasePath,
      );
      addTearDown(repo.db.close);
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(Eazyware(repository: repo));
      await tester.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f.first);
        await tester.tap(f.first);
        await tester.pumpAndSettle();
      }

      await tap(find.text('Tạo đơn mới'));
      for (final sku in ['KB01', 'MS02', 'CB03']) {
        await tester.enterText(find.byKey(ValueKey('qty-$sku')), '1');
        await tester.pumpAndSettle();
      }
      await tap(find.byTooltip('Sắp xếp'));
      await tap(find.text('Tồn thấp trước'));
      expect(find.text('CH05'), findsOneWidget);
      await tap(find.textContaining('Xem lộ trình'));
      expect(find.text('1.  A-01'), findsOneWidget);
      Future<void> drag(String id, String before) async {
        final from = tester.getCenter(find.byKey(ValueKey(id)));
        final to = tester.getCenter(find.byKey(ValueKey(before)));
        final g = await tester.startGesture(from);
        await tester.pump();
        // Move across each row's midpoint rather than jumping over the target.
        final steps = ((to - from).distance / 6).ceil();
        for (int i = 1; i <= steps; i++) {
          await g.moveTo(Offset.lerp(from, to, i / steps)!);
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pumpAndSettle();
        await g.up();
        await tester.pumpAndSettle();
      }

      await drag('sku-KB01', 'sku-MS02');
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('sku-MS02'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('sku-KB01'))).dy),
      );
      await drag('rack-A-01', 'rack-B-02');
      expect(find.text('1.  B-02'), findsOneWidget);
      await tap(find.byTooltip('Khôi phục thứ tự ưu tiên'));
      expect(find.text('1.  A-01'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('sku-KB01'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('sku-MS02'))).dy),
      );
      await drag('sku-MS02', 'sku-KB01');
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('sku-MS02'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('sku-KB01'))).dy),
      );
      await drag('rack-B-02', 'rack-A-01');
      expect(find.text('1.  B-02'), findsOneWidget);
      await tap(find.text('Bắt đầu lấy'));
      expect((await repo.lines(1)).map((l) => l['code']), [
        'CB03',
        'MS02',
        'KB01',
      ]);
    },
  );
}
