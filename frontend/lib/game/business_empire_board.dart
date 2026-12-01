import 'dart:math' as math;
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../models/game_models.dart';

class BusinessEmpireBoardGame extends FlameGame with TapCallbacks {
  GameRoomStateModel? roomState;
  void Function(BoardTileModel tile)? onTileTapped;

  final Map<String, double> _animatedPositions = {};
  final Map<int, Rect> _tileRects = {};
  double _pulseTime = 0;

  BusinessEmpireBoardGame({this.roomState, this.onTileTapped});

  void syncState(GameRoomStateModel nextState) {
    roomState = nextState;
    for (final player in nextState.players.values) {
      if (player.isSpectator) continue;
      _animatedPositions.putIfAbsent(player.userId, () => player.boardPosition.toDouble());
    }
  }

  @override
  Color backgroundColor() => const Color(0xFFEAF0F8);

  @override
  void update(double dt) {
    super.update(dt);
    _pulseTime += dt;
    final state = roomState;
    if (state == null) return;

    for (final player in state.players.values) {
      if (player.isSpectator) continue;
      final target = player.boardPosition.toDouble();
      final current = _animatedPositions[player.userId] ?? target;
      double diff = target - current;
      if (diff < -24) diff += 48; // wrapped past Start
      if (diff > 24) diff -= 48;
      if (diff.abs() < 0.03) {
        _animatedPositions[player.userId] = target;
      } else {
        double next = (current + diff * math.min(1.0, dt * 8.0)) % 48;
        if (next < 0) next += 48;
        _animatedPositions[player.userId] = next;
      }
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final boardSide = math.min(size.x, size.y);
    if (boardSide <= 20) return;

    final offsetX = (size.x - boardSide) / 2;
    final offsetY = (size.y - boardSide) / 2;
    final boardRect = Rect.fromLTWH(offsetX, offsetY, boardSide, boardSide);

    // Outer board shadow & card frame
    final rrect = RRect.fromRectAndRadius(boardRect, const Radius.circular(14));
    canvas.drawRRect(rrect, Paint()..color = const Color(0xFFFFFFFF));
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = const Color(0xFFCBD5E1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // 11 edge tiles + 2 corner tiles per side (corner = 1.45x edge width)
    const cornerRatio = 1.45;
    final unit = boardSide / (11 + cornerRatio * 2);
    final cornerSize = unit * cornerRatio;
    final edgeW = unit;
    final edgeH = cornerSize;

    _computeTileRects(offsetX, offsetY, boardSide, cornerSize, edgeW, edgeH);

    final innerRect = Rect.fromLTWH(
      offsetX + cornerSize,
      offsetY + cornerSize,
      boardSide - cornerSize * 2,
      boardSide - cornerSize * 2,
    );
    _renderCenterHub(canvas, innerRect);

    final state = roomState;
    if (state != null) {
      for (final tile in state.boardTiles) {
        final rect = _tileRects[tile.tileIndex];
        if (rect != null) {
          _renderTile(canvas, rect, tile, state);
        }
      }
      _renderPlayerTokens(canvas, state);
    }
  }

  void _computeTileRects(
    double ox,
    double oy,
    double side,
    double corner,
    double edgeW,
    double edgeH,
  ) {
    _tileRects.clear();
    // 0: Bottom-Right Corner (START)
    _tileRects[0] = Rect.fromLTWH(ox + side - corner, oy + side - corner, corner, corner);
    // 1..11: Bottom side (right to left)
    for (int i = 1; i <= 11; i++) {
      _tileRects[i] = Rect.fromLTWH(ox + side - corner - i * edgeW, oy + side - edgeH, edgeW, edgeH);
    }
    // 12: Bottom-Left Corner (AUDIT ZONE)
    _tileRects[12] = Rect.fromLTWH(ox, oy + side - corner, corner, corner);
    // 13..23: Left side (bottom to top)
    for (int i = 1; i <= 11; i++) {
      _tileRects[12 + i] = Rect.fromLTWH(ox, oy + side - corner - i * edgeW, edgeH, edgeW);
    }
    // 24: Top-Left Corner (GLOBAL SUMMIT)
    _tileRects[24] = Rect.fromLTWH(ox, oy, corner, corner);
    // 25..35: Top side (left to right)
    for (int i = 1; i <= 11; i++) {
      _tileRects[24 + i] = Rect.fromLTWH(ox + corner + (i - 1) * edgeW, oy, edgeW, edgeH);
    }
    // 36: Top-Right Corner (WORLD TRANSIT)
    _tileRects[36] = Rect.fromLTWH(ox + side - corner, oy, corner, corner);
    // 37..47: Right side (top to bottom)
    for (int i = 1; i <= 11; i++) {
      _tileRects[36 + i] = Rect.fromLTWH(ox + side - edgeH, oy + corner + (i - 1) * edgeW, edgeH, edgeW);
    }
  }

  void _renderCenterHub(Canvas canvas, Rect rect) {
    final bgGrad = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFF0F7FF), Color(0xFFE0EEFF), Color(0xFFF8FAFC)],
    ).createShader(rect);
    canvas.drawRect(rect, Paint()..shader = bgGrad);

