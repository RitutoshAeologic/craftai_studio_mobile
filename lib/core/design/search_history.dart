import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// The user's last [limit] searches, newest first, kept on the phone in
/// `search_history.json`.
///
/// Only searches actually run are added ([add], from the Search page's
/// search key or a picked entry) — never what was merely typed.
class SearchHistory extends ChangeNotifier {
  SearchHistory._();
  static final instance = SearchHistory._();

  static const limit = 4;

  final List<String> _queries = [];
  Future<void>? _loading;

  /// Newest first, at most [limit].
  List<String> get queries => List.unmodifiable(_queries);

  Future<File> _file() async => File(
    '${(await getApplicationDocumentsDirectory()).path}/search_history.json',
  );

  Future<void> load() => _loading ??= () async {
    try {
      final f = await _file();
      if (f.existsSync()) {
        final stored = (jsonDecode(await f.readAsString()) as List)
            .cast<String>();
        // Searches run before the file was read stay in front.
        for (final q in stored) {
          if (!_contains(q)) _queries.add(q);
        }
        _trim();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Search history unreadable: $e');
    }
  }();

  /// Records a search that was run: it moves to the front (once, whatever
  /// its letter case), and the oldest beyond [limit] drops off. The list
  /// updates at once; the file is written behind it.
  void add(String query) {
    final q = query.trim();
    if (q.isEmpty) return;
    _queries
      ..removeWhere((e) => e.toLowerCase() == q.toLowerCase())
      ..insert(0, q);
    _trim();
    notifyListeners();
    _write();
  }

  /// The searches matching what is being typed, newest first; none for an
  /// empty field. Each typed word must start a word of the search.
  List<String> matching(String typed) {
    final t = typed.trim().toLowerCase();
    if (t.isEmpty) return const [];
    final parts = t.split(RegExp(r'\s+'));
    return [
      for (final q in _queries)
        if (_matches(q.toLowerCase(), t, parts)) q,
    ];
  }

  static bool _matches(String q, String t, List<String> parts) {
    if (q.contains(t)) return true;
    final words = q.split(RegExp(r'\s+'));
    return parts.every((p) => words.any((w) => w.startsWith(p)));
  }

  bool _contains(String q) =>
      _queries.any((e) => e.toLowerCase() == q.toLowerCase());

  void _trim() {
    if (_queries.length > limit) _queries.removeRange(limit, _queries.length);
  }

  Future<void> _write() async {
    try {
      await load();
      final f = await _file();
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(_queries), flush: true);
      await tmp.rename(f.path);
    } catch (e) {
      debugPrint('Search history not written: $e');
    }
  }

  /// Empties the list in memory (tests).
  @visibleForTesting
  void resetForTest() {
    _queries.clear();
    _loading = Future.value();
    notifyListeners();
  }
}
