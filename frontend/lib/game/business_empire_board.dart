import 'dart:math' as math;
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../models/game_models.dart';
import '../widgets/city_illustration.dart';

class BusinessEmpireBoardGame extends FlameGame with TapCallbacks {
  GameRoomStateModel? roomState;
  String? selectedCitySlug;
  void Function(BoardTileModel tile)? onTileTapped;

  final Map<String, double> _animatedPositions = {};
  final Map<int, Rect> _tileRects = {};
  double _pulseTime = 0;

  BusinessEmpireBoardGame({this.roomState, this.selectedCitySlug, this.onTileTapped});

  void syncState(GameRoomStateModel nextState, {String? selectedSlug}) {
    roomState = nextState;
    selectedCitySlug = selectedSlug;
    for (final player in nextState.players.values) {
      if (player.isSpectator) continue;
      _animatedPositions.putIfAbsent(player.userId, () => player.boardPosition.toDouble());
    }
  }

  @override
  Color backgroundColor() => const Color(0xFFF6F2E8);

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
      if (diff < -24) diff += 48;
      if (diff > 24) diff -= 48;
      if (diff.abs() < 0.03) {
        _animatedPositions[player.userId] = target;
      } else {
        double next = (current + diff * math.min(1.0, dt * 8.5)) % 48;
        if (next < 0) next += 48;
        _animatedPositions[player.userId] = next;
      }
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final boardSide = math.min(size.x, size.y);
    if (boardSide <= 30) return;

    final offsetX = (size.x - boardSide) / 2;
    final offsetY = (size.y - boardSide) / 2;
    final boardRect = Rect.fromLTWH(offsetX, offsetY, boardSide, boardSide);

    // Subtle elevation shadow under board
    final shadowRect = RRect.fromRectAndRadius(boardRect.shift(const Offset(0, 3)), const Radius.circular(14));
    canvas.drawRRect(shadowRect, Paint()..color = AppColors.navy.withValues(alpha: 0.14));

    final rrect = RRect.fromRectAndRadius(boardRect, const Radius.circular(14));
    canvas.drawRRect(rrect, Paint()..color = const Color(0xFFFAF7F0));
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = AppColors.navy
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    const cornerRatio = 1.48;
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
    _renderCenterWorldHub(canvas, innerRect);

