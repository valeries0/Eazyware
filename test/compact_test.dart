import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eazyware/main.dart';
import 'package:eazyware/repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  testWidgets('Compact Vietnamese UI, large text, revise and cancel', (
    tester,
  ) async {
    final db = await Repository.open(
      databaseFactoryFfiNoIsolate,
      inMemoryDatabasePath,
    );
    addTearDown(db.db.close);
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(Eazyware(repository: db));
    await tester.pumpAndSettle();
    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f.first);
      await tester.tap(f.first);
      await tester.pumpAndSettle();
    }

    for (final s in ['Kho hàng', 'Kho 3D', 'Cài đặt', 'Đơn hàng']) {
      await tap(
        find.descendant(of: find.byType(NavigationBar), matching: find.text(s)),
      );
    }
    await tap(find.text('Tạo đơn mới'));
    await tester.enterText(find.byKey(const ValueKey('qty-KB01')), '2');
    await tester.pumpAndSettle();
    await tap(find.textContaining('Xem lộ trình'));
    await tap(find.text('Bắt đầu lấy'));
    Future<void> enter(String key, String value) async {
      final field = find.byKey(ValueKey(key));
      await tester.scrollUntilVisible(
        field,
        140,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(field, value);
    }

    await enter('shelf-code', 'A-01');
    await tester.pumpAndSettle();
    await enter('collected', '2');
    await tester.pumpAndSettle();
    await tap(find.text('Xác nhận dòng'));
    await tap(find.byTooltip('Sửa dòng'));
    await enter('collected', '1');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Hư hỏng'),
      130,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(find.text('Hư hỏng'));
    await tap(find.text('Xác nhận dòng'));
    expect((await db.lines(1)).single['got'], 1);
    await tap(find.byTooltip('Hủy đơn'));
    await tap(find.text('Xác nhận hủy'));
    expect((await db.orders()).single['done'], 2);
    expect((await db.all()).first['stock'], 12);
  });
}
