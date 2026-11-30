import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:craftai_studio_mobile/features/shell/controllers/shell_controller.dart';
import 'package:craftai_studio_mobile/features/library/controllers/library_controller.dart';
import 'package:craftai_studio_mobile/features/studio/domain/repositories/i_studio_repository.dart';
import 'package:craftai_studio_mobile/features/studio/presentation/controllers/studio_controller.dart';
import 'package:craftai_studio_mobile/features/tools/controllers/tools_controller.dart';
import 'package:craftai_studio_mobile/features/tools/widgets/ai_backgrounds_sheet.dart';
import 'package:craftai_studio_mobile/features/tools/widgets/ai_expand_sheet.dart';
import 'package:craftai_studio_mobile/features/tools/widgets/upscale_sheet.dart';
import 'package:craftai_studio_mobile/features/tools/widgets/product_detail_sheet.dart';
import 'package:craftai_studio_mobile/features/tools/widgets/marketing_poster_sheet.dart';
import 'package:craftai_studio_mobile/features/tools/widgets/tool_result_preview_sheet.dart';
import 'package:craftai_studio_mobile/features/tools/widgets/product_pack_preview_sheet.dart';
import 'package:craftai_studio_mobile/features/tools/views/magic_grab_view.dart';
import 'package:craftai_studio_mobile/features/tools/views/background_remover_view.dart';
import 'package:craftai_studio_mobile/features/tools/views/ai_backgrounds_view.dart';
import 'package:craftai_studio_mobile/features/tools/views/ai_expand_view.dart';
import 'package:craftai_studio_mobile/features/tools/views/upscale_view.dart';
import 'package:craftai_studio_mobile/features/tools/views/product_detail_view.dart';
import 'package:craftai_studio_mobile/features/tools/views/marketing_poster_view.dart';
import 'package:craftai_studio_mobile/features/tools/views/ai_tools_view.dart';
import 'package:craftai_studio_mobile/shared/widgets/before_after_slider.dart';
import '../../mocks/fake_studio_repository.dart';

class MockCreativeToolsRepository extends FakeStudioRepository {
  String? lastBgMode;
  String? lastExpandRatio;
  int? lastScaleFactor;
  String? lastProductName;
  String? lastPosterTopic;

  @override
  Future<StudioResult<String>> generateAiBackground({
    required String imageUrl,
    String mode = 'pure_white',
    String? customBackdrop,
    String aspectRatio = 'Auto',
    String quality = '1k',
    bool harmonizeLighting = true,
    String? userId,
  }) async {
    lastBgMode = mode;
    return (data: 'https://images.unsplash.com/mock-ai-bg-result', failure: null);
  }

  @override
  Future<StudioResult<String>> executeAiExpand({
    required String imageUrl,
    String targetRatio = '16:9',
    String quality = '1k',
    String alignment = 'auto',
    String? prompt,
    String engine = 'diffusion',
    String? userId,
  }) async {
    lastExpandRatio = targetRatio;
    return (data: 'https://images.unsplash.com/mock-ai-expand-result', failure: null);
  }

  @override
  Future<StudioResult<String>> upscaleImage({
    required String imageUrl,
    int scaleFactor = 2,
    String? userId,
  }) async {
    lastScaleFactor = scaleFactor;
    return (data: 'https://images.unsplash.com/mock-upscale-result', failure: null);
  }

  @override
  Future<StudioResult<String>> executeProductDetail({
    String? imageUrl,
    String productName = 'Commercial Product',
    String aspectRatio = '4:5',
    String language = 'Auto',
    String quality = '1k',
    String? userId,
    Map<String, dynamic>? layoutTemplate,
    String exportFormat = 'png',
  }) async {
    lastProductName = productName;
    return (data: 'https://images.unsplash.com/mock-product-detail-result', failure: null);
  }

  String? lastGrabMask;
  String? lastPackProductName;

  @override
  Future<StudioResult<Map<String, dynamic>>> executeMagicGrab({
    required String imageUrl,
    required String maskBase64,
    String? imageBase64,
  }) async {
    lastGrabMask = maskBase64;
    return (
      data: {
        'cutout_url': 'https://images.unsplash.com/mock-cutout.png',
        'background_url': 'https://images.unsplash.com/mock-background.png',
        'all_urls': [
          'https://images.unsplash.com/mock-cutout.png',
          'https://images.unsplash.com/mock-background.png',
        ],
      },
      failure: null,
    );
  }

