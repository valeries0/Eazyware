import 'package:eazyware/demand.dart';
import 'package:eazyware/repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test('Weekly and monthly boundaries cross years using local calendar', () {
    final t = DateTime(2026, 1, 1);
    final w = DemandWindow(DemandPeriod.week, t);
    expect(w.start, DateTime(2025, 12, 29));
    expect(w.end, DateTime(2026, 1, 5));
    expect(DemandWindow(DemandPeriod.month, t, -1).start, DateTime(2025, 12));
    expect(DemandWindow(DemandPeriod.year, t, -1).end, DateTime(2026));
  });
  Future<Repository> setup() async {
    final r = await Repository.open(
      databaseFactoryFfiNoIsolate,
      inMemoryDatabasePath,
    );
    addTearDown(r.db.close);
    return r;
  }

  test('Demand ignores active, cancelled, undated and next-period orders and counts revisions only once', () async {
    final r = await setup();
    final period = DemandWindow(DemandPeriod.month, DateTime(2026, 2));
    Future<void> add(
      int status,
      DateTime? d,
      String code,
      int qty,
      int got,
    ) async {
      final id = await r.db.insert('orders', {
        'done': status,
        'completedAt': d?.millisecondsSinceEpoch,
      });
      await r.db.insert('lines', {
        'oid': id,
        'code': code,
        'need': qty,
        'got': got,
        'shelf': 'A-01',
      });
    }

    await add(1, period.start, 'MS02', 9, 3);
    await add(
      1,
      period.end.subtract(const Duration(milliseconds: 1)),
      'KB01',
      3,
      3,
    );
    await add(1, period.start, 'KB01', 2, 2);
    await add(2, period.start, 'MS02', 100, 1);
    await add(0, period.start, 'MS02', 100, 1);
    await add(1, null, 'MS02', 100, 1);
    await add(1, period.end, 'MS02', 100, 1);
    final ranked = await period.ranking(r);
    expect(ranked.first['code'], 'MS02');
    expect(ranked.first['missing'], 6);
    expect(ranked.first['requested'], 9);
    expect(ranked.first['frequency'], 1);
    expect((await period.ranking(r, frequency: true)).first['code'], 'KB01');
    expect((await period.history(r, 'KB01')).length, 2);
  });
  test(
    'Pick log retains cancelled actions and revisions without double counting',
    () async {
      final repo = await setup();
      final id = await repo.create({'MS02': 5});
      await repo.pick(id, 'MS02', 'A-01', 1, 'Short');
      await repo.pick(id, 'MS02', 'A-01', 2, 'Short', revise: true);
      await repo.cancel(id);
      final current = DemandWindow(DemandPeriod.year, DateTime.now());
      final events = await current.events(repo);
      expect(events.map((e) => e['kind']), ['cancel', 'revise', 'pick']);
      expect(events.every((e) => e['done'] == 2), isTrue);
      expect(events[1]['previousQty'], 1);
      expect(events[1]['qty'], 2);
      expect(await current.ranking(repo), isEmpty);
    },
  );

  testWidgets('Demand and history sheet on compact display', (tester) async {
    final r = await setup();
    final id = await r.create({'MS02': 5});
    await r.pick(id, 'MS02', 'A-01', 2, 'Damaged');
    await r.pick(id, 'MS02', 'A-01', 3, 'Short', revise: true);
    await r.finish(id);
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: DemandPage(repo: r, english: true, threshold: 5, demo: true),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Demand'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Mouse'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Mouse'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mouse'));
    await tester.pumpAndSettle();
    expect(find.text('ORD-0001'), findsOneWidget);
    expect(find.text('Ordered 5 · Picked 3 · Short 2'), findsOneWidget);
  });
}
