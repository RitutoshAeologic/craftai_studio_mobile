import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'glass_orb.dart';

/// The generation screen's preview area: the [GlassOrb] loader while the
/// job runs; when [done], the orb fades out and the finished image fades
/// in as a card with the result's aspect [ratio].
class GenerationOrb extends StatefulWidget {
  const GenerationOrb({
    super.key,
    required this.clock,
    required this.done,
    required this.ratio,
    this.child,
    this.onSettled,
    this.prompt = '',
  });

  /// The prompt; the names in it label the loader's bubbles.
  final String prompt;

  /// Shared clock (seconds) that drives the orb.
  final ValueListenable<double> clock;

  /// The result is ready ([child] shows it, already decoded).
  final bool done;

  /// Final card's aspect ratio (width / height).
  final double ratio;

  /// The finished result, laid out at the final card's size.
  final Widget? child;

  /// The fade to the result has finished (or was skipped).
  final VoidCallback? onSettled;

  @override
  State<GenerationOrb> createState() => _GenerationOrbState();
}

class _GenerationOrbState extends State<GenerationOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void initState() {
    super.initState();
    // Reported after the frame, as it may complete during a build.
    _fade.addStatusListener((s) {
      if (s != AnimationStatus.completed) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onSettled?.call();
      });
    });
    if (widget.done) _fade.value = 1;
  }

  @override
  void didUpdateWidget(covariant GenerationOrb old) {
    super.didUpdateWidget(old);
    if (!old.done && widget.done) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _fade.value = 1;
      } else {
        HapticFeedback.lightImpact();
        _fade.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      final cw = w / h > widget.ratio ? h * widget.ratio : w;
      final ch = w / h > widget.ratio ? h : w / widget.ratio;
      final orbSize = math.min(400.0, math.min(w, h));
      final card = widget.child == null
          ? null
          : SizedBox(
              width: cw,
              height: ch,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: RepaintBoundary(child: widget.child),
              ),
            );
      return AnimatedBuilder(
        animation: _fade,
        builder: (context, _) {
          final f = _fade.value;
          final orbOut = Curves.easeIn.transform(
            const Interval(0, 0.6).transform(f),
          );
          final cardIn = Curves.easeOut.transform(
            const Interval(0.3, 1).transform(f),
          );
          return Stack(
            alignment: Alignment.center,
            children: [
              if (orbOut < 1)
                Opacity(
                  opacity: 1 - orbOut,
                  child: GlassOrb(
                    size: orbSize,
                    clock: widget.clock,
                    words: GlassOrb.names(widget.prompt),
                  ),
                ),
              if (widget.done && card != null && cardIn > 0)
                Opacity(
                  opacity: cardIn,
                  child: Transform.scale(
                    scale: 0.96 + 0.04 * cardIn,
                    child: card,
                  ),
                ),
            ],
          );
        },
      );
    },
  );
}
