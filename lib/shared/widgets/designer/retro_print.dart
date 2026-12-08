import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/design/craft_theme.dart';

/// [image] shown as a mid-80s print: warm, faded film colour, grain, a soft
/// light leak, vignette and a red-orange date stamp.
///
/// Each new image "develops": a flash-white frame settles into the graded
/// print, then the date stamp burns in. Reduced motion shows it at once.
class RetroPrint extends StatefulWidget {
  const RetroPrint({
    super.key,
    required this.image,
    this.stamp = '’85  6 15',
    this.alignment = Alignment.center,
  });

  final ImageProvider image;

  /// Date stamp, bottom right; null for none.
  final String? stamp;
  final Alignment alignment;

  @override
  State<RetroPrint> createState() => _RetroPrintState();
}

class _RetroPrintState extends State<RetroPrint>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Develop once the page has finished sliding in, so it's seen.
    final route = ModalRoute.of(context)?.animation;
    if (route == null || route.isCompleted) {
      _develop();
      return;
    }
    void shown(AnimationStatus s) {
      if (s != AnimationStatus.completed) return;
      route.removeStatusListener(shown);
      if (mounted) _develop();
    }

    route.addStatusListener(shown);
  }

  @override
  void didUpdateWidget(RetroPrint old) {
    super.didUpdateWidget(old);
    if (old.image != widget.image) _develop();
  }

  void _develop() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  // Film grade, in Flutter's colour-matrix units (offsets 0–255): lifted,
  // warm blacks, softer contrast, a touch less saturation and blue.
  static const _film = <double>[
    0.86, 0.12, 0.00, 0, 22, //
    0.06, 0.80, 0.06, 0, 14, //
    0.02, 0.12, 0.66, 0, 20, //
    0.00, 0.00, 0.00, 1, 0,
  ];
  static const _identity = <double>[
    1, 0, 0, 0, 0, //
    0, 1, 0, 0, 0, //
    0, 0, 1, 0, 0, //
    0, 0, 0, 1, 0,
  ];

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        final grade = Curves.easeOutCubic.transform(
          ((t - 0.08) / 0.7).clamp(0.0, 1.0),
        );
        final flash = math.pow(1 - (t / 0.45).clamp(0.0, 1.0), 2).toDouble();
        final stampIn = Curves.easeOut.transform(
          ((t - 0.6) / 0.4).clamp(0.0, 1.0),
        );
        final matrix = [
          for (var i = 0; i < 20; i++)
            _identity[i] + (_film[i] - _identity[i]) * grade,
        ];
        return Stack(
          fit: StackFit.expand,
          children: [
            ColorFiltered(
              colorFilter: ColorFilter.matrix(matrix),
              child: Image(
                image: widget.image,
                fit: BoxFit.cover,
                alignment: widget.alignment,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) =>
                    const ColoredBox(color: AppColors.surface),
              ),
            ),
            // Light leak, top-left.
            Opacity(
              opacity: grade,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(-1.1, -1.0),
                    radius: 1.1,
                    colors: [Color(0x40FF8A3D), Color(0x00FF8A3D)],
                  ),
                ),
              ),
            ),
            // Vignette.
            Opacity(
              opacity: grade,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 0.95,
                    colors: [Color(0x00000000), Color(0x66000000)],
                    stops: [0.6, 1],
                  ),
                ),
              ),
            ),
            Opacity(
              opacity: grade,
              child: const RepaintBoundary(
                child: CustomPaint(painter: _GrainPainter()),
              ),
            ),
            if (flash > 0.001)
              ColoredBox(
                color: const Color(0xFFFFF6E8).withValues(alpha: flash * 0.9),
              ),
            if (widget.stamp != null)
              Positioned(
                right: 16,
                bottom: 12,
                child: Opacity(
                  opacity: stampIn,
                  child: Text(
                    widget.stamp!,
                    style:
                        AppText.inter(
                          size: 15,
                          weight: FontWeight.w600,
                          color: const Color(0xFFFF6A2B),
                          letterSpacing: 1.6,
                        ).copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                          shadows: const [
                            Shadow(color: Color(0xAAFF4D12), blurRadius: 6),
                          ],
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

/// Fixed, fine film grain (the same pattern every paint).
class _GrainPainter extends CustomPainter {
  const _GrainPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(85);
    final light = Paint()..color = const Color(0x14FFFFFF);
    final dark = Paint()..color = const Color(0x18000000);
    final n = (size.width * size.height / 60).round();
    for (var i = 0; i < n; i++) {
      canvas.drawRect(
        Rect.fromLTWH(
          r.nextDouble() * size.width,
          r.nextDouble() * size.height,
          1.2,
          1.2,
        ),
        i.isEven ? light : dark,
      );
    }
  }

  @override
  bool shouldRepaint(_GrainPainter old) => false;
}
