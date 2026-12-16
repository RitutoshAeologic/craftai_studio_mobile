/// A selectable variation inside a dynamic template (e.g. style/age/look).
class AppTemplateChoice {
  const AppTemplateChoice({
    required this.id,
    required this.label,
    this.thumbUrl,
  });

  final String id;
  final String label;
  final String? thumbUrl;

  factory AppTemplateChoice.fromJson(Map<String, dynamic> json) {
    return AppTemplateChoice(
      id: (json['id'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      thumbUrl: json['thumb_url'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    if (thumbUrl != null) 'thumb_url': thumbUrl,
  };
}

/// Dynamic category / theme style for Basic Mode (`categories` where `app_mode = 'basic'`).
class BasicThemeCategory {
  const BasicThemeCategory({
    required this.id,
    required this.slug,
    required this.name,
    this.coverImageUrl,
    this.sortOrder = 0,
    this.religionTags = const ['all'],
  });

  final String id;
  final String slug;
  final String name;
  final String? coverImageUrl;
  final int sortOrder;
  final List<String> religionTags;

  factory BasicThemeCategory.fromJson(Map<String, dynamic> json) {
    return BasicThemeCategory(
      id: (json['id'] ?? '').toString(),
      slug: (json['slug'] ?? 'ai-trending').toString(),
      name: (json['name'] ?? '').toString(),
      coverImageUrl: json['cover_image_url'] as String?,
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      religionTags: (json['religion_tags'] as List?)
              ?.map((e) => e.toString().toLowerCase())
              .toList() ??
          const ['all'],
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'slug': slug,
    'name': name,
    if (coverImageUrl != null) 'cover_image_url': coverImageUrl,
    'sort_order': sortOrder,
    'religion_tags': religionTags,
  };
}

/// Server-driven template item from `GET /api/v1/templates` / `v_public_templates`.
/// Never contains secret `scene_prompt`.
class AppTemplateModel {
  const AppTemplateModel({
    required this.id,
    required this.slug,
    required this.appMode,
    required this.categorySlug,
    required this.title,
    required this.previewImageUrl,
    this.tagline,
    this.ctaLabel = 'Create',
    this.previewVideoUrl,
    this.referenceImageUrl,
    this.samplePeopleUrls = const [],
    this.renderMode = 'ai_generate',
    this.defaultOverlayText,
    this.maxPhotos = 1,
    this.faceLock = false,
    this.creditCost = 20,
    this.choices = const [],
    this.religionTags = const ['all'],
    this.languageCodes = const ['all'],
    this.isTrending = false,
    this.sortOrder = 0,
    this.updatedAt,
  });

  final String id;
  final String slug;
  final String appMode;
  final String categorySlug;
  final String title;
  final String? tagline;
  final String ctaLabel;
  final String previewImageUrl;
  final String? previewVideoUrl;
  final String? referenceImageUrl;
  final List<String> samplePeopleUrls;

  /// `'local_compose'`, `'ai_face_swap'`, `'ai_generate'`, or `'retro_print'`.
  final String renderMode;
  final String? defaultOverlayText;
  final int maxPhotos;
  final bool faceLock;
  final double creditCost;
  final List<AppTemplateChoice> choices;
  final List<String> religionTags;
  final List<String> languageCodes;
  final bool isTrending;
  final int sortOrder;
  final String? updatedAt;

  bool get isLocalCompose => renderMode == 'local_compose';
  bool get isCouple => maxPhotos >= 2;

  /// Strips optional `asset://` scheme for bundled fallback images/videos.
  static String stripAssetScheme(String raw) =>
      raw.startsWith('asset://') ? raw.substring(8) : raw;

  bool get isBundledImage => previewImageUrl.startsWith('asset://');

  factory AppTemplateModel.fromJson(Map<String, dynamic> json) {
    final rawChoices = json['choices'];
    return AppTemplateModel(
      id: (json['id'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      appMode: (json['app_mode'] ?? 'basic').toString(),
      categorySlug: (json['category_slug'] ?? 'ai-trending').toString(),
      title: (json['title'] ?? '').toString(),
      tagline: json['tagline'] as String?,
      ctaLabel: (json['cta_label'] ?? 'Create').toString(),
      previewImageUrl: (json['preview_image_url'] ?? '').toString(),
      previewVideoUrl: json['preview_video_url'] as String?,
      referenceImageUrl: json['reference_image_url'] as String?,
      samplePeopleUrls: (json['sample_people_urls'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      renderMode: (json['render_mode'] ?? 'ai_generate').toString(),
      defaultOverlayText: json['default_overlay_text'] as String?,
      maxPhotos: (json['max_photos'] as num?)?.toInt() ?? 1,
      faceLock: json['face_lock'] as bool? ?? false,
      creditCost: (json['credit_cost'] as num?)?.toDouble() ?? 20.0,
      choices: rawChoices is List
          ? rawChoices
              .whereType<Map>()
              .map(
                (c) => AppTemplateChoice.fromJson(
                  Map<String, dynamic>.from(c),
                ),
              )
              .toList()
          : const [],
      religionTags: (json['religion_tags'] as List?)
              ?.map((e) => e.toString().toLowerCase())
              .toList() ??
          const ['all'],
      languageCodes: (json['language_codes'] as List?)
              ?.map((e) => e.toString().toLowerCase())
              .toList() ??
          const ['all'],
      isTrending: json['is_trending'] as bool? ?? false,
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      updatedAt: json['updated_at']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'slug': slug,
    'app_mode': appMode,
    'category_slug': categorySlug,
    'title': title,
    if (tagline != null) 'tagline': tagline,
    'cta_label': ctaLabel,
    'preview_image_url': previewImageUrl,
    if (previewVideoUrl != null) 'preview_video_url': previewVideoUrl,
    if (referenceImageUrl != null) 'reference_image_url': referenceImageUrl,
    'sample_people_urls': samplePeopleUrls,
    'render_mode': renderMode,
    if (defaultOverlayText != null) 'default_overlay_text': defaultOverlayText,
    'max_photos': maxPhotos,
    'face_lock': faceLock,
    'credit_cost': creditCost,
    'choices': choices.map((c) => c.toJson()).toList(),
    'religion_tags': religionTags,
    'language_codes': languageCodes,
    'is_trending': isTrending,
    'sort_order': sortOrder,
    if (updatedAt != null) 'updated_at': updatedAt,
  };
}
