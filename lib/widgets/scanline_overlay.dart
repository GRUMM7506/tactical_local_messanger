import 'dart:math';
import 'package:flutter/material.dart';

class ScanlineOverlay extends StatefulWidget {
  final Widget child;
  final double opacity;
  final bool animated;

  const ScanlineOverlay({
    super.key,
    required this.child,
    this.opacity = 0.05,
    this.animated = true,
  });

  @override
  State<ScanlineOverlay> createState() => _ScanlineOverlayState();
}

class _ScanlineOverlayState extends State<ScanlineOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    if (widget.animated) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Stack(
          children: [
            widget.child,
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _ScanlinePainter(
                    opacity: widget.opacity,
                    offset: _controller.value,
                    noise: _random.nextDouble() * 0.02,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ScanlinePainter extends CustomPainter {
  final double opacity;
  final double offset;
  final double noise;

  _ScanlinePainter({
    required this.opacity,
    required this.offset,
    required this.noise,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black.withValues(alpha: opacity + noise)
      ..strokeWidth = 1.0;

    // Drawing scanlines
    for (double y = 0; y < size.height; y += 3) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }

    // Moving horizontal bar (simulating CRT refresh)
    final barY = (offset * size.height * 1.5) % size.height;
    final barPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.03)
      ..strokeWidth = 40.0;

    canvas.drawLine(
      Offset(0, barY),
      Offset(size.width, barY),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(_ScanlinePainter oldDelegate) => true;
}
