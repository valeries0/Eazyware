import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eazyware/warehouse.dart';

void main() {
  test('U7 routes are orthogonal and never intersect racks', () {
    final racks = [
      for (final row in ['A', 'B', 'C'])
        for (int col = 1; col <= 4; col++) '$row-0$col',
    ];
    for (final from in [null, ...racks]) {
      for (final to in racks) {
        final points = aisleRoute(from, to);
        expect(points, isNotEmpty);
        for (int i = 1; i < points.length; i++) {
          final a = points[i - 1], b = points[i];
          expect(a.dx == b.dx || a.dy == b.dy, isTrue);
          for (final y in [-7.0, 0.0, 7.0]) {
            for (final x in [-9.0, -3.0, 3.0, 9.0]) {
              expect(
                Rect.fromPoints(a, b)
                    .inflate(.01)
                    .overlaps(
                      Rect.fromCenter(
                        center: Offset(x, y),
                        width: 5.05,
                        height: 2.15,
                      ),
                    ),
                isFalse,
              );
            }
          }
        }
      }
    }
  });
  testWidgets('U7 find MS02, locate bin, rotate, zoom, reset and return', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const mouse = {
      'code': 'MS02',
      'name': 'Mouse',
      'stock': 3,
      'shelf': 'A-01',
      'level': 2,
      'bin': 3,
    };
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Warehouse(products: [mouse], english: true)),
      ),
    );
    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ms02');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mouse'));
    await tester.pumpAndSettle();
    expect(find.textContaining('A-01-02-03'), findsOneWidget);
    await tester.tap(find.text('Locate'));
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(140, 300), const Offset(90, -50));
    await tester.pumpAndSettle();
    for (final icon in [Icons.add, Icons.remove, Icons.center_focus_strong]) {
      await tester.tap(find.byIcon(icon));
      await tester.pumpAndSettle();
    }
    final left = await tester.startGesture(const Offset(125, 240), pointer: 11);
    final right = await tester.startGesture(
      const Offset(195, 240),
      pointer: 12,
    );
    await left.moveBy(const Offset(-40, 15));
    await right.moveBy(const Offset(40, 15));
    await tester.pump();
    await left.up();
    await right.up();
    await tester.pumpAndSettle();
    expect(find.textContaining('A-01-02-03'), findsOneWidget);
    await tester.tap(find.text('Overview'));
    await tester.pumpAndSettle();
    expect(find.text('Entrance → A-01'), findsOneWidget);
  });

  test(
    'D3 uneven rows, odd column counts and new empty racks remain reachable',
    () {
      final rows = [2, 5, 1, 3, 4];
      final layout = RackLayout([
        for (final (i, count) in rows.indexed)
          for (int j = 0; j < count; j++) {'code': 'R$i-$j', 'rowCode': 'R$i'},
      ]);
      expect(layout.positions.length, 15);
      expect(layout.route(null, 'unknown'), isEmpty);
      for (final from in [null, ...layout.positions.keys]) {
        for (final to in layout.positions.keys) {
          final route = layout.route(from, to);
          expect(route.last, layout.positions[to]! - const Offset(0, 2.3));
          for (int i = 1; i < route.length; i++) {
            final path = Rect.fromPoints(route[i - 1], route[i]).inflate(.01);
            expect(
              layout.positions.values.any(
                (p) => path.overlaps(
                  Rect.fromCenter(center: p, width: 5.05, height: 2.15),
                ),
              ),
              isFalse,
            );
          }
        }
      }
    },
  );

  testWidgets('D2 D3 navigate, search by row note and update empty rack live', (
    tester,
  ) async {
    const rows = [
      {
        'rowCode': 'D',
        'code': 'D-01',
        'note': 'Keyboards',
        'rowNote': 'Peripherals',
      },
      {'rowCode': 'E', 'code': 'E-01', 'note': 'Storage', 'rowNote': 'Drives'},
    ];
    Widget warehouse(List<Map<String, String>> products) => MaterialApp(
      home: Scaffold(
        body: Warehouse(
          products: products,
          racks: rows,
          initialRack: 'E-01',
          english: true,
        ),
      ),
    );
    await tester.pumpWidget(warehouse([]));
    expect(find.textContaining('E-01  ·  Empty rack'), findsOneWidget);
    expect(find.text('Drives · Storage'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'peripherals');
    await tester.pumpAndSettle();
    expect(find.text('Peripherals · Keyboards'), findsOneWidget);
    await tester.tap(find.text('D-01'));
    await tester.pumpAndSettle();
    expect(find.textContaining('D-01  ·  Empty rack'), findsOneWidget);
    await tester.pumpWidget(
      warehouse([
        {'shelf': 'D-01', 'name': 'Keyboard', 'code': 'KB', 'stock': '5'},
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('KB · Keyboard'), findsOneWidget);
    await tester.tap(find.text('Overview'));
    await tester.pumpAndSettle();
    expect(find.text('Entrance → D-01'), findsOneWidget);
  });
}
