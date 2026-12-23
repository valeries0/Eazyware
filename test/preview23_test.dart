import 'package:eazyware/inventory.dart';
import 'package:eazyware/repository.dart';
import 'package:eazyware/warehouse.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  testWidgets('New product shows a live rack before a shelf is assigned', (
    tester,
  ) async {
    final repo = await Repository.open(
      databaseFactoryFfiNoIsolate,
      inMemoryDatabasePath,
    );
    addTearDown(repo.db.close);
    await tester.binding.setSurfaceSize(const Size(360, 750));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Inventory(
            repo: repo,
            products: await repo.all(),
            racks: await repo.racks(),
            english: true,
            threshold: 5,
            refresh: () async {},
            locate: (_) {},
            manageRacks: () {},
          ),
        ),
      ),
    );
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tester.pumpAndSettle();
    await tap(find.text('Add product'));
    RackPreview preview() =>
        tester.widget<RackPreview>(find.byType(RackPreview));
    expect(preview().frontView, isTrue);
    expect(preview().product['shelf'], '');
    expect(preview().products, isEmpty);
    expect(find.text('New rack'), findsNothing);
    expect(find.text('Planned location'), findsOneWidget);
    for (final i in [0, 1]) {
      await tap(find.byType(DropdownButtonFormField<int>).at(i));
      await tap(find.text('1').last);
    }
    expect(preview().product['level'], 1);
    expect(preview().product['bin'], 1);
    await tap(find.byTooltip('Choose shelf'));
    await tap(find.text('A-01').last);
    expect(preview().product['shelf'], 'A-01');
    expect(preview().products, isNotEmpty);
    expect(find.text('Shared bin'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(2), '');
    await tester.pumpAndSettle();
    expect(preview().products, isEmpty);
    expect(find.text('Shared bin'), findsNothing);
    expect(find.text('Planned location'), findsOneWidget);
    expect((await repo.all()).length, 40);
  });
  testWidgets(
    'Live shelf preview follows edits without moving the stored SKU',
    (tester) async {
      final repo = await Repository.open(
        databaseFactoryFfiNoIsolate,
        inMemoryDatabasePath,
      );
      addTearDown(repo.db.close);
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var exports = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Inventory(
              repo: repo,
              products: await repo.all(),
              racks: await repo.racks(),
              english: false,
              threshold: 5,
              refresh: () async {},
              locate: (_) {},
              manageRacks: () {},
              exportStock: () => exports++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Xuất phiếu kiểm kho'));
      expect(exports, 1);
      await tester.tap(find.text('KB01'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Thứ tự lấy ưu tiên'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Chỉnh sửa'),
        140,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chỉnh sửa'));
      await tester.pumpAndSettle();
      RackPreview preview() =>
          tester.widget<RackPreview>(find.byType(RackPreview));
      expect(preview().product['shelf'], 'A-01');
      expect(preview().products.any((p) => p['code'] == 'KB01'), isFalse);
      await tester.enterText(find.byType(TextFormField).at(2), 'b-02');
      await tester.pumpAndSettle();
      expect(preview().product['shelf'], 'B-02');
      expect(find.text('Ô có hàng khác'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).at(2), 'TEST-05');
      await tester.pumpAndSettle();
      expect(find.text('Kệ mới'), findsOneWidget);
      expect((await repo.all()).first['shelf'], 'A-01');
    },
  );
  testWidgets('3D toolbar links to rack management', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Warehouse(
            products: const [],
            english: true,
            manageRacks: () => taps++,
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Manage rows and racks'));
    expect(taps, 1);
  });
}
