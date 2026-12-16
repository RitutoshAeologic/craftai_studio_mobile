import 'dart:convert';
import 'dart:io';

import 'package:craftai_studio_mobile/core/network/api_client.dart';
import 'package:craftai_studio_mobile/core/services/i_supabase_service.dart';
import 'package:craftai_studio_mobile/core/services/supabase_service.dart';
import 'package:craftai_studio_mobile/core/utils/app_logger.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_template_model.dart';

/// Fetches Basic/Pro dynamic templates & categories with ETag (`304 Not Modified`),
/// `SharedPreferences` SWR cache, Supabase `v_public_templates` fallback, and
/// immutable local media file caching for `BasicCompose`.
class TemplateRemoteDataSource {
  final IApiClient _apiClient;
  final ISupabaseService _supabase;

  TemplateRemoteDataSource({
    IApiClient? apiClient,
    ISupabaseService? supabase,
  })  : _apiClient = apiClient ?? ApiClient.instance,
        _supabase = supabase ?? SupabaseService.instance;

  static const _kTemplatesCacheKey = 'craftai_basic_templates_v1';
  static const _kTemplatesEtagKey = 'craftai_basic_templates_etag_v1';
  static const _kThemesCacheKey = 'craftai_basic_themes_v1';
  static const _kThemesEtagKey = 'craftai_basic_themes_etag_v1';

  static const String _publicTemplateColumns =
      'id,slug,app_mode,category_id,category_slug,title,tagline,cta_label,'
      'preview_image_url,preview_video_url,reference_image_url,sample_people_urls,'
      'render_mode,default_overlay_text,max_photos,face_lock,credit_cost,choices,'
      'religion_tags,language_codes,is_trending,sort_order,min_app_version,updated_at';

  static const String _categoryColumns =
      'id,slug,name,cover_image_url,sort_order,app_mode,religion_tags';

