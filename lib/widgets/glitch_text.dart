import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../app_theme.dart';

/// Animated glitch text widget — randomly flickers characters
/// to simulate a CRT / hacked-terminal display.
class GlitchText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final Duration interval;

  const GlitchText({
    super.key,
    required this.text,
    this.style,
    this.interval = const Duration(milliseconds: 80),
  });

  @override
  State<GlitchText> createState() => _GlitchTextState();
}

class _GlitchTextState extends State<GlitchText> {
  static const _glitchChars = r'!@#$%^&*<>?/|\[]{}~`01';
  final _rng = Random();
  late String _displayed;
  late final _timer = Stream<int>.periodic(
    widget.interval,
    (i) => i,
  ).listen(_onTick);

  @override
  void initState() {
    super.initState();
    _displayed = widget.text;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  void _onTick(int _) {
    if (!mounted) return;
    // 85% of the time show the original text (no glitch)
    if (_rng.nextDouble() > 0.15) {
      if (_displayed != widget.text) setState(() => _displayed = widget.text);
      return;
    }
    // Build a glitched version
    final buf = StringBuffer();
    for (int i = 0; i < widget.text.length; i++) {
      if (_rng.nextDouble() < 0.15) {
        buf.write(_glitchChars[_rng.nextInt(_glitchChars.length)]);
      } else {
        buf.write(widget.text[i]);
      }
    }
    setState(() => _displayed = buf.toString());
  }

  @override
  Widget build(BuildContext context) => Text(
    _displayed,
    style: widget.style ?? GoogleFonts.shareTechMono(
      color: TacticalColors.primary,
      fontSize: 14,
    ),
  );
}
