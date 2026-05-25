import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../app_theme.dart';

// ─────────────────────────────────────────────────────────────
//  SCANLINE OVERLAY  — CRT effect
// ─────────────────────────────────────────────────────────────
class ScanlineOverlay extends StatelessWidget {
  final Widget child;
  final double opacity;
  const ScanlineOverlay({super.key, required this.child, this.opacity = 0.04});

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          child,
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _ScanlinePainter(opacity)),
            ),
          ),
        ],
      );
}

class _ScanlinePainter extends CustomPainter {
  final double opacity;
  _ScanlinePainter(this.opacity);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black.withValues(alpha: opacity)
      ..strokeWidth = 1;
    for (double y = 0; y < size.height; y += 3) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_ScanlinePainter o) => o.opacity != opacity;
}

// ─────────────────────────────────────────────────────────────
//  GRID BACKGROUND
// ─────────────────────────────────────────────────────────────
class GridBackground extends StatelessWidget {
  final Widget child;
  const GridBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _GridPainter()),
          ),
          child,
        ],
      );
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = TacticalColors.primary.withValues(alpha: 0.04)
      ..strokeWidth = 0.5;
    const step = 32.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter _) => false;
}

// ─────────────────────────────────────────────────────────────
//  BLINKING CURSOR
// ─────────────────────────────────────────────────────────────
class BlinkingCursor extends StatefulWidget {
  final Color color;
  const BlinkingCursor({super.key, this.color = TacticalColors.primary});

  @override
  State<BlinkingCursor> createState() => _BlinkingCursorState();
}

class _BlinkingCursorState extends State<BlinkingCursor>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _ctrl,
        child: Text('█', style: TextStyle(color: widget.color, fontSize: 14)),
      );
}

// ─────────────────────────────────────────────────────────────
//  TACTICAL PANEL  — bordered box with corner markers
// ─────────────────────────────────────────────────────────────
class TacticalPanel extends StatelessWidget {
  final Widget child;
  final String? label;
  final EdgeInsets padding;
  final Color borderColor;

  const TacticalPanel({
    super.key,
    required this.child,
    this.label,
    this.padding = const EdgeInsets.all(12),
    this.borderColor = TacticalColors.faintGreen,
  });

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: TacticalColors.panel,
          border: Border.all(color: borderColor, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (label != null)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                color: borderColor.withValues(alpha: 0.3),
                child: Text(
                  label!,
                  style: GoogleFonts.vt323(
                    color: TacticalColors.primary,
                    fontSize: 13,
                    letterSpacing: 2,
                  ),
                ),
              ),
            Padding(padding: padding, child: child),
          ],
        ),
      );
}

// ─────────────────────────────────────────────────────────────
//  TACTICAL BUTTON
// ─────────────────────────────────────────────────────────────
class TacticalButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final IconData? icon;
  final bool small;
  final bool danger;

  const TacticalButton({
    super.key,
    required this.label,
    this.onPressed,
    this.color,
    this.icon,
    this.small = false,
    this.danger = false,
  });

  @override
  State<TacticalButton> createState() => _TacticalButtonState();
}

class _TacticalButtonState extends State<TacticalButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.danger
        ? TacticalColors.danger
        : (widget.color ?? TacticalColors.primary);

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onPressed?.call();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 80),
        padding: EdgeInsets.symmetric(
          horizontal: widget.small ? 12 : 18,
          vertical: widget.small ? 6 : 11,
        ),
        decoration: BoxDecoration(
          color:
              _pressed ? c.withValues(alpha: 0.25) : c.withValues(alpha: 0.08),
          border: Border.all(color: c, width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.icon != null) ...[
              Icon(widget.icon, color: c, size: widget.small ? 14 : 18),
              const SizedBox(width: 6),
            ],
            Text(
              widget.label,
              style: GoogleFonts.vt323(
                color: c,
                fontSize: widget.small ? 14 : 18,
                letterSpacing: 2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  STATUS BADGE
// ─────────────────────────────────────────────────────────────
class StatusBadge extends StatelessWidget {
  final String text;
  final bool online;
  const StatusBadge({super.key, required this.text, this.online = true});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PulseDot(online: online),
          const SizedBox(width: 4),
          Text(
            text,
            style: GoogleFonts.shareTechMono(
              color: online ? TacticalColors.primary : TacticalColors.textDim,
              fontSize: 11,
              letterSpacing: 1,
            ),
          ),
        ],
      );
}

class _PulseDot extends StatefulWidget {
  final bool online;
  const _PulseDot({this.online = true});

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.online) {
      return Container(
          width: 6,
          height: 6,
          decoration: const BoxDecoration(
              color: TacticalColors.textMuted, shape: BoxShape.circle));
    }
    return FadeTransition(
      opacity: Tween(begin: 0.4, end: 1.0).animate(_ctrl),
      child: Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(
          color: TacticalColors.primary,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
                color: TacticalColors.primary.withValues(alpha: 0.8),
                blurRadius: 4)
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  RADAR ANIMATION  — for discovery screen
// ─────────────────────────────────────────────────────────────
class RadarWidget extends StatefulWidget {
  final List<String> detectedCallsigns;
  const RadarWidget({super.key, required this.detectedCallsigns});

  @override
  State<RadarWidget> createState() => _RadarWidgetState();
}

class _RadarWidgetState extends State<RadarWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl =
        AnimationController(vsync: this, duration: const Duration(seconds: 3))
          ..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) => CustomPaint(
          painter: _RadarPainter(
            angle: _ctrl.value * 2 * pi,
            detectedCount: widget.detectedCallsigns.length,
          ),
          child: const SizedBox(width: 220, height: 220),
        ),
      );
}

