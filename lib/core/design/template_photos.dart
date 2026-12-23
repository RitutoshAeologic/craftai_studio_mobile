import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Photos the user picked for templates, newest first, so they can be
/// chosen again without opening the gallery. Copies are kept in the app's
/// own folder (picker files are temporary); only the latest [keep] stay.
class TemplatePhotos extends ChangeNotifier {
  TemplatePhotos._();
  static final instance = TemplatePhotos._();

  static const keep = 8;
  static int _seq = 0;

  List<String> _paths = [];
  Future<void>? _loading;

  List<String> get paths => List.unmodifiable(_paths);

  Future<Directory> _dir() async {
    final d = Directory(
      '${(await getApplicationDocumentsDirectory()).path}/template_photos',
    );
    if (!d.existsSync()) await d.create(recursive: true);
    return d;
  }

  Future<void> load() => _loading ??= () async {
    try {
      final files = (await _dir()).listSync().whereType<File>().toList()
        ..sort((a, b) => b.path.compareTo(a.path));
      _paths = [for (final f in files) f.path];
      notifyListeners();
    } catch (e) {
      debugPrint('Template photos unreadable: $e');
    }
  }();

  /// Keeps a copy of [source]; returns the copy's path (or [source] if it
  /// couldn't be copied).
  Future<String> add(String source) async {
    try {
      await load();
      final d = await _dir();
      final ext = source.contains('.') ? source.split('.').last : 'jpg';
      final copy = await File(
        source,
      ).copy('${d.path}/${DateTime.now().millisecondsSinceEpoch}_${_seq++}.$ext');
      _paths = [copy.path, ..._paths];
      for (final old in _paths.skip(keep)) {
        try {
          File(old).deleteSync();
        } catch (_) {}
      }
      _paths = _paths.take(keep).toList();
      notifyListeners();
      return copy.path;
    } catch (e) {
      debugPrint('Template photo not kept: $e');
      return source;
    }
  }
}
