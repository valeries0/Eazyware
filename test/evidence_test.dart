import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eazyware/main.dart';
import 'package:eazyware/repository.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'widget_test.dart' show TestCamera;

void main() {
  sqfliteFfiInit();
  testWidgets('Vietnamese demo: shortage, shelf, 3D map and balance', (
    tester,
  ) async {
    const capture = bool.fromEnvironment('CAPTURE');
    final key = GlobalKey();
    if (capture) {
      await tester.runAsync(() async {
        final fonts = Directory(
          '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts',
        );
        for (final family in ['Roboto', 'MaterialIcons']) {
          final loader = FontLoader(family);
          final extra = Platform.environment['DEMO_FONT'];
          if (family == 'Roboto' && extra != null) {
            loader.addFont(
              Future.value(ByteData.sublistView(File(extra).readAsBytesSync())),
            );
          } else {
            for (final font
                in family == 'Roboto'
                    ? ['Roboto-Regular.ttf', 'Roboto-Bold.ttf']
                    : ['MaterialIcons-Regular.otf']) {
              loader.addFont(
                Future.value(
                  ByteData.sublistView(
                    File('${fonts.path}/$font').readAsBytesSync(),
                  ),
                ),
              );
            }
          }
          await loader.load();
        }
      });
    }
    Future<void> shot(String name) async {
      if (!capture) return;
      await tester.runAsync(() async {
        final image =
            await (key.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: 2);
        try {
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('docs/v2/$name.png')
              .writeAsBytes(data!.buffer.asUint8List());
        } finally {
          image.dispose();
        }
      });
    }

    final repo = await Repository.open(
      databaseFactoryFfiNoIsolate,
      inMemoryDatabasePath,
    );
    addTearDown(repo.db.close);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    MobileScannerController.resetPlatformSessionOwner();
    final original = MobileScannerPlatform.instance;
    final camera = TestCamera();
    MobileScannerPlatform.instance = camera;
    addTearDown(() async {
      MobileScannerPlatform.instance = original;
      await camera.frames.close();
    });
    final id = await repo.create({'MS02': 5});
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: Eazyware(repository: repo),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(Finder finder) async {
      if (finder.hitTestable().evaluate().isEmpty) {
        await tester.ensureVisible(finder.first);
        await tester.pumpAndSettle();
      }
      await tester.tap(finder.first);
      await tester.pumpAndSettle();
    }

    await tap(find.byTooltip('Quét QR'));
    camera.frames.add(
      BarcodeCapture(
        barcodes: [
          const Barcode(format: BarcodeFormat.qrCode, rawValue: 'B-02'),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Sai kệ'), findsOneWidget);
    expect((await repo.lines(id)).single['got'], isNull);
    await shot('wrong');
    await tester.enterText(find.byKey(const ValueKey('shelf-code')), 'A-01');
    await tester.pumpAndSettle();
    await tap(find.text('Lấy tối đa'));
    await tap(find.text('Hết hàng'));
    await tap(find.byTooltip('Xem kho 3D'));
    await shot('route');
    await tap(find.text('Xem vị trí'));
    await shot('bin');
    await tap(find.text('Quay lại'));
    await tap(find.text('Xác nhận dòng'));
    expect((await repo.all())[1]['stock'], 3);
    await tap(find.text('Hoàn tất và trừ kho'));
    expect(find.textContaining('Tồn 3 → 0'), findsOneWidget);
    await shot('summary');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tap(find.text('ORD-0001'));
    expect((await repo.all())[1]['stock'], 0);
  });
}
