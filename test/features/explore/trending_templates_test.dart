import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:craftai_studio_mobile/data/models/explore_card_model.dart';
import 'package:craftai_studio_mobile/features/explore/controllers/explore_controller.dart';
import 'package:craftai_studio_mobile/features/explore/data/repositories/category_repository.dart';
import 'package:craftai_studio_mobile/features/explore/domain/models/category_model.dart';
import 'package:craftai_studio_mobile/features/explore/domain/repositories/i_explore_repository.dart';
import 'package:craftai_studio_mobile/features/explore/views/trending_templates_view.dart';
import 'package:craftai_studio_mobile/features/studio/presentation/controllers/studio_controller.dart';
import 'package:craftai_studio_mobile/features/shell/controllers/shell_controller.dart';
import '../../mocks/fake_studio_repository.dart';

class _FakeExploreRepository implements IExploreRepository {
  int fetchCalls = 0;
  Completer<List<ExploreCardModel>>? pendingCompleter;

  static final List<ExploreCardModel> _cards = [
    ExploreCardModel(
      id: '10000000-0000-4000-8000-000000000001',
      authorName: 'Kaito Vance',
      authorHandle: '@kaitovance',
      authorAvatar: 'https://images.unsplash.com/avatar.jpg',
      title: 'Cyberpunk Neo-Tokyo Rain',
      previewUrl: '',
      category: 'Cyberpunk',
      modelUsed: 'FLUX.1 Schnell',
      aspectRatio: '9:16',
      fullPrompt: 'Cinematic portrait of cyberpunk character in rain',
      maskedSummary: 'Cyber Ronin • Wet Neon Street',
      remixFee: 4.0,
      creatorRoyaltyCut: 1.6,
      remixCount: 485,
      likeCount: 1240,
      isTrending: true,
    ),
  ];

  @override
  Future<List<ExploreCardModel>> getExploreCards({
    required int page,
    required int pageSize,
    String? category,
    String? model,
    Set<String>? aspectRatios,
    String? searchQuery,
  }) {
    fetchCalls++;
    if (pendingCompleter != null && !pendingCompleter!.isCompleted) {
      return pendingCompleter!.future;
    }
    return Future.value(_cards);
  }

  @override
  Future<List<ExploreCardModel>> getSimilarCreations(String cardId) async => const [];

  @override
  Future<bool> toggleLike(String cardId, bool isLiked) async => isLiked;

  @override
  Future<bool> trackDownload(String cardId) async => true;
}

class _FakeCategoryRepository implements ICategoryRepository {
  @override
  List<CategoryModel> getCachedCategories() => CategoryRepository.defaultCategories;

  @override
  Future<List<CategoryModel>> getCategories({bool forceRefresh = false}) async =>
      CategoryRepository.defaultCategories;

  @override
  String getCanonicalCategory(String? rawCategory) => rawCategory ?? 'All';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late StudioController studioController;
  late ShellController shellController;

  setUp(() {
    Get.reset();
    shellController = Get.put(ShellController());
    shellController.userCredits.value = 50.0;
    studioController = Get.put(StudioController(repository: FakeStudioRepository()));
  });

  tearDown(() {
    Get.reset();
  });

  group('Trending Templates Photo Remix Tests', () {
    test('startTemplateRemixGeneration correctly applies subject lock and attributes royalty', () async {
      final template = ExploreCardModel(
        id: '10000000-0000-4000-8000-000000000001',
        authorName: 'Kaito Vance',
        authorHandle: '@kaitovance',
        authorAvatar: 'https://images.unsplash.com/avatar.jpg',
        title: 'Cyberpunk Neo-Tokyo Rain',
        previewUrl: 'https://images.unsplash.com/cyberpunk.jpg',
        category: 'Cyberpunk',
        modelUsed: 'FLUX.1 Schnell',
        aspectRatio: '9:16',
        fullPrompt: 'Cinematic portrait of cyberpunk character in rain',
        maskedSummary: 'Cyber Ronin • Wet Neon Street',
        remixFee: 4.0,
        creatorRoyaltyCut: 1.6,
        remixCount: 485,
        likeCount: 1240,
        isTrending: true,
      );

      final tempPhoto = File('/tmp/test_user_photo.jpg');

      await studioController.startTemplateRemixGeneration(
        template: template,
        userPhoto: tempPhoto,
      );

      // 1. Check tab switch to Studio
      expect(shellController.currentIndex.value, 1);

      // 2. Check provenance attribution
      expect(studioController.remixedFromPromptId.value, template.id);

      // 3. Check reference image attachment
      expect(studioController.referenceImages.length, 1);
      expect(studioController.referenceImages.first, tempPhoto.path);

      // 4. Check subject-lock prompt constraint
      expect(
        studioController.promptController.text,
        startsWith('DO NOT CHANGE THE HUMAN SUBJECT. HUMAN SUBJECT — ABSOLUTE LOCK.'),
      );
      expect(
        studioController.promptController.text,
        contains(template.fullPrompt),
      );

      // 5. Check aspect ratio and safe model fallback to 'auto' when paid Face-Lock key is unavailable
      expect(studioController.selectedAspectRatio.value, '9:16');
      expect(studioController.selectedModel.value, 'auto');
    });

    test('startTemplateRemixGeneration handles encrypted recipe with maskedSummary fallback', () async {
      final template = ExploreCardModel(
        id: '10000000-0000-4000-8000-000000000002',
        authorName: 'Elena Rostova',
        authorHandle: '@elena_art',
        authorAvatar: 'https://images.unsplash.com/avatar.jpg',
        title: 'Golden Hour Portrait',
        previewUrl: 'https://images.unsplash.com/golden.jpg',
        category: 'Photorealism',
        modelUsed: 'FLUX.1 Schnell',
        aspectRatio: '1:1',
        fullPrompt: '', // Empty fullPrompt triggers fallback to maskedSummary
        maskedSummary: 'Natural Beauty • Golden Hour • [Secret Recipe Encrypted]',
        remixFee: 4.0,
        creatorRoyaltyCut: 1.6,
        remixCount: 100,
        likeCount: 500,
        isTrending: true,
      );

      final tempPhoto = File('/tmp/test_user_photo_2.jpg');

      await studioController.startTemplateRemixGeneration(
        template: template,
        userPhoto: tempPhoto,
      );

      expect(
        studioController.promptController.text,
        'DO NOT CHANGE THE HUMAN SUBJECT. HUMAN SUBJECT — ABSOLUTE LOCK. Natural Beauty • Golden Hour',
      );
      expect(studioController.selectedAspectRatio.value, '1:1');
    });

    testWidgets('top bar renders cleanly and refresh button shows spinner then snackbar feedback',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);

      final fakeRepo = _FakeExploreRepository();
      Get.put(ExploreController(
        repository: fakeRepo,
        categoryRepository: _FakeCategoryRepository(),
      ));

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => const GetMaterialApp(
            home: TrendingTemplatesView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Trending Templates'), findsOneWidget);
      expect(find.text('Pick a style & remix your photo'), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);
      expect(find.byTooltip('Refresh Templates'), findsOneWidget);

      final callsBeforeTap = fakeRepo.fetchCalls;
      fakeRepo.pendingCompleter = Completer<List<ExploreCardModel>>();

      await tester.tap(find.byTooltip('Refresh Templates'));
      await tester.pump();

      expect(fakeRepo.fetchCalls, callsBeforeTap + 1);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsWidgets);

      fakeRepo.pendingCompleter!.complete(_FakeExploreRepository._cards);
      await tester.pumpAndSettle();

      expect(find.text('Templates refreshed'), findsOneWidget);
    });
  });
}
