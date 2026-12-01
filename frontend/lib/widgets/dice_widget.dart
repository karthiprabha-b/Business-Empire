import 'dart:math';
import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

class AnimatedDicePair extends StatefulWidget {
  final List<int> dice;
  final bool rolling;
  final bool compact;

  const AnimatedDicePair({
    super.key,
    required this.dice,
    this.rolling = false,
    this.compact = false,
  });

  @override
  State<AnimatedDicePair> createState() => _AnimatedDicePairState();
}

class _AnimatedDicePairState extends State<AnimatedDicePair> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  }

  @override
  void didUpdateWidget(covariant AnimatedDicePair oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.dice != oldWidget.dice || (widget.rolling && !oldWidget.rolling)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d1 = widget.dice.isNotEmpty ? widget.dice[0] : 1;
    final d2 = widget.dice.length > 1 ? widget.dice[1] : 1;
    final size = widget.compact ? 22.0 : 38.0;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final angle = sin(_controller.value * pi * 2) * 0.25;
        final scale = 1.0 + sin(_controller.value * pi) * 0.12;
        return Transform.scale(
          scale: scale,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform.rotate(angle: angle, child: _DieFace(value: d1, size: size)),
              SizedBox(width: widget.compact ? 4 : 8),
              Transform.rotate(angle: -angle, child: _DieFace(value: d2, size: size)),
            ],
          ),
        );
      },
    );
  }
}

class _DieFace extends StatelessWidget {
  final int value;
  final double size;
  const _DieFace({required this.value, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.26),
        border: Border.all(color: AppColors.navy.withValues(alpha: 0.28), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.14),
            blurRadius: 4,
            offset: const Offset(0, 1.5),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        '$value',
        style: TextStyle(
          fontSize: size * 0.52,
          fontWeight: FontWeight.w900,
          color: AppColors.navy,
        ),
      ),
    );
  }
}
