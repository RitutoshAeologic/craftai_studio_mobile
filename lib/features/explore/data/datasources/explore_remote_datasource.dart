import 'package:dio/dio.dart';
import 'package:craftai_studio_mobile/core/network/api_client.dart';
import 'package:craftai_studio_mobile/core/services/i_supabase_service.dart';
import 'package:craftai_studio_mobile/core/services/supabase_service.dart';
import 'package:craftai_studio_mobile/core/utils/app_logger.dart';
import 'package:craftai_studio_mobile/core/utils/async_worker.dart';
import 'package:craftai_studio_mobile/data/models/explore_card_model.dart';

/// Remote data source responsible for all network and database operations
/// related to the Explore Discovery feed.
class ExploreRemoteDataSource {
  final ISupabaseService _supabase;
  final IApiClient _apiClient;

  ExploreRemoteDataSource({
    ISupabaseService? supabase,
    IApiClient? apiClient,
  })  : _supabase = supabase ?? SupabaseService.instance,
        _apiClient = apiClient ?? ApiClient.instance;

  static const String _exploreSelectColumns =
      'id,author_name,author_handle,author_avatar,title,preview_url,preview_image_url,image_url,category,masked_summary,masked_prompt_summary,base_remix_fee,remix_fee,author_royalty_cut,creator_royalty_cut,total_remixes,remixes_count,likes_count,downloads_count,trending_score,model_used,model,tool_applied,aspect_ratio,dimensions,seed,prompt,negative_prompt,tags,is_trending,created_at';

  /// Fetches a paginated slice of community creations from Supabase `explore_prompts`
  /// with server-side filtering and background isolate deserialization.
  Future<List<ExploreCardModel>> fetchExploreCards({
    required int page,
    required int pageSize,
    String? category,
    String? model,
    Set<String>? aspectRatios,
    String? searchQuery,
  }) async {
    final from = page * pageSize;
    final to = from + pageSize - 1;

    var query = _supabase.from('explore_prompts').select(_exploreSelectColumns);

    // Server-side filter matching (case-insensitive)
    if (category != null && category.isNotEmpty && category.toLowerCase() != 'all') {
      query = query.ilike('category', '%${category.trim()}%');
    }
    if (model != null && model.isNotEmpty && model != 'All Models') {
      final m = model.trim().toLowerCase();
      final pattern = m.contains('nano') || m.contains('gemini')
          ? 'gemini'
          : m.contains('flux')
              ? 'flux'
              : m.contains('gpt') || m.contains('chatgpt')
                  ? 'gpt'
                  : m.contains('z-image') || m.contains('zimage')
                      ? 'z'
                      : m.contains('sdxl') || m.contains('local')
                          ? 'sdxl'
                          : m.replaceAll(RegExp(r'[^a-z0-9_]'), '');
      if (pattern.isNotEmpty) {
        query = query.or('model_used.ilike.%$pattern%,model.ilike.%$pattern%');
      }
    }
    if (aspectRatios != null &&
        aspectRatios.isNotEmpty &&
        !aspectRatios.contains('All')) {
      query = query.inFilter('aspect_ratio', aspectRatios.toList());
    }
    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final safe = searchQuery.trim().replaceAll(RegExp(r'[,()]'), ' ');
      query = query.or(
        'title.ilike.%$safe%,category.ilike.%$safe%,masked_summary.ilike.%$safe%,masked_prompt_summary.ilike.%$safe%,prompt.ilike.%$safe%,author_name.ilike.%$safe%',
      );
    }

    final res = await query
        .order('created_at', ascending: false)
        .range(from, to);

    final rows = (res as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    final uid = _supabase.currentUser?.id;
    if (uid != null && rows.isNotEmpty) {
      try {
        final ids = rows
            .map((r) => r['id']?.toString() ?? '')
            .where((id) => id.isNotEmpty)
            .toList();
        if (ids.isNotEmpty) {
          final likedRows = await _supabase
              .from('prompt_likes')
              .select('prompt_id')
              .eq('user_id', uid)
              .inFilter('prompt_id', ids);
          final likedIds = (likedRows as List)
              .map((r) => r['prompt_id']?.toString() ?? '')
              .where((id) => id.isNotEmpty)
              .toSet();
          for (final row in rows) {
            final id = row['id']?.toString() ?? '';
            if (likedIds.contains(id)) {
              row['is_liked'] = true;
            }
          }
        }
      } catch (e) {
        AppLogger.d('Per-user prompt_likes hydration skipped: $e', tag: 'EXPLORE_DS');
      }
    }

    return await AsyncWorker.parseList(
      rows,
      (json) => ExploreCardModel.fromJson(json),
    );
  }

  /// Fetches vector-similar community creations via backend pgvector endpoint
  Future<List<ExploreCardModel>> fetchSimilarCreations(String cardId) async {
    try {
      final res = await _apiClient.get(
        '/explore/similar/$cardId',
        options: Options(
          connectTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 4),
        ),
      );

      if (res.statusCode == 200 && res.data is List) {
        return await AsyncWorker.parseList(
          res.data as List,
          (item) => ExploreCardModel.fromJson(item),
        );
      }
    } catch (e) {
      AppLogger.d('Backend similar creations API skipped or offline: $e', tag: 'EXPLORE_DS');
    }
    return <ExploreCardModel>[];
  }

  /// Toggles like counter in Supabase via atomic RPC or safe increment fallback
  Future<bool> toggleLike(String cardId, bool isLiked) async {
    try {
      await _supabase.rpc('toggle_prompt_like', params: {
        'prompt_id': cardId,
        'is_liked': isLiked,
      });
      return true;
    } catch (_) {
      // Fallback: safely read current count and increment/decrement without hardcoding 1/0
      try {
        final row = await _supabase.from('explore_prompts').select('likes_count').eq('id', cardId).maybeSingle();
        if (row != null) {
          final current = (row['likes_count'] as num?)?.toInt() ?? 0;
          final updated = (current + (isLiked ? 1 : -1)).clamp(0, 999999);
          await _supabase.from('explore_prompts').update({'likes_count': updated}).eq('id', cardId);
          return true;
        }
      } catch (e) {
        AppLogger.d('Cloud like sync fallback skipped: $e', tag: 'EXPLORE_DS');
      }
      return false;
    }
  }

  /// Increments download counter in Supabase via atomic RPC or safe increment fallback.
  Future<bool> trackDownload(String cardId) async {
    try {
      await _supabase.rpc('increment_prompt_download', params: {
        'prompt_id': cardId,
      });
      return true;
    } catch (_) {
      try {
        final row = await _supabase
            .from('explore_prompts')
            .select('downloads_count')
            .eq('id', cardId)
            .maybeSingle();
        if (row != null) {
          final current = (row['downloads_count'] as num?)?.toInt() ?? 0;
          await _supabase
              .from('explore_prompts')
              .update({'downloads_count': current + 1})
              .eq('id', cardId);
          return true;
        }
      } catch (e) {
        AppLogger.d('Cloud download sync fallback skipped: $e', tag: 'EXPLORE_DS');
      }
      return false;
    }
  }
}
