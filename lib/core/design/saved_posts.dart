import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'designer_catalog.dart';

/// Home posts the user saved to their Library, newest first, kept on the
/// phone in `saved_posts.json`.
///
/// A post can appear on more than one feed card; saving is per post (by
/// its image), so every card of a saved post shows as saved.
class SavedPosts extends ChangeNotifier {
  SavedPosts._();
  static final instance = SavedPosts._();

  /// Card ids, newest first; one per post.
  final List<String> _ids = [];
  Future<void>? _loading;

  static final Map<String, FeedItem> _cards = {
    for (final c in [...feedLeft, ...feedRight]) c.id: c,
  };

  /// The saved posts' cards, newest first.
  List<FeedItem> get items => [
    for (final id in _ids)
      if (_cards[id] != null) _cards[id]!,
  ];

  bool isSaved(FeedItem item) =>
      _ids.any((id) => _cards[id]?.post.image == item.post.image);

  Future<File> _file() async => File(
    '${(await getApplicationDocumentsDirectory()).path}/saved_posts.json',
  );

  Future<void> load() => _loading ??= () async {
    try {
      final f = await _file();
      if (f.existsSync()) {
        final stored = (jsonDecode(await f.readAsString()) as List)
            .cast<String>()
            .where(_cards.containsKey);
        // Anything toggled before the file was read stays in front.
        for (final id in stored) {
          if (!_ids.contains(id)) _ids.add(id);
        }
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Saved posts unreadable: $e');
    }
  }();

  /// Saves [item]'s post, or removes it if already saved; the screen
  /// updates at once and the file is written behind it. Returns whether
  /// it is saved now.
  bool toggle(FeedItem item) {
    final was = isSaved(item);
    if (was) {
      _ids.removeWhere((id) => _cards[id]?.post.image == item.post.image);
    } else {
      _ids.insert(0, item.id);
    }
    notifyListeners();
    _write();
    return !was;
  }

  Future<void> _write() async {
    try {
      await load();
      final f = await _file();
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(_ids), flush: true);
      await tmp.rename(f.path);
    } catch (e) {
      debugPrint('Saved posts not written: $e');
    }
  }
}