  @override
  Future<StudioResult<Map<String, dynamic>>> executeProductPack({
    String? imageUrl,
    String productName = 'Commercial Product',
    String? userId,
  }) async {
    lastPackProductName = productName;
    return (
      data: {
        'pack': {
          'amazon_white': 'https://images.unsplash.com/mock-amazon.png',
          'studio_pedestal': 'https://images.unsplash.com/mock-pedestal.png',
          'lifestyle_table': 'https://images.unsplash.com/mock-lifestyle.png',
          'story_flyer': 'https://images.unsplash.com/mock-story.png',
        },
        'all_urls': [
          'https://images.unsplash.com/mock-amazon.png',
          'https://images.unsplash.com/mock-pedestal.png',
          'https://images.unsplash.com/mock-lifestyle.png',
          'https://images.unsplash.com/mock-story.png',
        ],
        'product_name': productName,
      },
      failure: null,
    );
  }

  @override
  Future<StudioResult<String>> generateMarketingPoster({
    required String topic,
    String? imageUrl,
    String category = 'Promotion',
    String aspectRatio = '4:5',
    String? headline,
    String? subtext,
    String? discountBadge,
    String? theme,
    String language = 'Auto',
    String quality = '1k',
    String? userId,
    Map<String, dynamic>? layoutTemplate,
    String exportFormat = 'png',
  }) async {
    lastPosterTopic = topic;
    return (data: 'https://images.unsplash.com/mock-marketing-poster-result', failure: null);
  }
}