class _RadarPainter extends CustomPainter {
  final double angle;
  final int detectedCount;

  _RadarPainter({required this.angle, required this.detectedCount});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = size.width / 2 - 4;

    final circlePaint = Paint()
      ..color = TacticalColors.primary.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    // Concentric circles
    for (int i = 1; i <= 4; i++) {
      canvas.drawCircle(Offset(cx, cy), r * i / 4, circlePaint);
    }

    // Cross-hair
    final linePaint = Paint()
      ..color = TacticalColors.primary.withValues(alpha: 0.2)
      ..strokeWidth = 0.5;
    canvas.drawLine(Offset(cx, cy - r), Offset(cx, cy + r), linePaint);
    canvas.drawLine(Offset(cx - r, cy), Offset(cx + r, cy), linePaint);

    // Sweep beam
    final sweepPaint = Paint()
      ..shader = SweepGradient(
        colors: [
          TacticalColors.primary.withValues(alpha: 0.0),
          TacticalColors.primary.withValues(alpha: 0.5),
          TacticalColors.primary.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.08, 0.15],
        startAngle: angle - 0.1,
        endAngle: angle + 1.2,
      ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: r));
    canvas.drawCircle(Offset(cx, cy), r, sweepPaint);

    // Detected blips
    for (int i = 0; i < detectedCount; i++) {
      final blipAngle = (i * 2.4 + 1.1) % (2 * pi);
      final blipR = r * (0.3 + (i % 3) * 0.22);
      final bx = cx + cos(blipAngle) * blipR;
      final by = cy + sin(blipAngle) * blipR;

      final opacity = ((angle - blipAngle + 2 * pi) % (2 * pi)) < pi
          ? (1.0 - ((angle - blipAngle + 2 * pi) % (2 * pi)) / pi) * 0.9 + 0.1
          : 0.15;

      canvas.drawCircle(
        Offset(bx, by),
        4,
        Paint()
          ..color = TacticalColors.primary.withValues(alpha: opacity)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }

    // Outer ring
    canvas.drawCircle(
      Offset(cx, cy),
      r,
      Paint()
        ..color = TacticalColors.primary.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_RadarPainter o) =>
      o.angle != angle || o.detectedCount != detectedCount;
}

// ─────────────────────────────────────────────────────────────
//  CLASSIFIED HEADER BANNER
// ─────────────────────────────────────────────────────────────
class ClassifiedBanner extends StatelessWidget {
  const ClassifiedBanner({super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 3),
        color: TacticalColors.danger.withValues(alpha: 0.85),
        child: Text(
          '[ TOP SECRET — UNAUTHORIZED ACCESS PROHIBITED ]',
          textAlign: TextAlign.center,
          style: GoogleFonts.vt323(
            color: Colors.white,
            fontSize: 12,
            letterSpacing: 2,
          ),
        ),
      );
}

// ─────────────────────────────────────────────────────────────
//  SIGNAL BAR
// ─────────────────────────────────────────────────────────────
class SignalBar extends StatelessWidget {
  final int level; // 0-5
  const SignalBar({super.key, required this.level});

  @override
  Widget build(BuildContext context) {
    const bars = 5;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(bars, (i) {
        final filled = i < level;
        return Container(
          width: 4,
          height: 4.0 + i * 2.5,
          margin: const EdgeInsets.only(right: 1.5),
          color: filled ? TacticalColors.primary : TacticalColors.faintGreen,
        );
      }),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  TERMINAL TEXT FIELD
// ─────────────────────────────────────────────────────────────
class TerminalTextField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final String? label;
  final bool obscure;
  final VoidCallback? onSubmit;
  final int maxLines;

  const TerminalTextField({
    super.key,
    required this.controller,
    this.hint = '',
    this.label,
    this.obscure = false,
    this.onSubmit,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (label != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                label!,
                style: GoogleFonts.shareTechMono(
                  color: TacticalColors.textDim,
                  fontSize: 11,
                  letterSpacing: 2,
                ),
              ),
            ),
          TextField(
            controller: controller,
            obscureText: obscure,
            maxLines: maxLines,
            style: GoogleFonts.shareTechMono(
              color: TacticalColors.primary,
              fontSize: 14,
            ),
            cursorColor: TacticalColors.primary,
            cursorWidth: 8,
            onSubmitted: onSubmit == null ? null : (_) => onSubmit!(),
            decoration: InputDecoration(
              hintText: hint,
              prefixText: '> ',
              prefixStyle: GoogleFonts.shareTechMono(
                color: TacticalColors.primary60,
                fontSize: 14,
              ),
              filled: true,
              fillColor: TacticalColors.surface,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(0),
                borderSide: const BorderSide(color: TacticalColors.faintGreen),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(0),
                borderSide: const BorderSide(color: TacticalColors.faintGreen),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(0),
                borderSide:
                    const BorderSide(color: TacticalColors.primary, width: 1.5),
              ),
              hintStyle: GoogleFonts.shareTechMono(
                color: TacticalColors.textMuted,
                fontSize: 13,
              ),
            ),
          ),
        ],
      );
}
