import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/design/craft_theme.dart';

/// What the prompt text is doing during Prompt Polish.
enum PolishTextFx {
  /// Normal text.
  none,

  /// Polishing: a glowing band sweeps across the current text.
  shimmer,

  /// Polished: the new text appears word by word, each word glowing in a
  /// brand colour, then settling to white.
  reveal,
}

/// Draws [text] over the prompt field, laid out exactly like the field
/// (same [style], same width, colours only change), while the field's own
/// text is hidden. Calls [onDone] when a reveal has finished.
class PolishText extends StatefulWidget {
  const PolishText({
    super.key,
    required this.text,
    required this.style,
    required this.fx,
    this.onDone,
  });

  final String text;
  final TextStyle style;
  final PolishTextFx fx;
  final VoidCallback? onDone;

  /// Glow colours the revealed words cycle through.
  static const glows = [
    AppColors.brandPurple,
    AppColors.brandPink,
    AppColors.brandOrange,
    Color(0xFF5FD4E8),
  ];

  /// Reveal length: longer prompts take a little longer, within limits.
  static Duration revealTime(String text) {
    final words = RegExp(r'\S+').allMatches(text).length;
    return Duration(milliseconds: (500 + words * 38).clamp(900, 2400));
  }

  /// Word [i] of [n]'s progress (0..1) at overall reveal progress [p]:
  /// words start one after another and each takes 35% of the reveal.
  static double wordAt(double p, int i, int n) {
    const span = 0.35;
    final start = n <= 1 ? 0.0 : i / (n - 1) * (1 - span);
    return ((p - start) / span).clamp(0.0, 1.0);
  }

  @override
  State<PolishText> createState() => _PolishTextState();
}

class _PolishTextState extends State<PolishText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void didUpdateWidget(covariant PolishText old) {
    super.didUpdateWidget(old);
    if (old.fx != widget.fx || old.text != widget.text) _run();
  }

  void _run() {
    final still = WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;
    switch (widget.fx) {
      case PolishTextFx.none:
        _c.stop();
      case PolishTextFx.shimmer:
        _c
          ..duration = const Duration(milliseconds: 1700)
          ..repeat();
      case PolishTextFx.reveal:
        if (still) {
          _c.value = 1;
          WidgetsBinding.instance.addPostFrameCallback((_) => _done());
          return;
        }
        _c
          ..duration = PolishText.revealTime(widget.text)
          ..forward(from: 0).whenCompleteOrCancel(() {
            if (_c.value >= 1) _done();
          });
    }
  }

  void _done() {
    if (mounted && widget.fx == PolishTextFx.reveal) widget.onDone?.call();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.fx == PolishTextFx.none) return const SizedBox.shrink();
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => widget.fx == PolishTextFx.shimmer
            ? _shimmer(_c.value)
            : _reveal(_c.value),
      ),
    );
  }

  /// A soft band of light (brand-tinted) crossing the text diagonally.
  Widget _shimmer(double t) {
    final x = -0.6 + 2.2 * Curves.easeInOutSine.transform(t);
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (r) => LinearGradient(
        begin: const Alignment(-1, -0.4),
        end: const Alignment(1, 0.4),
        colors: [
          Colors.white.withValues(alpha: 0.45),
          Colors.white.withValues(alpha: 0.45),
          AppColors.brandPink,
          Colors.white,
          AppColors.brandPurple,
          Colors.white.withValues(alpha: 0.45),
          Colors.white.withValues(alpha: 0.45),
        ],
        stops: [
          0,
          (x - 0.25).clamp(0.0, 1.0),
          (x - 0.1).clamp(0.0, 1.0),
          x.clamp(0.0, 1.0),
          (x + 0.1).clamp(0.0, 1.0),
          (x + 0.25).clamp(0.0, 1.0),
          1,
        ],
      ).createShader(r),
      child: Text(
        widget.text,
        style: widget.style.copyWith(color: Colors.white),
      ),
    );
  }

  /// Word-by-word reveal. Only colours and shadows change, so the layout
  /// matches the field's exactly.
  Widget _reveal(double p) {
    final parts = RegExp(r'\S+|\s+').allMatches(widget.text).toList();
    final n = parts.where((m) => m[0]!.trim().isNotEmpty).length;
    var i = 0;
    final spans = <TextSpan>[];
    for (final m in parts) {
      final s = m[0]!;
      if (s.trim().isEmpty) {
        spans.add(TextSpan(text: s));
        continue;
      }
      final w = PolishText.wordAt(p, i, n);
      final glow = PolishText.glows[i % PolishText.glows.length];
      i++;
      // In: fades up in its glow colour; then cools to white.
      final inA = Curves.easeOut.transform((w / 0.45).clamp(0.0, 1.0));
      final cool = Curves.easeInOut.transform(
        ((w - 0.3) / 0.7).clamp(0.0, 1.0),
      );
      final color = Color.lerp(glow, Colors.white, cool)!;
      final halo = math.sin(math.pi * w) * inA;
      spans.add(
        TextSpan(
          text: s,
          style: TextStyle(
            color: color.withValues(alpha: inA),
            shadows: halo <= 0.01
                ? null
                : [
                    Shadow(
                      color: glow.withValues(alpha: 0.85 * halo),
                      blurRadius: 10,
                    ),
                  ],
          ),
        ),
      );
    }
    return Text.rich(TextSpan(style: widget.style, children: spans));
  }
}
