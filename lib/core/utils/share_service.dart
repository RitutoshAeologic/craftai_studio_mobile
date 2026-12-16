import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Where a creation is shared to.
enum ShareTarget { whatsapp, instagram, facebook, more }

/// What happened when sharing.
enum ShareOutcome { opened, notInstalled, noPermission }

/// Hands a picture or video to another app via the native `craft_ai/share`
/// channel (`ShareHelper.kt` on Android, `CraftShare` on iOS).
abstract final class ShareService {
  static const _channel = MethodChannel('craft_ai/share');

  static Future<ShareOutcome> share(
    String pathOrUrl, {
    required bool video,
    required ShareTarget target,
  }) async {
    var localPath = pathOrUrl;
    if (pathOrUrl.startsWith('http://') || pathOrUrl.startsWith('https://')) {
      final dir = await getTemporaryDirectory();
      final ext = video
          ? 'mp4'
          : (pathOrUrl.toLowerCase().contains('.png') ? 'png' : 'jpg');
      final tmp = File(
        '${dir.path}/share_${DateTime.now().millisecondsSinceEpoch}.$ext',
      );
      await Dio().download(pathOrUrl, tmp.path);
      localPath = tmp.path;
    }

    final result = await _channel.invokeMethod<String>('share', {
      'path': localPath,
      'mime': video
          ? 'video/mp4'
          : (localPath.toLowerCase().endsWith('.png')
              ? 'image/png'
              : 'image/jpeg'),
      'target': target == ShareTarget.more ? null : target.name,
    });
    return switch (result) {
      'missing' => ShareOutcome.notInstalled,
      'denied' => ShareOutcome.noPermission,
      _ => ShareOutcome.opened,
    };
  }
}
