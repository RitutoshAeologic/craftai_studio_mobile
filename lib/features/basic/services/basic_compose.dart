import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../views/basic_text_layers.dart';
import 'image_utils.dart';
import 'media_info.dart';

/// Basic Mode's "photo on a template" picture (Figma "AeoCraftAI Basic Mode"
/// → "3rd b"): the template as it is, the user's photo in a white-ringed
/// circle at its lower left, and their caption across the middle.
///
/// Drawn on the phone at the template's own resolution with exactly the
/// layout the create page previews, so the result matches what was seen.
abstract final class BasicCompose {
  /// The picture's design size (the create page's 388×514 preview).
  static const size = Size(388, 514);

  /// The edit area for a video template of [video]'s shape: as tall as the
  /// picture, as wide as the clip's shape allows, so the whole clip shows.
  static Size stageFor(Size video) => video.isEmpty
      ? size
      : Size(size.height * video.width / video.height, size.height);

  /// The photo circle (design units, in the picture) and its white ring.
  static const circle = Rect.fromLTWH(14, 368, 124, 124);
  static const ring = 1.5;

  /// The template's caption, where the design has it ("Jai Shree Ram":
  /// 225×39 at 77, 245 in the picture).
  static const captionCentre = Offset(189.5, 264.5);

  /// Renders [templateAsset] with the photo at [photoPath] and the text
  /// [layers] (each at rest, whatever its animation), at the template's
  /// own resolution, or filling [out] (centred) when given.
  ///
  /// With a null [templateAsset] (and an [out] size) the background stays
  /// transparent: the overlay laid over a video template.
  static Future<ui.Image> render({
    required String? templateAsset,
    required String photoPath,
    required List<TextLayer> layers,
    Size? out,
    Size stage = size,
  }) async {
    ui.Image? template;
    if (templateAsset != null) {
      final f = File(templateAsset);
      if (f.existsSync()) {
        template = await ImageUtils.decodeFile(templateAsset);
      } else {
        final data = await rootBundle.load(templateAsset);
        template = await ImageUtils.decodeBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
      }
    }
    final photo = await ImageUtils.decodeFile(photoPath, maxSide: 1024);
    try {
      final o = out ?? (size * (template!.width / size.width)).round();
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      _toDesign(c, o, stage);
      final paint = Paint()..filterQuality = FilterQuality.high;

      // The template, filling the picture (centred, as previewed).
      if (template != null) {
        _cover(c, template, Offset.zero & stage, Alignment.center, paint);
      }

      // The photo in its ringed circle.
      c.drawOval(circle, Paint()..color = Colors.white);
      final inner = circle.deflate(ring);
      c.save();
      c.clipPath(Path()..addOval(inner));
      _cover(c, photo, inner, const Alignment(0, -0.3), paint);
      c.restore();

      paintLayers(c, layers, 1, stage);
      return await rec.endRecording().toImage(
        o.width.toInt(),
        o.height.toInt(),
      );
    } finally {
      template?.dispose();
      photo.dispose();
    }
  }

  /// Scales [c] so the 388×514 design fills [out] (centred, cropping the
  /// longer side).
  static void _toDesign(Canvas c, Size out, [Size stage = size]) {
    final s = math.max(out.width / stage.width, out.height / stage.height);
    c.translate(
      (out.width - stage.width * s) / 2,
      (out.height - stage.height * s) / 2,
    );
    c.scale(s);
  }

  /// Draws [layers] (in design units), each centred where it was placed,
  /// at animation time [t].
  static void paintLayers(
    Canvas c,
    List<TextLayer> layers,
    double t, [
    Size stage = size,
  ]) {
    for (final l in layers) {
      if (l.text.trim().isEmpty) continue;
      final p = LayerPainter(
        text: l.text.trim(),
        font: l.font,
        fill: l.paint,
        anim: l.anim,
        size: TextLayer.baseSize * l.scale,
        maxWidth: stage.width - 24,
      );
      c.save();
      c.translate(
        l.centre.dx - p.box.width / 2,
        l.centre.dy - p.box.height / 2,
      );
      p.paint(c, t);
      c.restore();
      p.dispose();
    }
  }

