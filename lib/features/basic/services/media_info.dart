import 'package:flutter/services.dart';

/// Native helpers for generated videos (MainActivity.kt on Android,
/// AppDelegate.swift on iPhone).
abstract final class MediaInfo {
  static const _channel = MethodChannel('craft_ai/media');

  /// Writes [path]'s first frame as a PNG (long side ≤ [maxSide]) to
  /// [thumbPath] and returns the video's size and length.
  static Future<({int width, int height, int ms})> video(
    String path,
    String thumbPath, {
    int maxSide = 512,
  }) async {
    final r = await _channel.invokeMapMethod<String, Object?>('videoInfo', {
      'path': path,
      'thumb': thumbPath,
      'maxSide': maxSide,
    });
    return (
      width: (r?['width'] as int?) ?? 0,
      height: (r?['height'] as int?) ?? 0,
      ms: (r?['durationMs'] as num?)?.toInt() ?? 0,
    );
  }

  /// Starts an H.264 MP4 at [path] (frames added with [encodeFrame]).
  ///
  /// With a [background] video, each frame is laid over the clip's frame at
  /// that time (cropped to fill), and the clip's sound is kept.
  static Future<void> encodeStart(
    String path,
    int width,
    int height,
    int fps, {
    String? background,
  }) => _channel.invokeMethod('encodeStart', {
    'path': path,
    'width': width,
    'height': height,
    'fps': fps,
    'background': background,
  });

  /// Adds one RGBA frame (width × height × 4 bytes).
  static Future<void> encodeFrame(Uint8List rgba) =>
      _channel.invokeMethod('encodeFrame', rgba);

  /// Finishes the MP4.
  static Future<void> encodeEnd() => _channel.invokeMethod('encodeEnd');

  /// Stops an unfinished MP4 and deletes it.
  static Future<void> encodeCancel() async {
    try {
      await _channel.invokeMethod('encodeCancel');
    } on Object {
      // Nothing to stop.
    }
  }
}