    // Subtle illustrated continent map silhouettes & global network arcs
    final mapPaint = Paint()..color = const Color(0xFFBFDBFE).withValues(alpha: 0.65);
    final w = rect.width;
    final h = rect.height;
    final l = rect.left;
    final t = rect.top;

    // Stylized continents
    canvas.drawOval(Rect.fromLTWH(l + w * 0.10, t + h * 0.22, w * 0.22, h * 0.20), mapPaint); // NA
    canvas.drawOval(Rect.fromLTWH(l + w * 0.20, t + h * 0.48, w * 0.14, h * 0.24), mapPaint); // SA
    canvas.drawOval(Rect.fromLTWH(l + w * 0.44, t + h * 0.18, w * 0.16, h * 0.15), mapPaint); // EU
    canvas.drawOval(Rect.fromLTWH(l + w * 0.45, t + h * 0.37, w * 0.17, h * 0.26), mapPaint); // AF
    canvas.drawOval(Rect.fromLTWH(l + w * 0.62, t + h * 0.20, w * 0.26, h * 0.28), mapPaint); // AS
    canvas.drawOval(Rect.fromLTWH(l + w * 0.72, t + h * 0.56, w * 0.16, h * 0.14), mapPaint); // OC

    // Global trade arcs
    final arcPaint = Paint()
      ..color = const Color(0xFF3B82F6).withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()
      ..moveTo(l + w * 0.22, t + h * 0.30)
      ..quadraticBezierTo(l + w * 0.45, t + h * 0.10, l + w * 0.52, t + h * 0.24)
      ..quadraticBezierTo(l + w * 0.68, t + h * 0.16, l + w * 0.76, t + h * 0.32);
    canvas.drawPath(path, arcPaint);

    final state = roomState;
    final center = rect.center;

    // Business Empire crest
    _drawCenteredText(
      canvas,
      'BUSINESS EMPIRE',
      Offset(center.dx, rect.top + h * 0.14),
      fontSize: math.max(11, w * 0.055),
      color: AppColors.primaryDark,
      bold: true,
      maxWidth: w * 0.85,
    );