Widget buildTestableWidget(Widget child) {
  return ScreenUtilInit(
    designSize: const Size(390, 844),
    minTextAdapt: true,
    splitScreenMode: true,
    builder: (_, __) => GetMaterialApp(
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  late MockCreativeToolsRepository mockRepo;
  late ShellController shellController;
  late LibraryController libraryController;
  late ToolsController toolsController;

  setUp(() {
    Get.reset();
    mockRepo = MockCreativeToolsRepository();
    Get.put<IStudioRepository>(mockRepo);
    shellController = Get.put(ShellController());
    libraryController = Get.put(LibraryController());
    Get.put(StudioController(repository: mockRepo));
    toolsController = Get.put(ToolsController(repository: mockRepo));
    shellController.userCredits.value = 500.0;
  });

  tearDown(() {
    Get.reset();
  });

  group('Creative Tools Controller Pipelines', () {
    test('runAiBackground handles pure_white as zero-token free tier', () async {
      const initialCredits = 500.0;
      shellController.userCredits.value = initialCredits;

      final res = await toolsController.runAiBackground(
        path: 'https://images.unsplash.com/photo-source',
        mode: 'pure_white',
        quality: '1k',
      );

      expect(res, equals('https://images.unsplash.com/mock-ai-bg-result'));
      expect(toolsController.resultImageUrl.value, equals(res));
      expect(mockRepo.lastBgMode, equals('pure_white'));
      expect(shellController.userCredits.value, equals(initialCredits)); // Zero cost
      expect(libraryController.myCreations.first.type, equals('AI_BACKGROUND'));
    });

    test('runAiBackground deducts 10 credits in smart mode', () async {
      const initialCredits = 500.0;
      shellController.userCredits.value = initialCredits;

      final res = await toolsController.runAiBackground(
        path: 'https://images.unsplash.com/photo-source',
        mode: 'smart',
        quality: '1k',
      );

      expect(res, equals('https://images.unsplash.com/mock-ai-bg-result'));
      expect(toolsController.resultImageUrl.value, equals(res));
      expect(mockRepo.lastBgMode, equals('smart'));
      expect(shellController.userCredits.value, equals(initialCredits - 10.0));
    });

    test('runAiExpand handles 16:9 canvas outpainting', () async {
      const initialCredits = 200.0;
      shellController.userCredits.value = initialCredits;

      final res = await toolsController.runAiExpand(
        path: 'https://images.unsplash.com/photo-source',
        targetRatio: '16:9',
        quality: '1k',
      );

      expect(res, equals('https://images.unsplash.com/mock-ai-expand-result'));
      expect(mockRepo.lastExpandRatio, equals('16:9'));
      expect(shellController.userCredits.value, equals(initialCredits - 10.0));
      expect(libraryController.myCreations.first.type, equals('AI_EXPAND'));
    });

    test('runUpscale handles 4x enhancement with 2 credits deduction', () async {
      const initialCredits = 100.0;
      shellController.userCredits.value = initialCredits;

      final res = await toolsController.runUpscale(
        path: 'https://images.unsplash.com/photo-source',
        scaleFactor: 4,
      );

      expect(res, equals('https://images.unsplash.com/mock-upscale-result'));
      expect(mockRepo.lastScaleFactor, equals(4));
      expect(shellController.userCredits.value, equals(initialCredits - 2.0));
      expect(libraryController.myCreations.first.type, equals('UPSCALE_4K'));
    });

    test('runProductDetail creates listing set for specified product', () async {
      const initialCredits = 300.0;
      shellController.userCredits.value = initialCredits;

      final res = await toolsController.runProductDetail(
        path: 'https://images.unsplash.com/photo-source',
        productName: 'Wireless Noise Canceling Headphones',
        aspectRatio: '4:5',
      );

      expect(res, equals('https://images.unsplash.com/mock-product-detail-result'));
      expect(mockRepo.lastProductName, equals('Wireless Noise Canceling Headphones'));
      expect(shellController.userCredits.value, equals(initialCredits - 10.0));
      expect(libraryController.myCreations.first.type, equals('PRODUCT_DETAIL'));
    });

    test('runMarketingPoster designs commercial poster for topic', () async {
      const initialCredits = 400.0;
      shellController.userCredits.value = initialCredits;

      final res = await toolsController.runMarketingPoster(
        topic: 'Summer Cold Brew Launch',
        category: 'Beverage',
        aspectRatio: '9:16',
        headline: 'Cold. Bold. Refreshing.',
        quality: '2k',
      );

      expect(res, equals('https://images.unsplash.com/mock-marketing-poster-result'));
      expect(mockRepo.lastPosterTopic, equals('Summer Cold Brew Launch'));
      // 2k quality costs 14 credits
      expect(shellController.userCredits.value, equals(initialCredits - 14.0));
    });

    test('runMagicGrab executes dual-layer cutout & background infilling', () async {
      final res = await toolsController.runMagicGrab(
        path: 'https://images.unsplash.com/photo-subject',
        maskBase64: 'data:image/png;base64,mockmask',
      );

      expect(res, isNotNull);
      expect(mockRepo.lastGrabMask, equals('data:image/png;base64,mockmask'));
      expect(toolsController.magicGrabCutoutUrl.value, equals('https://images.unsplash.com/mock-cutout.png'));
      expect(toolsController.magicGrabBackgroundUrl.value, equals('https://images.unsplash.com/mock-background.png'));
    });

    test('runProductPack generates 4-in-1 marketplace listing suite and deducts 10 credits', () async {
      final initialCredits = shellController.userCredits.value;

      final res = await toolsController.runProductPack(
        path: 'https://images.unsplash.com/photo-bottle',
        productName: 'Eco Glass Bottle',
      );

      expect(res, isNotNull);
      expect(mockRepo.lastPackProductName, equals('Eco Glass Bottle'));
      expect(toolsController.productPackResults.value, isNotNull);
      expect(shellController.userCredits.value, equals(initialCredits - 10.0));
    });

    test('Preflight credit check aborts when user credits are insufficient', () async {
      shellController.userCredits.value = 5.0; // Needs 10.0

      final res = await toolsController.runAiBackground(
        path: 'https://images.unsplash.com/photo-source',
        mode: 'smart',
        quality: '1k',
      );

      expect(res, isNull);
      expect(shellController.userCredits.value, equals(5.0)); // No credits deducted
    });
  });

  group('Creative Tools Sheets UI Responsiveness', () {
    testWidgets('AiBackgroundsSheet renders without overflow', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const AiBackgroundsSheet()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('AI Backgrounds'), findsOneWidget);
      expect(find.text('Choose a background'), findsOneWidget);
      expect(find.text('Pure white'), findsOneWidget);
      expect(find.text('Smart'), findsOneWidget);
      expect(find.text('Replace background ✦ 10'), findsOneWidget);

      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.text('Lighting Harmonization'), findsOneWidget);
    });

    testWidgets('AiExpandSheet renders without overflow', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const AiExpandSheet()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('AI Expand'), findsOneWidget);
      expect(find.text('Target ratio'), findsOneWidget);
      expect(find.text('16:9'), findsOneWidget);
      expect(find.text('Subject Placement'), findsOneWidget);
      expect(find.text('Auto'), findsOneWidget);
      expect(find.text('Expand image ✦ 10'), findsOneWidget);
    });

    testWidgets('UpscaleSheet renders without overflow', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const UpscaleSheet()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Upscale 4K'), findsOneWidget);
      expect(find.text('Resolution multiplier'), findsOneWidget);
      expect(find.text('2X Super HD'), findsOneWidget);
      expect(find.text('4X Master Ultra'), findsOneWidget);
      expect(find.text('Upscale to 4K ✦ 2'), findsOneWidget);
    });

    testWidgets('ProductDetailSheet renders without overflow', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const ProductDetailSheet()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Product Detail Images'), findsOneWidget);
      expect(find.text('Set up the basics'), findsOneWidget);
      expect(find.text('📦 4-Pack (Shopify & Amazon)'), findsOneWidget);
      expect(find.text('🛍️ Single Staged Image'), findsOneWidget);
      expect(find.text('Generate Listing Set ✦ 10'), findsOneWidget);
    });

    testWidgets('MarketingPosterSheet renders without overflow', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const MarketingPosterSheet()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Marketing Poster'), findsOneWidget);
      expect(find.text('Set up the basics'), findsOneWidget);
      expect(find.text('Generate Poster ✦ 10'), findsOneWidget);

      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.text('Headline Copy'), findsOneWidget);
      expect(find.text('Subtitle / Description'), findsOneWidget);
      expect(find.text('Discount / Promo Badge'), findsOneWidget);
    });

    testWidgets('ProductPackPreviewSheet renders all 4 listing formats and switches view', (tester) async {
      await tester.pumpWidget(
        buildTestableWidget(
          const ProductPackPreviewSheet(
            productName: 'Ergonomic Chair',
            pack: {
              'amazon_white': 'https://images.unsplash.com/mock-white.png',
              'studio_pedestal': 'https://images.unsplash.com/mock-pedestal.png',
              'lifestyle_table': 'https://images.unsplash.com/mock-lifestyle.png',
              'story_flyer': 'https://images.unsplash.com/mock-story.png',
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('E-Commerce 4-Pack'), findsOneWidget);
      expect(find.text('4 Listings in 1'), findsOneWidget);
      expect(find.text('Ergonomic Chair'), findsOneWidget);
      expect(find.text('Save All 4 Formats to Library'), findsOneWidget);
      expect(find.text('Remix Active Format in Lab'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
    });

    testWidgets('MagicGrabView renders empty state without overflow', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const MagicGrabView()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Magic Grab'), findsOneWidget);
      expect(find.text('Select Photo to Grab Object'), findsOneWidget);
      expect(find.text('Choose Photo'), findsOneWidget);
    });
  });

  group('ToolResultPreviewSheet Interactive UI', () {
    testWidgets('Renders BeforeAfterSlider when enableBeforeAfter is true', (tester) async {
      await tester.pumpWidget(
        buildTestableWidget(
          const ToolResultPreviewSheet(
            title: 'AI Backgrounds',
            resultImageUrl: 'https://images.unsplash.com/mock-result',
            originalImageUrl: 'https://images.unsplash.com/mock-original',
            creditsUsed: 10.0,
            badgeText: 'Pure White • 1k Quality',
            enableBeforeAfter: true,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('AI Backgrounds'), findsOneWidget);
      expect(find.text('Pure White • 1k Quality'), findsOneWidget);
      expect(find.byType(BeforeAfterSlider), findsOneWidget);
      expect(find.text('Remix in Lab'), findsOneWidget);
      expect(find.text('Studio Canvas'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
    });

    testWidgets('Renders zoom preview when enableBeforeAfter is false', (tester) async {
      await tester.pumpWidget(
        buildTestableWidget(
          const ToolResultPreviewSheet(
            title: 'AI Expand',
            resultImageUrl: 'https://images.unsplash.com/mock-result',
            creditsUsed: 10.0,
            badgeText: 'Target Ratio: 16:9 • 1k',
            enableBeforeAfter: false,
          ),
        ),
      );
      expect(find.text('AI Expand'), findsOneWidget);
      expect(find.text('Target Ratio: 16:9 • 1k'), findsOneWidget);
      expect(find.byType(BeforeAfterSlider), findsNothing);
      expect(find.text('Remix in Lab'), findsOneWidget);
    });

    testWidgets('Renders BeforeAfterSlider with local file path for originalImageUrl', (tester) async {
      await tester.pumpWidget(
        buildTestableWidget(
          const ToolResultPreviewSheet(
            title: '4K Super-Resolution',
            resultImageUrl: 'https://images.unsplash.com/mock-result',
            originalImageUrl: '/data/user/0/com.craftai.studio/cache/local_image.jpg',
            creditsUsed: 2.0,
            badgeText: 'Scale: 4X • Ultra HD',
            enableBeforeAfter: true,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('4K Super-Resolution'), findsOneWidget);
      expect(find.text('Scale: 4X • Ultra HD'), findsOneWidget);
      expect(find.byType(BeforeAfterSlider), findsOneWidget);
      expect(find.text('ORIGINAL'), findsOneWidget);
      expect(find.text('AI RESULT'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Dedicated AI Tool Screens UI & Navigation', () {
    testWidgets('BackgroundRemoverView renders with header, upload prompt, and action button', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const BackgroundRemoverView()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Remove Background'), findsOneWidget);
      expect(find.text('FREE'), findsOneWidget);
      expect(find.text('Select Photo to Cut Out'), findsOneWidget);
      expect(find.text('Remove Background (Free)'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);
    });

    testWidgets('AiBackgroundsView renders full-screen options, ratios, and replace button', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const AiBackgroundsView()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('AI Backgrounds'), findsOneWidget);
      expect(find.text('Choose a background'), findsOneWidget);
      expect(find.text('Pure white'), findsOneWidget);
      expect(find.text('Smart'), findsOneWidget);
      expect(find.text('Replace background ✦ 10'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);
    });

    testWidgets('AiExpandView renders full-screen ratio selectors, placement, and expand button', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const AiExpandView()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('AI Expand'), findsOneWidget);
      expect(find.text('Target ratio'), findsOneWidget);
      expect(find.text('Subject Placement'), findsOneWidget);
      expect(find.text('Expand image ✦ 10'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);
    });

    testWidgets('UpscaleView renders multiplier options, neural info, and upscale button', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const UpscaleView()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Upscale 4K'), findsOneWidget);
      expect(find.text('2 Cr'), findsOneWidget);
      expect(find.text('2X Super HD'), findsOneWidget);
      expect(find.text('4X Master Ultra'), findsOneWidget);
      expect(find.text('Upscale to 4K ✦ 2'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);
    });

    testWidgets('ProductDetailView renders 4-pack vs single mode options', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const ProductDetailView()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Product Detail Images'), findsOneWidget);
      expect(find.text('📦 4-Pack (Shopify & Amazon)'), findsOneWidget);
      expect(find.text('🛍️ Single Staged Image'), findsOneWidget);
      expect(find.text('Generate Listing Set ✦ 10'), findsOneWidget);
    });

    testWidgets('MarketingPosterView renders full-screen copy inputs and generate button', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const MarketingPosterView()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Marketing Poster'), findsOneWidget);
      expect(find.text('Poster Category'), findsOneWidget);
      expect(find.text('Generate Poster ✦ 10'), findsOneWidget);
    });

    testWidgets('Dedicated AI Tool screens render high-contrast loader on action button while processing and restore after', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const AiBackgroundsView()));
      await tester.pump(const Duration(milliseconds: 100));

      final controller = Get.find<ToolsController>();
      controller.isProcessing.value = true;
      controller.processingMessage.value = 'Rendering backdrop...';
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Rendering backdrop...'), findsOneWidget);

      final indicator = tester.widget<CircularProgressIndicator>(find.byType(CircularProgressIndicator));
      expect(indicator.valueColor, isA<AlwaysStoppedAnimation<Color>>());
      expect((indicator.valueColor as AlwaysStoppedAnimation<Color>).value, Colors.white);
      expect(indicator.strokeWidth, 2.5);

      // Restore state
      controller.isProcessing.value = false;
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.textContaining('Replace background'), findsOneWidget);
    });

    testWidgets('AiToolsView renders all tools cleanly without duplicate hero card', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const AiToolsView()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('AI Tools'), findsOneWidget);
      expect(find.text('Popular Tools'), findsOneWidget);
      expect(find.text('Remove Background'), findsOneWidget);
      expect(find.text('AI Background Remover'), findsNothing);
    });
  });
}
