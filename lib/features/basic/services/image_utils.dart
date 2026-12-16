import 'dart:async';
import 'dart:math' as math;
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Image decoding, resizing and pixel conversions.
abstract final class ImageUtils {
  /// Generation sizes for an aspect ratio at a model's native resolution:
  /// about base² pixels, sides multiples of 64 (the SDXL training buckets
  /// for base 1024).
  static (int, int) sizeFor(String aspect, int base, {double? autoRatio}) {
    final ratio = switch (aspect) {
      '1:1' => 1.0,
      '3:4' => 3 / 4,
      '4:3' => 4 / 3,
      '9:16' => 9 / 16,
      '16:9' => 16 / 9,
      _ => autoRatio ?? 1.0,
    };
    final area = base * base;
    int snap(double v) => ((v / 64).round() * 64).clamp(base ~/ 2, base * 2);
    final w = snap(math.sqrt(area * ratio));
    final h = snap(area / w);
    return (w, h);
  }

  static Future<ui.Image> decodeFile(String path, {int? maxSide}) async =>
      decodeBytes(await File(path).readAsBytes(), maxSide: maxSide);

  /// Decodes an encoded image (PNG/JPEG/WebP) off the UI thread.
  static Future<ui.Image> decodeBytes(Uint8List bytes, {int? maxSide}) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    int? tw, th;
    if (maxSide != null) {
      final s =
          maxSide /
          (descriptor.width > descriptor.height
              ? descriptor.width
              : descriptor.height);
      if (s < 1) {
        tw = (descriptor.width * s).round();
        th = (descriptor.height * s).round();
      }
    }
    final codec = await descriptor.instantiateCodec(
      targetWidth: tw,
      targetHeight: th,
    );
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  /// Center-crops [src] to w:h and scales it to exactly w × h, as RGB.
  static Future<Uint8List> toRgbCover(ui.Image src, int w, int h) async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final dst = ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
    final fitted = applyBoxFit(
      BoxFit.cover,
      Size(src.width.toDouble(), src.height.toDouble()),
      dst.size,
    );
    final srcRect = Alignment.center.inscribe(
      fitted.source,
      ui.Offset.zero & Size(src.width.toDouble(), src.height.toDouble()),
    );
    canvas.drawImageRect(
      src,
      srcRect,
      dst,
      ui.Paint()..filterQuality = ui.FilterQuality.high,
    );
    final img = await recorder.endRecording().toImage(w, h);
    final data = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    img.dispose();
    final rgba = data.buffer.asUint8List();
    final rgb = Uint8List(w * h * 3);
    for (var i = 0, j = 0; i < rgba.length; i += 4, j += 3) {
      rgb[j] = rgba[i];
      rgb[j + 1] = rgba[i + 1];
      rgb[j + 2] = rgba[i + 2];
    }
    return rgb;
  }

  static Future<ui.Image> fromRgba(Uint8List rgba, int w, int h) {
    final c = Completer<ui.Image>();
    ui.decodeImageFromPixels(rgba, w, h, ui.PixelFormat.rgba8888, c.complete);
    return c.future;
  }

  static Future<ui.Image> fromRgb(Uint8List rgb, int w, int h) {
    final rgba = Uint8List(w * h * 4);
    for (var i = 0, j = 0; j < rgb.length; i += 4, j += 3) {
      rgba[i] = rgb[j];
      rgba[i + 1] = rgb[j + 1];
      rgba[i + 2] = rgb[j + 2];
      rgba[i + 3] = 255;
    }
    final c = Completer<ui.Image>();
    ui.decodeImageFromPixels(rgba, w, h, ui.PixelFormat.rgba8888, c.complete);
    return c.future;
  }

  /// Scales [src] so its long side is [longSide] (high-quality filter).
  static Future<ui.Image> resizeLongSide(ui.Image src, int longSide) async {
    final s = longSide / (src.width > src.height ? src.width : src.height);
    final w = (src.width * s).round(), h = (src.height * s).round();
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawImageRect(
      src,
      ui.Rect.fromLTWH(0, 0, src.width.toDouble(), src.height.toDouble()),
      ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.high,
    );
    return recorder.endRecording().toImage(w, h);
  }

  static Future<Uint8List> rgba(ui.Image img) async => (await img.toByteData(
    format: ui.ImageByteFormat.rawRgba,
  ))!.buffer.asUint8List();

  static Future<Uint8List> png(ui.Image img) async => (await img.toByteData(
    format: ui.ImageByteFormat.png,
  ))!.buffer.asUint8List();

  /// Enlarges [src] to [longSide] for 2k / 4k output: a high-quality GPU
  /// resample, then an unsharp mask (off the UI isolate) to restore edge
  /// crispness. No model involved, so it is quick and needs little memory
  /// (about 4 bytes per output pixel, twice).
  static Future<ui.Image> enlarge(
    ui.Image src,
    int longSide, {
    double amount = 0.55,
  }) async {
    final big = await resizeLongSide(src, longSide);
    final w = big.width, h = big.height;
    final px = await rgba(big);
    big.dispose();
    final sharp = await Isolate.run(() => _unsharp(px, w, h, amount));
    return fromRgba(sharp, w, h);
  }

  /// out = x + amount·(x − blur3×3(x)), per colour channel; alpha kept.
  static Uint8List _unsharp(Uint8List src, int w, int h, double amount) {
    final out = Uint8List(src.length);
    final k = (amount * 256).round();
    final stride = w * 4;
    // Horizontal 3-tap sums, then vertical: a 3×3 box blur in two passes.
    final hsum = Uint16List(src.length);
    for (var y = 0; y < h; y++) {
      final row = y * stride;
      for (var x = 0; x < w; x++) {
        final i = row + x * 4;
        final l = x > 0 ? i - 4 : i, r = x < w - 1 ? i + 4 : i;
        hsum[i] = src[l] + src[i] + src[r];
        hsum[i + 1] = src[l + 1] + src[i + 1] + src[r + 1];
        hsum[i + 2] = src[l + 2] + src[i + 2] + src[r + 2];
      }
    }
    for (var y = 0; y < h; y++) {
      final row = y * stride;
      final up = y > 0 ? row - stride : row;
      final dn = y < h - 1 ? row + stride : row;
      for (var x = 0; x < w * 4; x += 4) {
        for (var c = 0; c < 3; c++) {
          final i = row + x + c;
          final blur = (hsum[up + x + c] + hsum[i] + hsum[dn + x + c]) ~/ 9;
          final v = src[i] + (((src[i] - blur) * k) >> 8);
          out[i] = v < 0 ? 0 : (v > 255 ? 255 : v);
        }
        out[row + x + 3] = src[row + x + 3];
      }
    }
    return out;
  }
}