    if (state != null) {
      final activePlayer = state.activePlayerId != null ? state.players[state.activePlayerId] : null;
      final maxRounds = (state.rules['maxRounds'] as num?)?.toInt() ?? 30;
      final roundLabel = maxRounds > 0 ? 'ROUND ${state.currentRound} / $maxRounds' : 'ROUND ${state.currentRound}';

      // Central info card
      final cardRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(center.dx, center.dy + h * 0.02), width: w * 0.74, height: h * 0.50),
        const Radius.circular(14),
      );
      canvas.drawRRect(cardRect, Paint()..color = Colors.white.withValues(alpha: 0.90));
      canvas.drawRRect(
        cardRect,
        Paint()
          ..color = const Color(0xFFCBD5E1)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );

      _drawCenteredText(
        canvas,
        roundLabel,
        Offset(center.dx, cardRect.top + cardRect.height * 0.16),
        fontSize: math.max(9, w * 0.036),
        color: AppColors.primary,
        bold: true,
        maxWidth: cardRect.width * 0.9,
      );

      _drawCenteredText(
        canvas,
        activePlayer != null ? 'Turn: ${activePlayer.displayName}' : 'Lobby Ready (${state.roomCode})',
        Offset(center.dx, cardRect.top + cardRect.height * 0.36),
        fontSize: math.max(9, w * 0.034),
        color: AppColors.textPrimary,
        bold: true,
        maxWidth: cardRect.width * 0.9,
      );

      _drawCenteredText(
        canvas,
        'Market Index: ${state.economy.marketIndex.toStringAsFixed(1)} • ${state.economy.condition.replaceAll('_', ' ')}',
        Offset(center.dx, cardRect.top + cardRect.height * 0.56),
        fontSize: math.max(8, w * 0.028),
        color: AppColors.secondary,
        bold: true,
        maxWidth: cardRect.width * 0.9,
      );

      _drawCenteredText(
        canvas,
        state.economy.latestEventTitle,
        Offset(center.dx, cardRect.top + cardRect.height * 0.76),
        fontSize: math.max(8, w * 0.027),
        color: AppColors.textSecondary,
        bold: false,
        maxWidth: cardRect.width * 0.88,
      );

      _drawCenteredText(
        canvas,
        'Room ${state.roomCode} • ${state.players.length} Players',
        Offset(center.dx, rect.bottom - h * 0.10),
        fontSize: math.max(8, w * 0.028),
        color: AppColors.textSecondary,
        bold: true,
        maxWidth: w * 0.85,
      );
    }
  }

  void _renderTile(Canvas canvas, Rect rect, BoardTileModel tile, GameRoomStateModel state) {
    final city = tile.citySlug != null ? state.cities[tile.citySlug!] : null;
    final isMortgaged = city?.ownershipState == 'MORTGAGED';
    final isUnderAuction = city?.ownershipState == 'UNDER_AUCTION';

    final tileColor = isMortgaged
        ? const Color(0xFFF1F5F9)
        : isUnderAuction
            ? const Color(0xFFFDF2F8)
            : Colors.white;

    canvas.drawRect(rect, Paint()..color = tileColor);
    canvas.drawRect(
      rect,
      Paint()
        ..color = const Color(0xFFCBD5E1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );

    final accent = parseHexColor(tile.colorHex);

    if (tile.isCorner) {
      canvas.drawRect(rect.deflate(2), Paint()..color = accent.withValues(alpha: 0.13));
      _drawCenteredText(
        canvas,
        tile.label,
        Offset(rect.center.dx, rect.center.dy - rect.height * 0.10),
        fontSize: math.max(7.5, rect.width * 0.14),
        color: accent,
        bold: true,
        maxWidth: rect.width * 0.88,
      );
      _drawCenteredText(
        canvas,
        tile.subtitle,
        Offset(rect.center.dx, rect.center.dy + rect.height * 0.16),
        fontSize: math.max(6.5, rect.width * 0.10),
        color: AppColors.textSecondary,
        bold: false,
        maxWidth: rect.width * 0.88,
      );
      return;
    }

    // Color banner oriented to side facing center
    final bannerThickness = math.min(rect.width, rect.height) * 0.24;
    late Rect bannerRect;
    if (tile.side == 0) {
      bannerRect = Rect.fromLTWH(rect.left, rect.top, rect.width, bannerThickness);
    } else if (tile.side == 1) {
      bannerRect = Rect.fromLTWH(rect.right - bannerThickness, rect.top, bannerThickness, rect.height);
    } else if (tile.side == 2) {
      bannerRect = Rect.fromLTWH(rect.left, rect.bottom - bannerThickness, rect.width, bannerThickness);
    } else {
      bannerRect = Rect.fromLTWH(rect.left, rect.top, bannerThickness, rect.height);
    }

    canvas.drawRect(bannerRect, Paint()..color = accent);

    // City landmark silhouette inside tile
    if (city != null) {
      _drawCityLandmarkSilhouette(canvas, rect, accent.withValues(alpha: 0.18), city.slug);
    }

    // Tile label & price
    final textFontSize = math.max(6.0, math.min(rect.width, rect.height) * 0.145);
    _drawCenteredText(
      canvas,
      tile.label,
      Offset(rect.center.dx, rect.center.dy - math.min(rect.width, rect.height) * 0.08),
      fontSize: textFontSize,
      color: AppColors.textPrimary,
      bold: true,
      maxWidth: rect.width * 0.90,
    );

    if (city != null) {
      final priceK = '\$${(city.purchasePrice / 1000).round()}k';
      _drawCenteredText(
        canvas,
        isMortgaged ? 'MORT' : priceK,
        Offset(rect.center.dx, rect.center.dy + math.min(rect.width, rect.height) * 0.22),
        fontSize: textFontSize * 0.9,
        color: isMortgaged ? AppColors.danger : AppColors.textSecondary,
        bold: true,
        maxWidth: rect.width * 0.88,
      );

      // Owner indicator dot & development level stars
      if (city.ownerId != null) {
        final owner = state.players[city.ownerId];
        if (owner != null) {
          final ownerColor = parseHexColor(owner.tokenColor);
          canvas.drawCircle(
            Offset(bannerRect.center.dx, bannerRect.center.dy),
            math.min(bannerRect.width, bannerRect.height) * 0.34,
            Paint()..color = ownerColor,
          );
          canvas.drawCircle(
            Offset(bannerRect.center.dx, bannerRect.center.dy),
            math.min(bannerRect.width, bannerRect.height) * 0.34,
            Paint()
              ..color = Colors.white
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1,
          );
        }
      }

      if (city.developmentLevel > 0) {
        final starText = '★' * city.developmentLevel;
        _drawCenteredText(
          canvas,
          starText,
          Offset(rect.center.dx, rect.top + rect.height * 0.86),
          fontSize: math.max(6, textFontSize * 0.8),
          color: AppColors.accentGold,
          bold: true,
          maxWidth: rect.width * 0.9,
        );
      }
    } else {
      _drawCenteredText(
        canvas,
        tile.tileType.replaceAll('_', ' '),
        Offset(rect.center.dx, rect.center.dy + math.min(rect.width, rect.height) * 0.22),
        fontSize: textFontSize * 0.75,
        color: accent,
        bold: true,
        maxWidth: rect.width * 0.88,
      );
    }
  }

  void _drawCityLandmarkSilhouette(Canvas canvas, Rect rect, Color color, String slug) {
    final paint = Paint()..color = color;
    final cx = rect.center.dx;
    final cy = rect.center.dy + rect.height * 0.04;
    final s = math.min(rect.width, rect.height) * 0.22;

    if (slug.contains('paris') || slug.contains('tokyo') || slug.contains('toronto')) {
      // Tower silhouette
      final path = Path()
        ..moveTo(cx, cy - s)
        ..lineTo(cx + s * 0.45, cy + s * 0.7)
        ..lineTo(cx - s * 0.45, cy + s * 0.7)
        ..close();
      canvas.drawPath(path, paint);
    } else if (slug.contains('dubai') || slug.contains('new-york') || slug.contains('shanghai') || slug.contains('singapore')) {
      // Twin skyline towers
      canvas.drawRect(Rect.fromLTWH(cx - s * 0.55, cy - s * 0.7, s * 0.45, s * 1.4), paint);
      canvas.drawRect(Rect.fromLTWH(cx + s * 0.1, cy - s * 0.9, s * 0.45, s * 1.6), paint);
    } else if (slug.contains('cairo')) {
      // Pyramid silhouette
      final path = Path()
        ..moveTo(cx - s * 0.8, cy + s * 0.6)
        ..lineTo(cx, cy - s * 0.7)
        ..lineTo(cx + s * 0.8, cy + s * 0.6)
        ..close();
      canvas.drawPath(path, paint);
    } else {
      // Classic urban skyline block
      canvas.drawRect(Rect.fromLTWH(cx - s * 0.6, cy - s * 0.4, s * 0.35, s * 1.0), paint);
      canvas.drawRect(Rect.fromLTWH(cx - s * 0.18, cy - s * 0.75, s * 0.40, s * 1.35), paint);
      canvas.drawRect(Rect.fromLTWH(cx + s * 0.28, cy - s * 0.3, s * 0.32, s * 0.9), paint);
    }
  }

  void _renderPlayerTokens(Canvas canvas, GameRoomStateModel state) {
    final grouped = <int, List<PlayerModel>>{};
    for (final p in state.players.values) {
      if (p.isSpectator || p.isBankrupt) continue;
      final animPos = (_animatedPositions[p.userId] ?? p.boardPosition.toDouble()).round() % 48;
      grouped.putIfAbsent(animPos, () => []).add(p);
    }

    for (final entry in grouped.entries) {
      final playersAtTile = entry.value;
      for (int i = 0; i < playersAtTile.length; i++) {
        final p = playersAtTile[i];
        final animVal = _animatedPositions[p.userId] ?? p.boardPosition.toDouble();
        final baseIdx = animVal.floor() % 48;
        final nextIdx = (baseIdx + 1) % 48;
        final frac = animVal - animVal.floor();

        final r1 = _tileRects[baseIdx];
        final r2 = _tileRects[nextIdx];
        if (r1 == null || r2 == null) continue;

        final center = Offset.lerp(r1.center, r2.center, frac)!;
        final angle = (i / math.max(1, playersAtTile.length)) * 2 * math.pi;
        final clusterRadius = playersAtTile.length > 1 ? math.min(r1.width, r1.height) * 0.22 : 0.0;
        final pos = center + Offset(math.cos(angle) * clusterRadius, math.sin(angle) * clusterRadius);

        final radius = math.max(5.5, math.min(r1.width, r1.height) * 0.20);
        final isActive = state.activePlayerId == p.userId;
        final tokenColor = parseHexColor(p.tokenColor);

        if (isActive) {
          final pulse = 1.0 + math.sin(_pulseTime * 5) * 0.18;
          canvas.drawCircle(
            pos,
            radius * 1.45 * pulse,
            Paint()..color = tokenColor.withValues(alpha: 0.28),
          );
        }

        canvas.drawCircle(pos, radius, Paint()..color = tokenColor);
        canvas.drawCircle(
          pos,
          radius,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );

        final initial = p.displayName.isNotEmpty ? p.displayName[0].toUpperCase() : 'P';
        _drawCenteredText(
          canvas,
          initial,
          pos,
          fontSize: radius * 1.05,
          color: Colors.white,
          bold: true,
          maxWidth: radius * 2,
        );
      }
    }
  }

  @override
  void onTapDown(TapDownEvent event) {
    final state = roomState;
    if (state == null || onTileTapped == null) return;
    final pt = event.localPosition.toOffset();
    for (final entry in _tileRects.entries) {
      if (entry.value.contains(pt)) {
        final tile = state.boardTiles.firstWhere(
          (t) => t.tileIndex == entry.key,
          orElse: () => state.boardTiles.first,
        );
        onTileTapped!(tile);
        return;
      }
    }
  }

  void _drawCenteredText(
    Canvas canvas,
    String text,
    Offset center, {
    required double fontSize,
    required Color color,
    required bool bold,
    required double maxWidth,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          color: color,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          height: 1.1,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 2,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
    tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
  }
}
