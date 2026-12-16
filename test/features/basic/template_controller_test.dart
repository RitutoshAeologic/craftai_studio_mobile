import 'package:craftai_studio_mobile/features/basic/controllers/template_controller.dart';
import 'package:craftai_studio_mobile/features/basic/data/template_remote_datasource.dart';
import 'package:craftai_studio_mobile/features/basic/models/app_template_model.dart';
import 'package:craftai_studio_mobile/features/basic/views/basic_home_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _FakeTemplateDataSource extends TemplateRemoteDataSource {
  @override
  Future<List<BasicThemeCategory>> getCachedThemes() async => const [
    BasicThemeCategory(
      id: 't1',
      slug: 'ai-trending',
      name: 'AI Trending',
      sortOrder: 1,
    ),
    BasicThemeCategory(
      id: 't2',
      slug: 'prewedding',
      name: 'Prewedding',
      sortOrder: 2,
    ),
  ];

  @override
  Future<List<AppTemplateModel>> getCachedTemplates() async => const [];

  @override
  Future<List<BasicThemeCategory>> fetchBasicThemes({
    String? religion,
    String? lang,
  }) async =>
      getCachedThemes();

  @override
  Future<List<AppTemplateModel>> fetchTemplates({
    String mode = 'basic',
    String? categorySlug,
    String? religion,
    String? lang,
    String? searchQuery,
  }) async =>
      const [
        AppTemplateModel(
          id: 'tpl-1',
          slug: 'jai-hanuman',
          appMode: 'basic',
          categorySlug: 'ai-trending',
          title: 'Jai Hanuman',
          previewImageUrl: 'https://example.com/hanuman.webp',
          renderMode: 'local_compose',
          defaultOverlayText: 'Jai Shree Ram',
          creditCost: 0,
        ),
        AppTemplateModel(
          id: 'tpl-2',
          slug: 'pre-wedding-couple',
          appMode: 'basic',
          categorySlug: 'prewedding',
          title: 'Pre Wedding Couple',
          previewImageUrl: 'asset://assets/images/basic/card_prewedding.jpg',
          renderMode: 'ai_face_swap',
          maxPhotos: 2,
          creditCost: 20,
        ),
      ];
}

void main() {
  tearDown(Get.reset);

  group('Dynamic Template Catalog Tests', () {
    test('AppTemplateModel & BasicSuggestion map remote and asset URLs', () {
      const remote = AppTemplateModel(
        id: 'tpl-1',
        slug: 'jai-hanuman',
        appMode: 'basic',
        categorySlug: 'ai-trending',
        title: 'Jai Hanuman',
        previewImageUrl: 'https://cdn.example.com/hanuman.webp',
        previewVideoUrl: 'https://cdn.example.com/hanuman.mp4',
        renderMode: 'local_compose',
        defaultOverlayText: 'Jai Shree Ram',
        creditCost: 0,
      );

      final suggestion = BasicSuggestion.fromTemplateModel(remote);
      expect(suggestion.templateId, 'tpl-1');
      expect(suggestion.compose, isTrue);
      expect(suggestion.imagePath, 'https://cdn.example.com/hanuman.webp');
      expect(suggestion.videoPath, 'https://cdn.example.com/hanuman.mp4');
      expect(suggestion.overlay, 'Jai Shree Ram');
    });

    test('TemplateController filters by category slug and search query', () async {
      final ctrl = TemplateController(dataSource: _FakeTemplateDataSource());
      await ctrl.loadCatalog();

      expect(ctrl.themes.length, 2);
      expect(ctrl.templates.length, 2);
      expect(ctrl.filteredTemplates.length, 2);

      ctrl.selectedThemeSlug.value = 'prewedding';
      expect(ctrl.filteredTemplates.length, 1);
      expect(ctrl.filteredTemplates.first.slug, 'pre-wedding-couple');
      expect(ctrl.filteredTemplates.first.isCouple, isTrue);

      ctrl.selectedThemeSlug.value = 'ai-trending';
      ctrl.searchQuery.value = 'hanuman';
      expect(ctrl.filteredTemplates.length, 1);
      expect(ctrl.filteredTemplates.first.isLocalCompose, isTrue);
    });
  });
}
