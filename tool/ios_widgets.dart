import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eazyware/main.dart';
import 'package:eazyware/repository.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  testWidgets('English demo on Flutter iOS target', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final capture = Platform.environment['EW_IOS_WIDGETS'] == '1';
    final key = GlobalKey();
    if (capture) {
      await tester.runAsync(() async {
        final fonts = Directory(
          '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts',
        );
        for (final family in [
          'Roboto',
          '.SF Pro Text',
          '.SF Pro Display',
          'CupertinoSystemText',
          'CupertinoSystemDisplay',
          'MaterialIcons',
        ]) {
          final loader = FontLoader(family);
          final extra = Platform.environment['DEMO_FONT'];
          if (family != 'MaterialIcons' && extra != null) {
            loader.addFont(
              Future.value(ByteData.sublistView(File(extra).readAsBytesSync())),
            );
          } else {
            for (final font
                in family != 'MaterialIcons'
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
          await File('docs/report/flutter-ios/$name.png')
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

    await repo.pref('language', 'en');
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: Eazyware(
          repository: repo,
          demoFactory: databaseFactoryFfiNoIsolate,
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(String text) async {
      final f = find.text(text).first;
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap('Settings');
    await tap('Explore demo warehouse');
    await tap('Open demo');
    expect(find.text('Demo warehouse'), findsOneWidget);
    expect(find.text('144'), findsOneWidget);
    await shot('home');
    await tap('Inventory');
    await shot('inventory');
    await tap('Orders');
    await tap('New order');
    await tester.enterText(find.byKey(const ValueKey('qty-MS02')), '5');
    await tester.pumpAndSettle();
    await tap('View route · 1 SKU');
    await tap('Start picking');
    await tester.enterText(find.byKey(const ValueKey('shelf-code')), 'B-02');
    await tester.pumpAndSettle();
    expect(find.textContaining('Wrong shelf'), findsOneWidget);
    await shot('manual-mismatch');
    expect(await repo.orders(), isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
