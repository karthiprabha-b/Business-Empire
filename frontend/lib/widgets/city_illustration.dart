import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

/// Illustrated skyline banner for city panels, auctions, and portfolio cards.
class CitySkylineBanner extends StatelessWidget {
  final String slug;
  final String cityName;
  final String continent;
  final Color accentColor;
  final double height;
  final Widget? overlayBadge;

  const CitySkylineBanner({
    super.key,
    required this.slug,
    required this.cityName,
    required this.continent,
    required this.accentColor,
    this.height = 112,
    this.overlayBadge,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: _CitySkylinePainter(slug: slug, accent: accentColor),
            ),
            if (overlayBadge != null)
              Positioned(top: 8, right: 8, child: overlayBadge!),
            Positioned(
              left: 10,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.navy.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  continent.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: AppColors.goldBright,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CitySkylinePainter extends CustomPainter {
  final String slug;
  final Color accent;
  _CitySkylinePainter({required this.slug, required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // Warm golden-hour / clear daylight sky
    final skyShader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color.lerp(const Color(0xFF8EC5FC), accent, 0.22)!,
        const Color(0xFFE0ECFA),
        const Color(0xFFFDF3DC),
      ],
    ).createShader(rect);
    canvas.drawRect(rect, Paint()..shader = skyShader);

    // Sun glow
    final sunPos = Offset(size.width * 0.82, size.height * 0.28);
    canvas.drawCircle(sunPos, size.height * 0.16, Paint()..color = const Color(0xFFFFE59D).withValues(alpha: 0.65));
    canvas.drawCircle(sunPos, size.height * 0.09, Paint()..color = const Color(0xFFFFF4CC));

    // Distant silhouette layer
    final farPaint = Paint()..color = AppColors.navy.withValues(alpha: 0.22);
    final midPaint = Paint()..color = AppColors.navy.withValues(alpha: 0.55);
    final frontPaint = Paint()..color = AppColors.navy;
    final waterY = size.height * 0.80;

    // Background hills / skyline
    final seed = slug.hashCode.abs();
    final rng = math.Random(seed);
    for (int i = 0; i < 14; i++) {
      final bx = (i / 14.0) * size.width;
      final bw = size.width / 12 + rng.nextDouble() * 10;
      final bh = size.height * (0.20 + rng.nextDouble() * 0.34);
      canvas.drawRect(Rect.fromLTWH(bx, waterY - bh, bw, bh), farPaint);
    }

    // Mid-layer city blocks
    for (int i = 0; i < 10; i++) {
      final bx = (i / 10.0) * size.width;
      final bw = size.width / 11;
      final bh = size.height * (0.18 + rng.nextDouble() * 0.38);
      canvas.drawRect(Rect.fromLTWH(bx, waterY - bh, bw, bh), midPaint);
    }

    // Iconic city landmark centerpiece
    drawCityLandmarkVector(canvas, size, waterY, slug, frontPaint, accent);

    // Harbor / river strip
    final waterRect = Rect.fromLTWH(0, waterY, size.width, size.height - waterY);
    canvas.drawRect(
      waterRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF4A7BB7).withValues(alpha: 0.55),
            AppColors.navy.withValues(alpha: 0.82),
          ],
        ).createShader(waterRect),
    );
    // Gold shimmer line
    canvas.drawLine(
      Offset(0, waterY),
      Offset(size.width, waterY),
      Paint()
        ..color = AppColors.goldBright.withValues(alpha: 0.7)
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(covariant _CitySkylinePainter oldDelegate) =>
      oldDelegate.slug != slug || oldDelegate.accent != accent;
}

/// Shared crisp landmark drawing used by both Flame board tiles and UI banners.
void drawCityLandmarkVector(
  Canvas canvas,
  Size size,
  double baseY,
  String slug,
  Paint primaryPaint,
  Color accent,
) {
  final cx = size.width * 0.50;
  final h = size.height;
  final w = size.width;
  final goldPaint = Paint()..color = AppColors.goldBright;

  if (slug.contains('dubai')) {
    // Burj Khalifa spire + surrounding luxury towers
    final burj = Path()
      ..moveTo(cx - w * 0.06, baseY)
      ..lineTo(cx - w * 0.03, baseY - h * 0.35)
      ..lineTo(cx - w * 0.015, baseY - h * 0.55)
      ..lineTo(cx, baseY - h * 0.72)
      ..lineTo(cx + w * 0.015, baseY - h * 0.55)
      ..lineTo(cx + w * 0.03, baseY - h * 0.35)
      ..lineTo(cx + w * 0.06, baseY)
      ..close();
    canvas.drawPath(burj, primaryPaint);
    canvas.drawRect(Rect.fromLTWH(cx - w * 0.16, baseY - h * 0.34, w * 0.07, h * 0.34), primaryPaint);
    canvas.drawRect(Rect.fromLTWH(cx + w * 0.09, baseY - h * 0.38, w * 0.07, h * 0.38), primaryPaint);
  } else if (slug.contains('paris')) {
    // Eiffel Tower
    final eiffel = Path()
      ..moveTo(cx - w * 0.10, baseY)
      ..lineTo(cx - w * 0.02, baseY - h * 0.52)
      ..lineTo(cx, baseY - h * 0.68)
      ..lineTo(cx + w * 0.02, baseY - h * 0.52)
      ..lineTo(cx + w * 0.10, baseY)
      ..lineTo(cx + w * 0.05, baseY)
      ..quadraticBezierTo(cx, baseY - h * 0.16, cx - w * 0.05, baseY)
      ..close();
    canvas.drawPath(eiffel, primaryPaint);
  } else if (slug.contains('london')) {
    // Big Ben clock tower + London Eye circle
    canvas.drawRect(Rect.fromLTWH(cx - w * 0.16, baseY - h * 0.56, w * 0.07, h * 0.56), primaryPaint);
    final spire = Path()
      ..moveTo(cx - w * 0.16, baseY - h * 0.56)
      ..lineTo(cx - w * 0.125, baseY - h * 0.70)
      ..lineTo(cx - w * 0.09, baseY - h * 0.56)
      ..close();
    canvas.drawPath(spire, primaryPaint);
    canvas.drawCircle(Offset(cx - w * 0.125, baseY - h * 0.48), w * 0.018, goldPaint);
    canvas.drawCircle(
      Offset(cx + w * 0.14, baseY - h * 0.28),
      h * 0.22,
      Paint()
        ..color = primaryPaint.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
  } else if (slug.contains('new-york')) {
    // Empire State / Freedom Tower + Statue silhouette
    canvas.drawRect(Rect.fromLTWH(cx - w * 0.08, baseY - h * 0.50, w * 0.09, h * 0.50), primaryPaint);
    canvas.drawRect(Rect.fromLTWH(cx - w * 0.055, baseY - h * 0.62, w * 0.04, h * 0.12), primaryPaint);
    canvas.drawLine(
      Offset(cx - w * 0.035, baseY - h * 0.62),
      Offset(cx - w * 0.035, baseY - h * 0.72),
      Paint()
        ..color = primaryPaint.color
        ..strokeWidth = 2,
    );
    canvas.drawRect(Rect.fromLTWH(cx + w * 0.04, baseY - h * 0.44, w * 0.08, h * 0.44), primaryPaint);
    canvas.drawCircle(Offset(cx - w * 0.17, baseY - h * 0.34), w * 0.02, goldPaint);
    canvas.drawRect(Rect.fromLTWH(cx - w * 0.19, baseY - h * 0.32, w * 0.04, h * 0.32), primaryPaint);
  } else if (slug.contains('tokyo')) {
    // Tokyo Tower + Mt Fuji silhouette
    final fuji = Path()
      ..moveTo(cx - w * 0.28, baseY)
      ..lineTo(cx - w * 0.14, baseY - h * 0.36)
      ..lineTo(cx - w * 0.06, baseY - h * 0.36)
      ..lineTo(cx + w * 0.08, baseY)
      ..close();
    canvas.drawPath(fuji, Paint()..color = primaryPaint.color.withValues(alpha: 0.45));
    final tower = Path()
      ..moveTo(cx + w * 0.05, baseY)
      ..lineTo(cx + w * 0.12, baseY - h * 0.65)
      ..lineTo(cx + w * 0.19, baseY)
      ..close();
    canvas.drawPath(tower, Paint()..color = accent);
  } else if (slug.contains('singapore')) {
    // Marina Bay Sands 3 towers + skyboat
    for (int i = -1; i <= 1; i++) {
      canvas.drawRect(
        Rect.fromLTWH(cx + i * w * 0.07 - w * 0.02, baseY - h * 0.48, w * 0.04, h * 0.48),
        primaryPaint,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cx - w * 0.14, baseY - h * 0.54, w * 0.28, h * 0.07),
        const Radius.circular(4),
      ),
      primaryPaint,
    );
  } else if (slug.contains('sydney')) {
    // Opera House sails
    for (int i = 0; i < 3; i++) {
      final ox = cx - w * 0.14 + i * w * 0.09;
      final sail = Path()
        ..moveTo(ox, baseY)
        ..quadraticBezierTo(ox + w * 0.02, baseY - h * (0.42 - i * 0.05), ox + w * 0.10, baseY)
        ..close();
      canvas.drawPath(sail, Paint()..color = Colors.white);
      canvas.drawPath(
        sail,
        Paint()
          ..color = primaryPaint.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }
  } else if (slug.contains('cairo')) {
    // Pyramids
    final p1 = Path()
      ..moveTo(cx - w * 0.22, baseY)
      ..lineTo(cx - w * 0.06, baseY - h * 0.52)
      ..lineTo(cx + w * 0.10, baseY)
      ..close();
    final p2 = Path()
      ..moveTo(cx + w * 0.02, baseY)
      ..lineTo(cx + w * 0.14, baseY - h * 0.36)
      ..lineTo(cx + w * 0.26, baseY)
      ..close();
    canvas.drawPath(p1, Paint()..color = const Color(0xFFD4A754));
    canvas.drawPath(p2, Paint()..color = const Color(0xFFB78A3B));
  } else if (slug.contains('toronto')) {
    // CN Tower
    canvas.drawRect(Rect.fromLTWH(cx - w * 0.015, baseY - h * 0.68, w * 0.03, h * 0.68), primaryPaint);
    canvas.drawOval(Rect.fromCenter(center: Offset(cx, baseY - h * 0.48), width: w * 0.09, height: h * 0.07), primaryPaint);
  } else if (slug.contains('mumbai') || slug.contains('delhi')) {
    // Gateway / Arch monument
    canvas.drawRect(Rect.fromLTWH(cx - w * 0.12, baseY - h * 0.44, w * 0.24, h * 0.44), primaryPaint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(cx - w * 0.05, baseY - h * 0.26, w * 0.10, h * 0.26), const Radius.circular(12)),
      Paint()..color = AppColors.goldSoft,
    );
  } else {
    // Modern metropolitan skyline silhouette
    canvas.drawRect(Rect.fromLTWH(cx - w * 0.16, baseY - h * 0.42, w * 0.08, h * 0.42), primaryPaint);
    canvas.drawRect(Rect.fromLTWH(cx - w * 0.05, baseY - h * 0.58, w * 0.10, h * 0.58), primaryPaint);
    canvas.drawRect(Rect.fromLTWH(cx + w * 0.07, baseY - h * 0.38, w * 0.09, h * 0.38), primaryPaint);
    canvas.drawRect(Rect.fromLTWH(cx - w * 0.03, baseY - h * 0.50, w * 0.02, h * 0.04), goldPaint);
    canvas.drawRect(Rect.fromLTWH(cx + w * 0.01, baseY - h * 0.44, w * 0.02, h * 0.04), goldPaint);
  }
}
