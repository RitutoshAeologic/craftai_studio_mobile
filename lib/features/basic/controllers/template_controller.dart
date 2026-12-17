import 'package:get/get.dart';

import '../../onboarding/controllers/onboarding_controller.dart';
import '../../onboarding/models/onboarding_options.dart';
import '../data/template_remote_datasource.dart';
import '../models/app_template_model.dart';

/// Manages dynamic Basic Mode categories & templates with SWR caching (`SharedPreferences`)
/// and ETag/`304` background sync.
class TemplateController extends GetxController {
  final TemplateRemoteDataSource _dataSource;

  TemplateController({TemplateRemoteDataSource? dataSource})
      : _dataSource = dataSource ?? TemplateRemoteDataSource();

  final RxList<BasicThemeCategory> themes = <BasicThemeCategory>[].obs;
  final RxList<AppTemplateModel> templates = <AppTemplateModel>[].obs;
  final RxString selectedThemeSlug = 'ai-trending'.obs;
  final RxString searchQuery = ''.obs;
  final RxBool isLoading = false.obs;
  final RxnString activeReligion = RxnString();
  final RxnString activeLang = RxnString();

  @override
  void onInit() {
    super.onInit();
    if (Get.isRegistered<OnboardingController>()) {
      final ob = Get.find<OnboardingController>();
      final firstReligion = ob.religions
          .where((r) => r != AppReligion.all)
          .firstOrNull;
      if (firstReligion != null) activeReligion.value = firstReligion.name;
      activeLang.value = ob.language.value?.code;
    }
    loadCatalog();
  }

  Future<void> loadCatalog() async {
    // 1. Instant SWR hydration from local cache (0ms render)
    final cachedThemes = await _dataSource.getCachedThemes();
    if (cachedThemes.isNotEmpty && themes.isEmpty) {
      themes.assignAll(cachedThemes);
    }
    final cachedTemplates = await _dataSource.getCachedTemplates();
    if (cachedTemplates.isNotEmpty && templates.isEmpty) {
      templates.assignAll(cachedTemplates);
    }

    // 2. Background ETag/Supabase refresh
    await refreshCatalog();
  }

  Future<void> refreshCatalog() async {
    isLoading.value = true;
    try {
      final fetchedThemes = await _dataSource.fetchBasicThemes(
        religion: activeReligion.value,
        lang: activeLang.value,
      );
      if (fetchedThemes.isNotEmpty) {
        themes.assignAll(fetchedThemes);
      }

      final fetchedTemplates = await _dataSource.fetchTemplates(
        mode: 'basic',
        religion: activeReligion.value,
        lang: activeLang.value,
      );
      if (fetchedTemplates.isNotEmpty) {
        templates.assignAll(fetchedTemplates);
      }
    } finally {
      isLoading.value = false;
    }
  }

  List<AppTemplateModel> get filteredTemplates {
    final q = searchQuery.value.trim().toLowerCase();
    final slug = selectedThemeSlug.value;
    final selectedReligions = (activeReligion.value ?? '')
        .split(',')
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty && e != 'all')
        .toSet();

    final list = templates.where((t) {
      final matchesTheme = slug == 'ai-trending' || t.categorySlug == slug;
      final matchesSearch = q.isEmpty ||
          t.title.toLowerCase().contains(q) ||
          (t.tagline?.toLowerCase().contains(q) ?? false);
      if (!matchesTheme || !matchesSearch) return false;
      if (selectedReligions.isEmpty) return true;
      final tags = t.religionTags.map((e) => e.toLowerCase()).toSet();
      return tags.contains('all') || tags.intersection(selectedReligions).isNotEmpty;
    }).toList();

    if (selectedReligions.isNotEmpty) {
      list.sort((a, b) {
        final aExact = a.religionTags
            .map((e) => e.toLowerCase())
            .any(selectedReligions.contains);
        final bExact = b.religionTags
            .map((e) => e.toLowerCase())
            .any(selectedReligions.contains);
        if (aExact == bExact) return 0;
        return aExact ? -1 : 1;
      });
    }
    return list;
  }
}