    final state = roomState;
    if (state != null) {
      final activePlayer = state.activePlayerId != null ? state.players[state.activePlayerId] : null;
      for (final tile in state.boardTiles) {
        final rect = _tileRects[tile.tileIndex];
        if (rect != null) {
          final isCurrentTile = activePlayer != null && activePlayer.boardPosition == tile.tileIndex;
          final isSelected = tile.citySlug != null && tile.citySlug == selectedCitySlug;
          _renderTile(canvas, rect, tile, state, isCurrentTile: isCurrentTile, isSelected: isSelected);
        }
      }
      _renderPlayerTokens(canvas, state);
    }
  }

  void _computeTileRects(double ox, double oy, double side, double corner, double edgeW, double edgeH) {
    _tileRects.clear();
    // 0: Bottom-Right Corner (START)
    _tileRects[0] = Rect.fromLTWH(ox + side - corner, oy + side - corner, corner, corner);
    // 1..11: Bottom side (right to left)
    for (int i = 1; i <= 11; i++) {
      _tileRects[i] = Rect.fromLTWH(ox + side - corner - i * edgeW, oy + side - edgeH, edgeW, edgeH);
    }
    // 12: Bottom-Left Corner (JAIL / AUDIT)
    _tileRects[12] = Rect.fromLTWH(ox, oy + side - corner, corner, corner);
    // 13..23: Left side (bottom to top)
    for (int i = 1; i <= 11; i++) {
      _tileRects[12 + i] = Rect.fromLTWH(ox, oy + side - corner - i * edgeW, edgeH, edgeW);
    }
    // 24: Top-Left Corner (AUCTION / SUMMIT)
    _tileRects[24] = Rect.fromLTWH(ox, oy, corner, corner);
    // 25..35: Top side (left to right)
    for (int i = 1; i <= 11; i++) {
      _tileRects[24 + i] = Rect.fromLTWH(ox + corner + (i - 1) * edgeW, oy, edgeW, edgeH);
    }
    // 36: Top-Right Corner (WORLD TOUR)
    _tileRects[36] = Rect.fromLTWH(ox + side - corner, oy, corner, corner);
    // 37..47: Right side (top to bottom)
    for (int i = 1; i <= 11; i++) {
      _tileRects[36 + i] = Rect.fromLTWH(ox + side - edgeH, oy + corner + (i - 1) * edgeW, edgeH, edgeW);
    }
  }

  void _renderCenterWorldHub(Canvas canvas, Rect rect) {
    canvas.save();
    canvas.clipRect(rect);

    final w = rect.width;
    final h = rect.height;
    final l = rect.left;
    final t = rect.top;

    // Sky gradient in center hub
    final skyShader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFD6E9FA), Color(0xFFF3F8FE), Color(0xFFFAF6EC)],
    ).createShader(rect);
    canvas.drawRect(rect, Paint()..shader = skyShader);

    // Illustrated Earth globe behind logo
    final globeCenter = Offset(l + w * 0.50, t + h * 0.34);
    final globeR = math.min(w, h) * 0.23;
    canvas.drawCircle(
      globeCenter,
      globeR * 1.12,
      Paint()..color = const Color(0xFF93C5FD).withValues(alpha: 0.25),
    );
    canvas.drawCircle(
      globeCenter,
      globeR,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.3),
          colors: [Color(0xFF60A5FA), Color(0xFF2563EB), Color(0xFF1E40AF)],
        ).createShader(Rect.fromCircle(center: globeCenter, radius: globeR)),
    );

    // Stylized emerald continents on globe
    final landPaint = Paint()..color = const Color(0xFF34D399).withValues(alpha: 0.85);
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: globeCenter, radius: globeR)));
    canvas.drawOval(Rect.fromCenter(center: globeCenter + Offset(-globeR * 0.42, -globeR * 0.12), width: globeR * 0.55, height: globeR * 0.50), landPaint);
    canvas.drawOval(Rect.fromCenter(center: globeCenter + Offset(-globeR * 0.25, globeR * 0.42), width: globeR * 0.36, height: globeR * 0.52), landPaint);
    canvas.drawOval(Rect.fromCenter(center: globeCenter + Offset(globeR * 0.26, -globeR * 0.20), width: globeR * 0.72, height: globeR * 0.52), landPaint);
    canvas.drawOval(Rect.fromCenter(center: globeCenter + Offset(globeR * 0.22, globeR * 0.35), width: globeR * 0.42, height: globeR * 0.46), landPaint);
    canvas.restore();

    // Illustrated skyline across lower center
    final horizonY = t + h * 0.86;
    final bPaint = Paint()..color = AppColors.navy.withValues(alpha: 0.88);
    final midBuild = Paint()..color = const Color(0xFF334E73).withValues(alpha: 0.70);
    final skylineSpecs = [
      [0.04, 0.16, 0.06],
      [0.11, 0.24, 0.05],
      [0.18, 0.30, 0.06],
      [0.25, 0.20, 0.05],
      [0.32, 0.26, 0.07],
      [0.41, 0.18, 0.05],
      [0.54, 0.22, 0.06],
      [0.62, 0.32, 0.06],
      [0.70, 0.20, 0.06],
      [0.78, 0.28, 0.06],
      [0.86, 0.18, 0.07],
    ];
    for (int i = 0; i < skylineSpecs.length; i++) {
      final bx = l + w * skylineSpecs[i][0];
      final bh = h * skylineSpecs[i][1];
      final bw = w * skylineSpecs[i][2];
      canvas.drawRect(Rect.fromLTWH(bx, horizonY - bh, bw, bh), i.isEven ? bPaint : midBuild);
    }

    // Green waterfront park & river strip at bottom of center hub
    canvas.drawRect(
      Rect.fromLTWH(l, horizonY, w, h - (horizonY - t)),
      Paint()..color = const Color(0xFF0E7C5B).withValues(alpha: 0.82),
    );
    canvas.drawLine(
      Offset(l, horizonY),
      Offset(l + w, horizonY),
      Paint()
        ..color = AppColors.goldBright
        ..strokeWidth = 1.8,
    );

    // Business Empire gold-trimmed plaque over globe base
    final plaqueW = w * 0.68;
    final plaqueH = h * 0.16;
    final plaqueRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(l + w * 0.50, t + h * 0.50), width: plaqueW, height: plaqueH),
      const Radius.circular(10),
    );
    canvas.drawRRect(plaqueRect, Paint()..color = AppColors.navy);
    canvas.drawRRect(
      plaqueRect,
      Paint()
        ..color = AppColors.goldBright
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    _drawCenteredText(
      canvas,
      'BUSINESS EMPIRE',
      Offset(plaqueRect.center.dx, plaqueRect.center.dy - plaqueH * 0.12),
      fontSize: math.max(10, w * 0.052),
      color: AppColors.goldBright,
      bold: true,
      maxWidth: plaqueW * 0.92,
    );
    _drawCenteredText(
      canvas,
      'GLOBAL CITIES EDITION',
      Offset(plaqueRect.center.dx, plaqueRect.center.dy + plaqueH * 0.24),
      fontSize: math.max(7, w * 0.025),
      color: Colors.white.withValues(alpha: 0.86),
      bold: true,
      maxWidth: plaqueW * 0.90,
    );

    final state = roomState;
    if (state != null) {
      final maxRounds = (state.rules['maxRounds'] as num?)?.toInt() ?? 30;
      final roundText = maxRounds > 0 ? 'ROUND ${state.currentRound}/$maxRounds' : 'ROUND ${state.currentRound}';

      // Economy & announcement pill below plaque
      final statusRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(l + w * 0.50, t + h * 0.69), width: w * 0.74, height: h * 0.16),
        const Radius.circular(9),
      );
      canvas.drawRRect(statusRect, Paint()..color = Colors.white.withValues(alpha: 0.94));
      canvas.drawRRect(
        statusRect,
        Paint()
          ..color = AppColors.borderStrong
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );

      _drawCenteredText(
        canvas,
        '$roundText  •  IDX ${state.economy.marketIndex.toStringAsFixed(0)}  •  ${state.economy.condition.replaceAll('_', ' ')}',
        Offset(statusRect.center.dx, statusRect.top + statusRect.height * 0.34),
        fontSize: math.max(7.5, w * 0.026),
        color: AppColors.primary,
        bold: true,
        maxWidth: statusRect.width * 0.92,
      );
      _drawCenteredText(
        canvas,
        state.feed.isNotEmpty ? state.feed.first['message'].toString() : state.economy.latestEventTitle,
        Offset(statusRect.center.dx, statusRect.top + statusRect.height * 0.70),
        fontSize: math.max(7.0, w * 0.024),
        color: AppColors.textSecondary,
        bold: false,
        maxWidth: statusRect.width * 0.90,
      );
    }

    canvas.restore();
  }

  void _renderTile(
    Canvas canvas,
    Rect rect,
    BoardTileModel tile,
    GameRoomStateModel state, {
    required bool isCurrentTile,
    required bool isSelected,
  }) {
    final city = tile.citySlug != null ? state.cities[tile.citySlug!] : null;
    final isMortgaged = city?.ownershipState == 'MORTGAGED';
    final isUnderAuction = city?.ownershipState == 'UNDER_AUCTION';

    final baseFill = isMortgaged
        ? const Color(0xFFEDEBE6)
        : isUnderAuction
            ? AppColors.goldSoft
            : Colors.white;

    canvas.drawRect(rect, Paint()..color = baseFill);

    final accent = parseHexColor(tile.colorHex);

    if (tile.isCorner) {
      _renderCornerTile(canvas, rect, tile);
    } else if (city != null) {
      _renderCityTile(canvas, rect, tile, city, state, accent);
    } else {
      _renderSpecialTile(canvas, rect, tile, accent);
    }

    // Tile grid outline
    canvas.drawRect(
      rect,
      Paint()
        ..color = AppColors.borderStrong
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85,
    );

    if (isSelected) {
      canvas.drawRect(
        rect.deflate(1.5),
        Paint()
          ..color = AppColors.goldBright
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
    } else if (isCurrentTile) {
      final pulseAlpha = 0.55 + 0.35 * math.sin(_pulseTime * 5);
      canvas.drawRect(
        rect.deflate(1.2),
        Paint()
          ..color = AppColors.primary.withValues(alpha: pulseAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
    }
  }

  void _renderCornerTile(Canvas canvas, Rect rect, BoardTileModel tile) {
    Color bg;
    Color fg;
    String title;
    String sub;
    if (tile.tileIndex == 0) {
      bg = const Color(0xFFE4F6EE);
      fg = AppColors.primaryDark;
      title = 'START';
      sub = '+\$20K';
    } else if (tile.tileIndex == 12) {
      bg = const Color(0xFFE7ECF2);
      fg = AppColors.navy;
      title = 'JAIL';
      sub = 'AUDIT';
    } else if (tile.tileIndex == 24) {
      bg = const Color(0xFFFDF2D6);
      fg = const Color(0xFF9A6D12);
      title = 'AUCTION';
      sub = 'SUMMIT';
    } else {
      bg = const Color(0xFFE5F0FC);
      fg = AppColors.teamAlpha;
      title = 'WORLD';
      sub = 'TOUR';
    }

    canvas.drawRect(rect, Paint()..color = bg);
    _drawCenteredText(
      canvas,
      title,
      Offset(rect.center.dx, rect.center.dy - rect.height * 0.12),
      fontSize: math.max(8, rect.width * 0.16),
      color: fg,
      bold: true,
      maxWidth: rect.width * 0.88,
    );
    _drawCenteredText(
      canvas,
      sub,
      Offset(rect.center.dx, rect.center.dy + rect.height * 0.18),
      fontSize: math.max(7, rect.width * 0.13),
      color: fg,
      bold: true,
      maxWidth: rect.width * 0.88,
    );
  }

  void _renderCityTile(
    Canvas canvas,
    Rect rect,
    BoardTileModel tile,
    CityModel city,
    GameRoomStateModel state,
    Color accent,
  ) {
    final bannerThick = math.min(rect.width, rect.height) * 0.22;
    late Rect bannerRect;
    late Rect bodyRect;

    if (tile.side == 0) {
      bannerRect = Rect.fromLTWH(rect.left, rect.top, rect.width, bannerThick);
      bodyRect = Rect.fromLTWH(rect.left, rect.top + bannerThick, rect.width, rect.height - bannerThick);
    } else if (tile.side == 1) {
      bannerRect = Rect.fromLTWH(rect.right - bannerThick, rect.top, bannerThick, rect.height);
      bodyRect = Rect.fromLTWH(rect.left, rect.top, rect.width - bannerThick, rect.height);
    } else if (tile.side == 2) {
      bannerRect = Rect.fromLTWH(rect.left, rect.bottom - bannerThick, rect.width, bannerThick);
      bodyRect = Rect.fromLTWH(rect.left, rect.top, rect.width, rect.height - bannerThick);
    } else {
      bannerRect = Rect.fromLTWH(rect.left, rect.top, bannerThick, rect.height);
      bodyRect = Rect.fromLTWH(rect.left + bannerThick, rect.top, rect.width - bannerThick, rect.height);
    }

    // Regional color header
    canvas.drawRect(bannerRect, Paint()..color = accent);

    // Subtle sky tint & miniature landmark illustration inside tile body
    canvas.save();
    canvas.clipRect(bodyRect);
    canvas.drawRect(
      bodyRect,
      Paint()..color = Color.lerp(Colors.white, accent, 0.08)!,
    );
    canvas.translate(bodyRect.left, bodyRect.top);
    drawCityLandmarkVector(
      canvas,
      bodyRect.size,
      bodyRect.height * 0.88,
      city.slug,
      Paint()..color = AppColors.navy.withValues(alpha: 0.18),
      accent.withValues(alpha: 0.25),
    );
    canvas.restore();

    final textSize = math.max(5.8, math.min(rect.width, rect.height) * 0.14);
    _drawCenteredText(
      canvas,
      city.name,
      Offset(bodyRect.center.dx, bodyRect.top + bodyRect.height * 0.30),
      fontSize: textSize,
      color: AppColors.navy,
      bold: true,
      maxWidth: bodyRect.width * 0.92,
    );

    final priceLabel = city.ownershipState == 'MORTGAGED'
        ? 'MORT'
        : '\$${(city.purchasePrice / 1000).round()}k';
    _drawCenteredText(
      canvas,
      priceLabel,
      Offset(bodyRect.center.dx, bodyRect.top + bodyRect.height * 0.72),
      fontSize: textSize * 0.92,
      color: city.ownershipState == 'MORTGAGED' ? AppColors.danger : AppColors.primaryDark,
      bold: true,
      maxWidth: bodyRect.width * 0.90,
    );

    // Ownership dot on regional banner
    if (city.ownerId != null) {
      final owner = state.players[city.ownerId];
      if (owner != null) {
        final ownerColor = parseHexColor(owner.tokenColor);
        final dotR = math.min(bannerRect.width, bannerRect.height) * 0.36;
        canvas.drawCircle(bannerRect.center, dotR, Paint()..color = ownerColor);
        canvas.drawCircle(
          bannerRect.center,
          dotR,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
      }
    }

    if (city.developmentLevel > 0) {
      _drawCenteredText(
        canvas,
        '★' * city.developmentLevel,
        Offset(bodyRect.center.dx, bodyRect.top + bodyRect.height * 0.90),
        fontSize: math.max(5.5, textSize * 0.75),
        color: AppColors.gold,
        bold: true,
        maxWidth: bodyRect.width * 0.9,
      );
    }
  }

  void _renderSpecialTile(Canvas canvas, Rect rect, BoardTileModel tile, Color accent) {
    canvas.drawRect(rect, Paint()..color = accent.withValues(alpha: 0.10));
    final fs = math.max(5.6, math.min(rect.width, rect.height) * 0.13);
    _drawCenteredText(
      canvas,
      tile.label,
      Offset(rect.center.dx, rect.center.dy - rect.height * 0.10),
      fontSize: fs,
      color: AppColors.navy,
      bold: true,
      maxWidth: rect.width * 0.90,
    );
    _drawCenteredText(
      canvas,
      tile.tileType.replaceAll('_', ' '),
      Offset(rect.center.dx, rect.center.dy + rect.height * 0.22),
      fontSize: fs * 0.78,
      color: accent,
      bold: true,
      maxWidth: rect.width * 0.88,
    );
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
        final clusterRadius = playersAtTile.length > 1 ? math.min(r1.width, r1.height) * 0.23 : 0.0;
        final pos = center + Offset(math.cos(angle) * clusterRadius, math.sin(angle) * clusterRadius);

        final radius = math.max(5.5, math.min(r1.width, r1.height) * 0.22);
        final isActive = state.activePlayerId == p.userId;
        final tokenColor = parseHexColor(p.tokenColor);

        if (isActive) {
          final pulse = 1.0 + math.sin(_pulseTime * 5) * 0.18;
          canvas.drawCircle(
            pos,
            radius * 1.48 * pulse,
            Paint()..color = AppColors.goldBright.withValues(alpha: 0.42),
          );
        }

        // Token shadow + crisp white ring
        canvas.drawCircle(pos + const Offset(0, 1.5), radius, Paint()..color = AppColors.navy.withValues(alpha: 0.35));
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
          fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
          height: 1.08,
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
