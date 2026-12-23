import 'dart:async';

import 'package:mobile_scanner/mobile_scanner.dart';
import "package:flutter/foundation.dart"
    show debugDefaultTargetPlatformOverride;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eazyware/main.dart';
import 'package:eazyware/repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('R1–7 pick and reopen on $platform', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      final repo = await Repository.open(
        databaseFactoryFfiNoIsolate,
        inMemoryDatabasePath,
      );
      try {
        await tester.binding.setSurfaceSize(const Size(390, 800));
        await tester.pumpWidget(Eazyware(repository: repo));
        await tester.pumpAndSettle();
        Future<void> tap(String label) async {
          final f = find.text(label).first;
          await tester.ensureVisible(f);
          await tester.tap(f);
          await tester.pumpAndSettle();
        }

        await tap('Cài đặt');
        await tap('English');
        await tap('Dark mode');
        await tap('Inventory');
        await tester.enterText(find.byType(TextField).first, 'B-02');
        await tester.pumpAndSettle();
        expect(find.textContaining('USB'), findsOneWidget);
        await tap('Orders');
        await tap('New order');
        await tester.enterText(find.byKey(const ValueKey('qty-MS02')), '5');
        await tester.pumpAndSettle();
        await tap('View route · 1 SKU');
        await tap('Start picking');
        final inputs = find.byType(TextField);
        MobileScannerController.resetPlatformSessionOwner();
        final original = MobileScannerPlatform.instance;
        final camera = TestCamera();
        MobileScannerPlatform.instance = camera;
        addTearDown(() async {
          MobileScannerPlatform.instance = original;
          await camera.frames.close();
        });
        await tester.tap(find.byTooltip('Scan QR'));
        await tester.pumpAndSettle();
        camera.frames.add(
          BarcodeCapture(
            barcodes: [
              const Barcode(format: BarcodeFormat.qrCode, rawValue: 'B-02'),
            ],
          ),
        );
        await tester.pumpAndSettle();
        await tester.pumpAndSettle();
        expect(find.textContaining('Wrong shelf'), findsOneWidget);
        await tester.enterText(inputs.first, 'A-01');
        await tester.pumpAndSettle();
        await tester.enterText(inputs.at(1), '3');
        await tester.pumpAndSettle();
        await tester.enterText(inputs.at(2), 'Short');
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('View 3D'));
        await tester.pumpAndSettle();
        await tap('Locate');
        await tap('Go back');
        expect(
          tester.widget<TextField>(inputs.at(2)).controller!.text,
          'Short',
        );
        expect(tester.widget<TextField>(inputs.at(1)).controller!.text, '3');
        await tap('Confirm line');
        await tap('Complete and deduct stock');
        expect(find.textContaining('Stock 3 → 0'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tap('ORD-0001');
        expect(find.textContaining('Missing 2'), findsNWidgets(2));
        expect((await repo.all())[1]['stock'], 0);
      } finally {
        debugDefaultTargetPlatformOverride = null;
        await tester.binding.setSurfaceSize(null);
        await repo.db.close();
      }
    });
  }
}

class TestCamera extends MobileScannerPlatform {
  final frames = StreamController<BarcodeCapture>.broadcast();
  @override
  Stream<BarcodeCapture> get barcodesStream => frames.stream;
  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();
  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();
  @override
  Future<MobileScannerViewAttributes> start(StartOptions options) async =>
      const MobileScannerViewAttributes(
        cameraDirection: CameraFacing.back,
        currentTorchMode: TorchState.off,
        size: Size(640, 480),
      );
  @override
  Widget buildCameraView() => const SizedBox.expand();
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
  @override
  Future<void> updateScanWindow(Rect? window) async {}
}
