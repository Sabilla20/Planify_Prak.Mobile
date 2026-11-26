// Membuat ulang semua PNG merek dari widget PlanifyLogo / PlanifyMark.
//
// Jalankan HANYA bila logo diubah:
//   flutter test test/tool/export_brand_assets_test.dart --dart-define=EXPORT_BRAND=true
//
// Tanpa flag tersebut test ini dilewati sehingga `flutter test` biasa tidak
// menimpa file apa pun.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projek_akhir/core/widgets/planify_logo.dart';

const bool _export = bool.fromEnvironment('EXPORT_BRAND');

Future<void> _loadFonts() async {
  final FontLoader loader = FontLoader('PlusJakartaSans');
  for (final String w in <String>['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    final Uint8List bytes =
        File('assets/fonts/PlusJakartaSans-$w.ttf').readAsBytesSync();
    loader.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

Future<void> _render(
  WidgetTester tester,
  Widget child,
  Size size,
  List<String> outPaths, {
  Color? background,
}) async {
  final GlobalKey key = GlobalKey();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(brightness: Brightness.light),
      home: ColoredBox(
        color: background ?? Colors.transparent,
        child: Center(
          child: RepaintBoundary(
            key: key,
            child: SizedBox.fromSize(
              size: size,
              child: ColoredBox(
                color: background ?? Colors.transparent,
                child: Center(child: child),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final RenderRepaintBoundary boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage();
    final ByteData? png = await image.toByteData(format: ui.ImageByteFormat.png);
    for (final String path in outPaths) {
      File(path)
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    }
    image.dispose();
  });
}

void main() {
  testWidgets('export brand PNGs', (WidgetTester tester) async {
    await tester.runAsync(_loadFonts);
    addTearDown(tester.view.reset);

    // Aset di aplikasi (transparan).
    await _render(
      tester,
      const PlanifyLogo(width: 2149),
      const Size(2149, 731),
      <String>['assets/branding/planify-logo.png'],
    );
    await _render(
      tester,
      const PlanifyMark(size: 1024),
      const Size(1024, 1024),
      <String>['assets/branding/planify-mark.png'],
    );

    // Android launcher (kotak membulat, transparan).
    const Map<String, int> android = <String, int>{
      'mdpi': 48,
      'hdpi': 72,
      'xhdpi': 96,
      'xxhdpi': 144,
      'xxxhdpi': 192,
    };
    for (final MapEntry<String, int> e in android.entries) {
      final double px = e.value.toDouble();
      await _render(
        tester,
        PlanifyMark(size: px * 0.92),
        Size(px, px),
        <String>['android/app/src/main/res/mipmap-${e.key}/ic_launcher.png'],
      );
    }

    // iOS: full-bleed tanpa transparansi (iOS membulatkan sendiri).
    const Map<String, int> ios = <String, int>{
      '20x20@1x': 20, '20x20@2x': 40, '20x20@3x': 60,
      '29x29@1x': 29, '29x29@2x': 58, '29x29@3x': 87,
      '40x40@1x': 40, '40x40@2x': 80, '40x40@3x': 120,
      '60x60@2x': 120, '60x60@3x': 180,
      '76x76@1x': 76, '76x76@2x': 152,
      '83.5x83.5@2x': 167,
      '1024x1024@1x': 1024,
    };
    for (final MapEntry<String, int> e in ios.entries) {
      final double px = e.value.toDouble();
      await _render(
        tester,
        PlanifyMark(size: px, rounded: false),
        Size(px, px),
        <String>[
          'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-${e.key}.png',
        ],
        background: PlanifyBrand.purpleDeep,
      );
    }

    // Web.
    for (final int px in <int>[192, 512]) {
      await _render(
        tester,
        PlanifyMark(size: px.toDouble()),
        Size(px.toDouble(), px.toDouble()),
        <String>['web/icons/Icon-$px.png'],
      );
      await _render(
        tester,
        PlanifyMark(size: px.toDouble(), rounded: false),
        Size(px.toDouble(), px.toDouble()),
        <String>['web/icons/Icon-maskable-$px.png'],
        background: PlanifyBrand.purpleDeep,
      );
    }
    await _render(
      tester,
      const PlanifyMark(size: 32),
      const Size(32, 32),
      <String>['web/favicon.png'],
    );
  }, skip: !_export);
}
