import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/design/designer_ai_facade.dart';
import '../../../core/design/craft_theme.dart';

/// Whether [item] has its original kept for a before/after comparison.
bool hasBeforeAfter(LibraryItem? item) =>
    item != null &&
    !item.isVideo &&
    item.beforePath != null &&
    File(item.beforePath!).existsSync();

/// Before/after comparison: the original on the left of a draggable
/// divider, the result on the right.
///
/// Both images fill the same box with the same cover fit (the result's
/// aspect ratio), so they line up pixel for pixel. Pinch or double-tap to
/// zoom — both images move together, and the divider stays where it is on
/// screen — to see the difference in fine detail.
class BeforeAfterView extends StatefulWidget {
  const BeforeAfterView({
    super.key,
    required this.beforePath,
    required this.afterPath,
    this.beforeLabel = 'Before',
    this.afterLabel = 'After',
  });

  final String beforePath;
  final String afterPath;
  final String beforeLabel;
  final String afterLabel;

  @override
  State<BeforeAfterView> createState() => _BeforeAfterViewState();
}

class _BeforeAfterViewState extends State<BeforeAfterView> {
  /// Divider position, 0..1 of the view's width (screen space).
  final _split = ValueNotifier<double>(0.5);
  final _zoom = TransformationController();
  Offset? _doubleTapAt;

  @override
  void dispose() {
    _split.dispose();
    _zoom.dispose();
    super.dispose();
  }

  void _drag(double dx, double width) {
    _split.value = (_split.value + dx / width).clamp(0.0, 1.0);
  }

  void _toggleZoom() {
    final at = _doubleTapAt;
    if (_zoom.value.getMaxScaleOnAxis() > 1.01 || at == null) {
      _zoom.value = Matrix4.identity();
    } else {
      const s = 3.0;
      _zoom.value = Matrix4.identity()
        ..translateByDouble(-at.dx * (s - 1), -at.dy * (s - 1), 0, 1)
        ..scaleByDouble(s, s, 1, 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        // Images: full resolution, so zooming in shows the real detail.
        Widget image(String path) => Image.file(
          File(path),
          fit: BoxFit.cover,
          width: size.width,
          height: size.height,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => const ColoredBox(color: Colors.black),
        );

        return Stack(
          children: [
            // Zoomable pair: the result, with the original clipped on top
            // up to the divider (converted into the zoomed image's space).
            GestureDetector(
              onDoubleTapDown: (d) => _doubleTapAt = d.localPosition,
              onDoubleTap: _toggleZoom,
              child: InteractiveViewer(
                transformationController: _zoom,
                maxScale: 8,
                child: SizedBox.fromSize(
                  size: size,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      RepaintBoundary(child: image(widget.afterPath)),
                      ListenableBuilder(
                        listenable: Listenable.merge([_split, _zoom]),
                        builder: (context, child) {
                          final x = _zoom
                              .toScene(Offset(_split.value * size.width, 0))
                              .dx;
                          return ClipRect(clipper: _LeftOf(x), child: child);
                        },
                        child: RepaintBoundary(child: image(widget.beforePath)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Divider, handle and labels sit in screen space.
            ValueListenableBuilder<double>(
              valueListenable: _split,
              builder: (context, split, _) {
                final x = split * size.width;
                return Stack(
                  children: [
                    Positioned(
                      left: 16,
                      top: 16,
                      child: _Tag(widget.beforeLabel, visible: split > 0.18),
                    ),
                    Positioned(
                      right: 16,
                      top: 16,
                      child: _Tag(widget.afterLabel, visible: split < 0.82),
                    ),
                    Positioned(
                      left: x - 1,
                      top: 0,
                      bottom: 0,
                      child: IgnorePointer(
                        child: Container(
                          width: 2,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.35),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Wide touch strip around the divider: drags here move
                    // the divider; anywhere else pans / zooms the images.
                    Positioned(
                      left: x - 28,
                      top: 0,
                      bottom: 0,
                      width: 56,
                      child: Semantics(
                        slider: true,
                        label: 'Before and after comparison',
                        value: '${(split * 100).round()}% original',
                        increasedValue:
                            '${((split + 0.1).clamp(0.0, 1.0) * 100).round()}% original',
                        decreasedValue:
                            '${((split - 0.1).clamp(0.0, 1.0) * 100).round()}% original',
                        onIncrease: () =>
                            _split.value = (split + 0.1).clamp(0.0, 1.0),
                        onDecrease: () =>
                            _split.value = (split - 0.1).clamp(0.0, 1.0),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onHorizontalDragStart: (_) =>
                              HapticFeedback.selectionClick(),
                          onHorizontalDragUpdate: (d) =>
                              _drag(d.delta.dx, size.width),
                          child: const Center(child: _Handle()),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _LeftOf extends CustomClipper<Rect> {
  const _LeftOf(this.x);
  final double x;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, 0, x.clamp(0.0, size.width), size.height);

  @override
  bool shouldReclip(_LeftOf old) => old.x != x;
}

/// Frosted round knob with left/right arrows (same glass as the app's
/// fields).
class _Handle extends StatelessWidget {
  const _Handle();

  @override
  Widget build(BuildContext context) => ClipOval(
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0x66FFFFFF), Color(0x26FFFFFF)],
          ),
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.chevron_left_rounded, size: 18, color: Colors.white),
            Icon(Icons.chevron_right_rounded, size: 18, color: Colors.white),
          ],
        ),
      ),
    ),
  );
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {required this.visible});
  final String text;
  final bool visible;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: const Duration(milliseconds: 160),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            color: Colors.black.withValues(alpha: 0.35),
            child: Text(
              text,
              style: AppText.inter(size: 12.5, weight: FontWeight.w600),
            ),
          ),
        ),
      ),
    ),
  );
}