  Future<List<BasicThemeCategory>> getCachedThemes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kThemesCacheKey);
      if (raw == null || raw.isEmpty) return const [];
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map>()
          .map((e) => BasicThemeCategory.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<AppTemplateModel>> getCachedTemplates() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kTemplatesCacheKey);
      if (raw == null || raw.isEmpty) return const [];
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map>()
          .map((e) => AppTemplateModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Fetches Basic Mode theme categories via Backend (ETag) with Supabase fallback.
  Future<List<BasicThemeCategory>> fetchBasicThemes({
    String? religion,
    String? lang,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final savedEtag = prefs.getString(_kThemesEtagKey);
    try {
      final res = await _apiClient.get(
        '/categories',
        queryParameters: {
          'mode': 'basic',
          if (religion != null && religion.isNotEmpty) 'religion': religion,
          if (lang != null && lang.isNotEmpty) 'lang': lang,
        },
        options: Options(
          headers: {
            if (savedEtag != null && savedEtag.isNotEmpty)
              'If-None-Match': savedEtag,
          },
          validateStatus: (s) => s != null && ((s >= 200 && s < 300) || s == 304),
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 6),
        ),
      );

      if (res.statusCode == 304) {
        return await getCachedThemes();
      }
      final data = res.data;
      if (data is Map && data['categories'] is List) {
        final items = (data['categories'] as List)
            .whereType<Map>()
            .map(
              (e) => BasicThemeCategory.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
        await prefs.setString(
          _kThemesCacheKey,
          jsonEncode(items.map((e) => e.toJson()).toList()),
        );
        final etag = res.headers.value('etag');
        if (etag != null && etag.isNotEmpty) {
          await prefs.setString(_kThemesEtagKey, etag);
        }
        return items;
      }
    } catch (e) {
      AppLogger.d('Backend basic themes fallback to Supabase: $e', tag: 'TEMPLATE_DS');
    }

    // Direct Supabase fallback
    try {
      final rows = await _supabase
          .from('categories')
          .select(_categoryColumns)
          .eq('is_active', true)
          .inFilter('app_mode', ['basic', 'both'])
          .order('sort_order', ascending: true);
      final items = (rows as List)
          .whereType<Map>()
          .map((e) => BasicThemeCategory.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      if (items.isNotEmpty) {
        await prefs.setString(
          _kThemesCacheKey,
          jsonEncode(items.map((e) => e.toJson()).toList()),
        );
      }
      return items;
    } catch (e) {
      AppLogger.d('Supabase basic themes skipped: $e', tag: 'TEMPLATE_DS');
    }
    return getCachedThemes();
  }

  /// Fetches dynamic templates via Backend (`ETag`/`304`) with `v_public_templates` fallback.
  Future<List<AppTemplateModel>> fetchTemplates({
    String mode = 'basic',
    String? categorySlug,
    String? religion,
    String? lang,
    String? searchQuery,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final canUseCache =
        (categorySlug == null || categorySlug == 'ai-trending') &&
        (religion == null || religion == 'all') &&
        (searchQuery == null || searchQuery.trim().isEmpty);
    final savedEtag = canUseCache ? prefs.getString(_kTemplatesEtagKey) : null;

    try {
      final res = await _apiClient.get(
        '/templates',
        queryParameters: {
          'mode': mode,
          if (categorySlug != null && categorySlug.isNotEmpty)
            'category': categorySlug,
          if (religion != null && religion.isNotEmpty) 'religion': religion,
          if (lang != null && lang.isNotEmpty) 'lang': lang,
          if (searchQuery != null && searchQuery.trim().isNotEmpty)
            'q': searchQuery.trim(),
          'limit': 50,
        },
        options: Options(
          headers: {
            if (savedEtag != null && savedEtag.isNotEmpty)
              'If-None-Match': savedEtag,
          },
          validateStatus: (s) => s != null && ((s >= 200 && s < 300) || s == 304),
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 6),
        ),
      );

      if (res.statusCode == 304 && canUseCache) {
        return await getCachedTemplates();
      }
      final data = res.data;
      if (data is Map && data['templates'] is List) {
        final items = (data['templates'] as List)
            .whereType<Map>()
            .map(
              (e) => AppTemplateModel.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
        if (canUseCache) {
          await prefs.setString(
            _kTemplatesCacheKey,
            jsonEncode(items.map((e) => e.toJson()).toList()),
          );
          final etag = res.headers.value('etag');
          if (etag != null && etag.isNotEmpty) {
            await prefs.setString(_kTemplatesEtagKey, etag);
          }
        }
        return items;
      }
    } catch (e) {
      AppLogger.d('Backend templates fallback to Supabase view: $e', tag: 'TEMPLATE_DS');
    }

    // Direct Supabase v_public_templates fallback (DRM-safe view)
    try {
      var query = _supabase
          .from('v_public_templates')
          .select(_publicTemplateColumns)
          .eq('app_mode', mode);
      if (categorySlug != null &&
          categorySlug.isNotEmpty &&
          categorySlug != 'ai-trending') {
        query = query.eq('category_slug', categorySlug);
      }
      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        query = query.ilike('title', '%${searchQuery.trim()}%');
      }
      final rows = await query.order('sort_order', ascending: true).limit(50);
      final items = (rows as List)
          .whereType<Map>()
          .map((e) => AppTemplateModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      if (canUseCache && items.isNotEmpty) {
        await prefs.setString(
          _kTemplatesCacheKey,
          jsonEncode(items.map((e) => e.toJson()).toList()),
        );
      }
      return items;
    } catch (e) {
      AppLogger.d('Supabase v_public_templates skipped: $e', tag: 'TEMPLATE_DS');
    }

    return canUseCache ? getCachedTemplates() : const [];
  }

  /// Caches a remote `https://` template media file locally by stable hash
  /// so `BasicCompose` incurs zero repeat egress across edits.
  Future<String> resolveCachedMediaFile(String url) async {
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      return AppTemplateModel.stripAssetScheme(url);
    }
    final dir = await getApplicationSupportDirectory();
    final cacheDir = Directory('${dir.path}/template_cache');
    if (!cacheDir.existsSync()) {
      cacheDir.createSync(recursive: true);
    }
    final ext = url.toLowerCase().contains('.mp4')
        ? 'mp4'
        : (url.toLowerCase().contains('.webp') ? 'webp' : 'jpg');
    final fileName = '${url.hashCode.toUnsigned(32)}.$ext';
    final target = File('${cacheDir.path}/$fileName');
    if (target.existsSync() && target.lengthSync() > 0) {
      return target.path;
    }
    await Dio().download(url, target.path);
    return target.path;
  }
}
