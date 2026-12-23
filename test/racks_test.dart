import 'package:eazyware/inventory.dart';
import 'package:eazyware/racks_page.dart';
import 'package:eazyware/repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  testWidgets('Create, append, annotate and locate an empty rack', (
    tester,
  ) async {
    final repo = await Repository.open(
      databaseFactoryFfiNoIsolate,
      inMemoryDatabasePath,
    );
    addTearDown(repo.db.close);
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    String? located;
    int changes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: RacksPage(
          repo: repo,
          english: false,
          refresh: () async {
            changes++;
          },
          locate: (c) => located = c,
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f.first);
      await tester.tap(f.first);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Tạo dãy mới'));
    await tester.enterText(find.byKey(const ValueKey('rowCode')), 'A');
    await tap(find.text('Lưu'));
    expect(find.text('Dãy đã tồn tại'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('rowCode')), 'z9');
    await tester.enterText(
      find.byKey(const ValueKey('categoryNote')),
      'Ngoại vi',
    );
    await tap(find.text('Lưu'));
    expect(find.text('Z9-01'), findsOneWidget);
    await tap(find.text('Thêm kệ vào dãy Z9'));
    await tap(find.text('Lưu'));
    expect(find.text('Z9-02'), findsOneWidget);
    await tap(find.byTooltip('Ghi chú kệ'));
    await tester.enterText(find.byKey(const ValueKey('categoryNote')), 'Lô 42');
    await tap(find.text('Lưu'));
    await tester.enterText(find.byType(TextField).first, 'lo 42');
    await tester.pumpAndSettle();
    expect(find.text('Z9-02'), findsNothing);
    await tap(find.byTooltip('Xem kho 3D'));
    expect(located, 'Z9-01');
    expect(changes, 3);
    await repo.save('BB', 'Chuột', 'Z9-01', 6, 1);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Inventory(
            products: await repo.all(),
            racks: await repo.racks(),
            repo: repo,
            english: false,
            threshold: 5,
            refresh: () async {},
            locate: (_) {},
            manageRacks: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'ngoai vi');
    await tester.pumpAndSettle();
    expect(find.text('BB'), findsOneWidget);
    expect(find.text('Ngoại vi · Lô 42'), findsOneWidget);
  });
}
