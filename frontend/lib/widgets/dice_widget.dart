import 'dart:math';
import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

class AnimatedDicePair extends StatefulWidget {
  final List<int> dice;
  final bool rolling;

  const AnimatedDicePair({
    super.key,
    required this.dice,
    this.rolling = false,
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
              Transform.rotate(angle: angle, child: _DieFace(value: d1)),
              const SizedBox(width: 8),
              Transform.rotate(angle: -angle, child: _DieFace(value: d2)),
            ],
          ),
        );
      },
    );
  }
}

class _DieFace extends StatelessWidget {
  final int value;
  const _DieFace({required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.35), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.12),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        '$value',
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: AppColors.primaryDark,
        ),
      ),
    );
  }
}
