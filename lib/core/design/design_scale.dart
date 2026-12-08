import 'package:flutter/material.dart';

/// Lays the app out at the Figma frame's width and scales it to the real
/// screen, so every device shows the design in the same proportions.
///
/// The design is drawn at 440 logical px wide. A 360-wide phone (e.g. an
/// OPPO Find X9 Ultra at 1440 px / density 4) would otherwise show every
/// element ~22% larger relative to the screen, pushing chips off the edge and
/// changing the composition; a 411-wide phone ~7%. Here the whole app sees a
/// 440-wide screen (height follows the device's aspect ratio) and is scaled
/// back down — text and vectors are drawn at the real resolution, so nothing
/// is blurred.
///
/// MediaQuery is rewritten to match: safe areas, keyboard insets and gesture
/// insets are converted into design units, and devicePixelRatio is raised so
/// images still decode at full sharpness. On tablets and large foldables the
/// scale is capped, so the UI grows a little and the layout widens instead of
/// ballooning.
class DesignScale extends StatelessWidget {
  const DesignScale({super.key, required this.child});

  final Widget child;

  /// Width of the Figma frames.
  static const designWidth = 440.0;
  static const _minScale = 0.7;
  static const _maxScale = 1.2;
  static const _maxTextScale = 1.15;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    // Text follows the design size: a smaller system font setting (e.g. 0.9
    // on some OPPO/ColorOS phones) would rewrap headlines and shrink labels
    // away from the design. Larger settings are still honoured, up to what
    // the fixed-height pills and fields can hold.
    final textScaler = mq.textScaler.clamp(
      minScaleFactor: 1,
      maxScaleFactor: _maxTextScale,
    );
    final width = mq.size.width;
    final scale = width <= 0
        ? 1.0
        : (width / designWidth).clamp(_minScale, _maxScale);
    if ((scale - 1).abs() < 0.001) {
      return MediaQuery(
        data: mq.copyWith(textScaler: textScaler),
        child: child,
      );
    }

    final size = mq.size / scale;
    return MediaQuery(
      data: mq.copyWith(
        textScaler: textScaler,
        size: size,
        devicePixelRatio: mq.devicePixelRatio * scale,
        padding: mq.padding / scale,
        viewPadding: mq.viewPadding / scale,
        viewInsets: mq.viewInsets / scale,
        systemGestureInsets: mq.systemGestureInsets / scale,
      ),
      child: FittedBox(
        fit: BoxFit.fill,
        alignment: Alignment.topLeft,
        child: SizedBox(width: size.width, height: size.height, child: child),
      ),
    );
  }
}