  /// The exported video's size and speed on a picture template (3:4);
  /// on a video template it keeps the clip's shape, 720 wide.
  static const videoSize = Size(720, 960);
  static const fps = 30;

  /// The export size for a clip of [clip]'s shape: 720 wide, the height
  /// in steps of 16 (what video encoders like).
  static Size videoSizeFor(Size clip) {
    if (clip.isEmpty) return videoSize;
    final h = (720 * clip.height / clip.width / 16).round() * 16;
    return Size(720, h.clamp(16, 2048).toDouble());
  }

  /// Two loops of the text animations (on a picture template).
  static int get videoFrames =>
      (TextAnim.cycle.inMilliseconds * 2 * fps / 1000).round();

  /// Writes an MP4 to [outPath], made and encoded on the phone (no AI, no
  /// internet): the user's photo and text [layers] (animating) on the
  /// [backgroundAsset] clip, as long as it and with its sound, or on the
  /// picture for two animation loops when there is no clip.
  static Future<void> video({
    required String templateAsset,
    String? backgroundAsset,
    required String photoPath,
    required List<TextLayer> layers,
    required String outPath,
    required void Function() check,
    void Function(double done)? progress,
  }) async {
    String? background;
    var n = videoFrames;
    var out = videoSize;
    var stage = size;
    if (backgroundAsset != null) {
      background = await _assetFile(backgroundAsset);
      final info = await MediaInfo.video(background, '$background.thumb.png');
      n = math.max(1, (info.ms * fps / 1000).floor());
      // The whole clip, in its own shape (nothing cropped).
      out = videoSizeFor(Size(info.width.toDouble(), info.height.toDouble()));
      stage = stageFor(out);
    }
    check();
    final base = await render(
      templateAsset: background == null ? templateAsset : null,
      photoPath: photoPath,
      layers: const [],
      out: out,
      stage: stage,
    );
    final w = out.width.toInt(), h = out.height.toInt();
    final cycle = TextAnim.cycle.inMilliseconds;
    await MediaInfo.encodeStart(outPath, w, h, fps, background: background);
    var ok = false;
    try {
      for (var f = 0; f < n; f++) {
        check();
        final ms = f * 1000 / fps;
        final rec = ui.PictureRecorder();
        final c = Canvas(rec);
        c.drawImage(base, Offset.zero, Paint());
        _toDesign(c, out, stage);
        paintLayers(c, layers, (ms % cycle) / cycle, stage);
        final frame = await rec.endRecording().toImage(w, h);
        final rgba = await frame.toByteData(format: ui.ImageByteFormat.rawRgba);
        frame.dispose();
        await MediaInfo.encodeFrame(rgba!.buffer.asUint8List());
        progress?.call((f + 1) / n);
      }
      await MediaInfo.encodeEnd();
      ok = true;
    } finally {
      base.dispose();
      if (!ok) await MediaInfo.encodeCancel();
    }
  }

  /// [asset] copied to a file the phone's video tools can read (once).
  static Future<String> _assetFile(String asset) async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/${asset.replaceAll('/', '_')}');
    if (!f.existsSync()) {
      final data = await rootBundle.load(asset);
      final tmp = File('${f.path}.part');
      await tmp.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
      await tmp.rename(f.path);
    }
    return f.path;
  }

  static void _cover(
    Canvas c,
    ui.Image img,
    Rect dst,
    Alignment align,
    Paint paint,
  ) {
    final src = Rect.fromLTWH(
      0,
      0,
      img.width.toDouble(),
      img.height.toDouble(),
    );
    final fit = applyBoxFit(BoxFit.cover, src.size, dst.size);
    c.drawImageRect(img, align.inscribe(fit.source, src), dst, paint);
  }
}

extension on Size {
  Size round() => Size(width.roundToDouble(), height.roundToDouble());
}
