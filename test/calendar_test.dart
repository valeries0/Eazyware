import 'package:eazyware/demand.dart';
import 'package:eazyware/repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  for (final english in [true, false]) {
    testWidgets('Calendar, arrows and log on narrow display (en=$english)', (
      tester,
    ) async {
      final repo = await Repository.open(
        databaseFactoryFfiNoIsolate,
        inMemoryDatabasePath,
      );
      addTearDown(repo.db.close);
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: english ? ThemeData.light() : ThemeData.dark(),
          locale: Locale(english ? 'en' : 'vi'),
          supportedLocales: const [Locale('vi'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: DemandPage(
            repo: repo,
            english: english,
            threshold: 5,
            demo: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      final open = find.byIcon(Icons.calendar_month_outlined);
      final now = DateTime.now();
      final previous = now.year - 1;
      await tap(open);
      expect(find.byType(CalendarDatePicker), findsOneWidget);
      await tap(find.text(english ? 'Cancel' : 'Hủy'));
      await tap(find.byTooltip(english ? 'Previous period' : 'Kỳ trước'));
      final week = DemandWindow(DemandPeriod.week, now, -1);
      expect(find.text(week.label), findsOneWidget);
      await tap(open);
      await tap(find.text(english ? 'Select week' : 'Chọn tuần'));
      expect(find.text(week.label), findsOneWidget);
      await tap(find.text(english ? 'Month' : 'Tháng'));
      await tap(open);
      await tap(find.byTooltip(english ? 'Previous year' : 'Năm trước'));
      await tap(find.byKey(const ValueKey('month-12')));
      expect(find.text('12/$previous'), findsOneWidget);
      await tap(find.byTooltip(english ? 'Next period' : 'Kỳ sau'));
      expect(find.text('01/${now.year}'), findsOneWidget);
      await tap(find.text(english ? 'Pick log' : 'Nhật ký lấy'));
      await tap(find.text(english ? 'Year' : 'Năm'));
      await tap(open);
      await tap(find.text('$previous'));
      expect(find.text('$previous'), findsOneWidget);
      await tap(find.text(english ? 'Current period' : 'Về kỳ hiện tại'));
      expect(find.text('${now.year}'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
