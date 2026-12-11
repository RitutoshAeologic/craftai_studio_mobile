import 'dart:async';

import 'package:craftai_studio_mobile/data/models/explore_card_model.dart';
import 'package:craftai_studio_mobile/features/explore/controllers/explore_controller.dart';
import 'package:craftai_studio_mobile/features/explore/data/repositories/category_repository.dart';
import 'package:craftai_studio_mobile/features/explore/domain/models/category_model.dart';
import 'package:craftai_studio_mobile/features/explore/domain/repositories/i_explore_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _SyncFakeExploreRepository implements IExploreRepository {
  int toggleLikeCalls = 0;
  int trackDownloadCalls = 0;
  Completer<bool>? likeCompleter;
  Completer<bool>? downloadCompleter;

  static final List<ExploreCardModel> _seedCards = [
    ExploreCardModel(
      id: '10000000-0000-4000-8000-000000000010',
      authorName: 'Test Creator',
      authorHandle: '@creator',
      authorAvatar: '',
      title: 'Test Neon Artwork',
      previewUrl: 'https://example.com/art.png',
      category: 'Cyberpunk',
      modelUsed: 'FLUX.1 Schnell',
      aspectRatio: '1:1',
      maskedSummary: 'Test Neon • [Secret Recipe Encrypted]',
      remixFee: 4.0,
      creatorRoyaltyCut: 1.6,
      remixCount: 3,
      likeCount: 0,
      downloadCount: 5,
      isLiked: false,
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
  }) async {
    return page == 0 ? List<ExploreCardModel>.from(_seedCards) : const [];
  }

  @override
  Future<List<ExploreCardModel>> getSimilarCreations(String cardId) async =>
      const [];

  @override
  Future<bool> toggleLike(String cardId, bool isLiked) {
    toggleLikeCalls++;
    if (likeCompleter != null && !likeCompleter!.isCompleted) {
      return likeCompleter!.future;
    }
    return Future.value(isLiked);
  }

  @override
  Future<bool> trackDownload(String cardId) {
    trackDownloadCalls++;
    if (downloadCompleter != null && !downloadCompleter!.isCompleted) {
      return downloadCompleter!.future;
    }
    return Future.value(true);
  }
}

class _FakeCategoryRepo implements ICategoryRepository {
  @override
  List<CategoryModel> getCachedCategories() =>
      CategoryRepository.defaultCategories;

  @override
  Future<List<CategoryModel>> getCategories({bool forceRefresh = false}) async =>
      CategoryRepository.defaultCategories;

  @override
  String getCanonicalCategory(String? rawCategory) => rawCategory ?? 'All';
}

void main() {
  late _SyncFakeExploreRepository repo;
  late ExploreController controller;

  setUp(() {
    Get.reset();
    repo = _SyncFakeExploreRepository();
    controller = ExploreController(
      repository: repo,
      categoryRepository: _FakeCategoryRepo(),
    );
    controller.cards.assignAll(_SyncFakeExploreRepository._seedCards);
  });

  tearDown(Get.reset);

  group('Explore Like & Download Sync Tests', () {
    test('ExploreCardModel.fromJson parses downloads_count and is_liked', () {
      final model = ExploreCardModel.fromJson({
        'id': 'card-1',
        'author_name': 'Alice',
        'author_handle': '@alice',
        'author_avatar': '',
        'title': 'Sample',
        'image_url': 'https://example.com/1.png',
        'category': 'Cyberpunk',
        'likes_count': 12,
        'downloads_count': 34,
        'is_liked': true,
      });

      expect(model.likeCount, 12);
      expect(model.downloadCount, 34);
      expect(model.isLiked, isTrue);
    });

    test('toggleLike guards concurrent double-taps and clamps at zero',
        () async {
      const id = '10000000-0000-4000-8000-000000000010';
      repo.likeCompleter = Completer<bool>();

      controller.toggleLike(id);
      controller.toggleLike(id); // Ignored while in-flight

      expect(repo.toggleLikeCalls, 1);
      expect(controller.cards.first.isLiked, isTrue);
      expect(controller.cards.first.likeCount, 1);

      repo.likeCompleter!.complete(true);
      await Future<void>.delayed(Duration.zero);

      // Now unlike succeeds cleanly
      repo.likeCompleter = Completer<bool>();
      controller.toggleLike(id);
      expect(repo.toggleLikeCalls, 2);
      expect(controller.cards.first.isLiked, isFalse);
      expect(controller.cards.first.likeCount, 0);

      repo.likeCompleter!.complete(false);
      await Future<void>.delayed(Duration.zero);
    });

    test('incrementDownload updates count once per in-flight download',
        () async {
      const id = '10000000-0000-4000-8000-000000000010';
      repo.downloadCompleter = Completer<bool>();

      controller.incrementDownload(id);
      controller.incrementDownload(id); // Guarded while in-flight

      expect(repo.trackDownloadCalls, 1);
      expect(controller.cards.first.downloadCount, 6);

      repo.downloadCompleter!.complete(true);
      await Future<void>.delayed(Duration.zero);

      controller.incrementDownload(id);
      expect(repo.trackDownloadCalls, 2);
      expect(controller.cards.first.downloadCount, 7);
    });
  });
}
