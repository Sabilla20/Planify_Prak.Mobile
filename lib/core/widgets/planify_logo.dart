import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Aset merek PLANIFY.
///
/// Logo digambar sebagai vektor ([PlanifyMark] + wordmark) sehingga tajam di
/// semua ukuran, tidak bergantung pada file PNG, dan mengikuti tema gelap.
/// PNG di `assets/branding/` dan ikon launcher dibuat dari widget yang sama
/// lewat `test/tool/export_brand_assets_test.dart`.
abstract final class PlanifyBrand {
  static const String logoAsset = 'assets/branding/planify-logo.png';
  static const String markAsset = 'assets/branding/planify-mark.png';

  static const Color purple = Color(0xFF4F3DE0);
  static const Color purpleLight = Color(0xFF7B6CF6);
  static const Color purpleDeep = Color(0xFF3A2AB8);
  static const Color accent = Color(0xFFFFC44D);
  static const Color ink = Color(0xFF1B1640);
  static const Color lightCanvas = Color(0xFFF8F7FF);
  static const Color darkCanvas = Color(0xFF141222);

  /// Perbandingan lebar : tinggi logo lengkap (mark + wordmark).
  static const double logoAspect = 2149 / 731;
}

/// Logo lengkap: ikon + tulisan "PLANIFY".
class PlanifyLogo extends StatelessWidget {
  const PlanifyLogo({super.key, this.width = 240, this.wordmarkColor});

  final double width;

  /// Warna tulisan. Bawaan: tinta gelap (tema terang) / putih (tema gelap).
  final Color? wordmarkColor;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor =
        wordmarkColor ?? (dark ? Colors.white : PlanifyBrand.ink);
    final double height = width / PlanifyBrand.logoAspect;

    return Semantics(
      label: 'PLANIFY',
      image: true,
      child: ExcludeSemantics(
        child: SizedBox(
          width: width,
          height: height,
          child: FittedBox(
            fit: BoxFit.contain,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const PlanifyMark(size: 100),
                const SizedBox(width: 22),
                Text(
                  'PLANIFY',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontWeight: FontWeight.w800,
                    fontSize: 62,
                    height: 1,
                    letterSpacing: 1.5,
                    color: textColor,
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ikon PLANIFY: kotak membulat ungu dengan lembar kalender dan centang.
class PlanifyMark extends StatelessWidget {
  const PlanifyMark({super.key, this.size = 48, this.rounded = true});

  final double size;

  /// `false` untuk ikon launcher full-bleed (OS yang memotong bentuknya).
  final bool rounded;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _MarkPainter(rounded: rounded)),
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter({required this.rounded});

  final bool rounded;

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.shortestSide;
    final Rect bounds = Offset.zero & Size.square(s);

    // Latar: gradien ungu.
    final RRect bg = RRect.fromRectAndRadius(
      bounds,
      Radius.circular(rounded ? s * 0.26 : 0),
    );
    canvas.drawRRect(
      bg,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[PlanifyBrand.purpleLight, PlanifyBrand.purpleDeep],
        ).createShader(bounds),
    );

    // Kilau halus di pojok kiri atas.
    canvas.save();
    canvas.clipRRect(bg);
    canvas.drawCircle(
      Offset(s * 0.12, s * 0.05),
      s * 0.55,
      Paint()..color = Colors.white.withValues(alpha: 0.10),
    );
    canvas.restore();

    // Lembar kalender.
    final Rect sheet = Rect.fromLTWH(s * 0.22, s * 0.25, s * 0.56, s * 0.52);
    final RRect sheetR = RRect.fromRectAndRadius(sheet, Radius.circular(s * 0.09));
    canvas.drawRRect(sheetR, Paint()..color = Colors.white);

    // Pita atas kalender.
    canvas.save();
    canvas.clipRRect(sheetR);
    canvas.drawRect(
      Rect.fromLTWH(sheet.left, sheet.top, sheet.width, s * 0.12),
      Paint()..color = const Color(0xFFDCD7FF),
    );
    canvas.restore();

    // Dua cincin pengikat.
    final Paint ring = Paint()
      ..color = Colors.white
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s * 0.065;
    for (final double x in <double>[0.36, 0.64]) {
      canvas.drawLine(Offset(s * x, s * 0.19), Offset(s * x, s * 0.29), ring);
    }
    final Paint ringHole = Paint()..color = PlanifyBrand.purple;
    for (final double x in <double>[0.36, 0.64]) {
      canvas.drawCircle(Offset(s * x, s * 0.31), s * 0.018, ringHole);
    }

    // Centang.
    final Path check = Path()
      ..moveTo(s * 0.35, s * 0.535)
      ..lineTo(s * 0.46, s * 0.64)
      ..lineTo(s * 0.66, s * 0.43);
    canvas.drawPath(
      check,
      Paint()
        ..color = PlanifyBrand.purple
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.075
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Titik aksen (bintang kecil) di kanan atas.
    final Offset c = Offset(s * 0.79, s * 0.2);
    final double r = s * 0.075;
    final Path star = Path();
    for (int i = 0; i < 8; i++) {
      final double rad = i.isEven ? r : r * 0.38;
      final double a = -math.pi / 2 + i * math.pi / 4;
      final Offset p = c + Offset(math.cos(a) * rad, math.sin(a) * rad);
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    star.close();
    canvas.drawPath(star, Paint()..color = PlanifyBrand.accent);
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => oldDelegate.rounded != rounded;
}
