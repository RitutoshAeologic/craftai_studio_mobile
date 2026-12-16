import 'package:craftai_studio_mobile/core/constants/app_strings.dart';
import 'package:craftai_studio_mobile/core/design/craft_theme.dart';
import 'package:craftai_studio_mobile/core/design/designer_catalog.dart';
import 'package:craftai_studio_mobile/core/localization/app_translations.dart';
import 'package:craftai_studio_mobile/core/routes/app_routes.dart';
import 'package:craftai_studio_mobile/data/models/explore_card_model.dart';
import 'package:craftai_studio_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:craftai_studio_mobile/features/auth/presentation/views/forgot_password_view.dart';
import 'package:craftai_studio_mobile/features/auth/presentation/views/login_view.dart';
import 'package:craftai_studio_mobile/features/auth/presentation/views/signup_view.dart';
import 'package:craftai_studio_mobile/features/explore/controllers/explore_controller.dart';
import 'package:craftai_studio_mobile/features/explore/data/repositories/category_repository.dart';
import 'package:craftai_studio_mobile/features/explore/domain/models/category_model.dart';
import 'package:craftai_studio_mobile/features/explore/domain/repositories/i_explore_repository.dart';
import 'package:craftai_studio_mobile/features/explore/views/post_details_screen.dart';
import 'package:craftai_studio_mobile/features/library/controllers/collection_controller.dart';
import 'package:craftai_studio_mobile/features/library/controllers/library_controller.dart';
import 'package:craftai_studio_mobile/features/library/views/library_screen.dart';
import 'package:craftai_studio_mobile/features/onboarding/controllers/onboarding_controller.dart';
import 'package:craftai_studio_mobile/features/onboarding/models/onboarding_options.dart';
import 'package:craftai_studio_mobile/features/shell/controllers/shell_controller.dart';
import 'package:craftai_studio_mobile/features/studio/presentation/controllers/studio_controller.dart';
import 'package:craftai_studio_mobile/shared/widgets/designer/feed_card.dart';
import 'package:craftai_studio_mobile/shared/widgets/designer/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../mocks/fake_studio_repository.dart';
import '../mocks/mock_auth_repository.dart';

class _SmokeExploreRepo implements IExploreRepository {
  @override
  Future<List<ExploreCardModel>> getExploreCards({
    required int page,
    required int pageSize,
    String? category,
    String? model,
    Set<String>? aspectRatios,
    String? searchQuery,
  }) async =>
      const [];

  @override
  Future<List<ExploreCardModel>> getSimilarCreations(String cardId) async =>
      const [];

  @override
  Future<bool> toggleLike(String cardId, bool isLiked) async => isLiked;

  @override
  Future<bool> trackDownload(String cardId) async => true;
}

class _SmokeCategoryRepo implements ICategoryRepository {
  @override
  List<CategoryModel> getCachedCategories() =>
      CategoryRepository.defaultCategories;

  @override
  Future<List<CategoryModel>> getCategories({bool forceRefresh = false}) async =>
      CategoryRepository.defaultCategories;

  @override
  String getCanonicalCategory(String? rawCategory) => rawCategory ?? 'All';
}

Widget _wrapScreen(Widget child) {
  return ScreenUtilInit(
    designSize: const Size(390, 844),
    builder: (_, _) => GetMaterialApp(
      theme: buildAppTheme(),
      home: child,
      getPages: [
        GetPage(
          name: AppRoutes.home,
          page: () => const Scaffold(body: Text('Home')),
        ),
        GetPage(
          name: AppRoutes.signup,
          page: () => const SignupView(),
        ),
        GetPage(
          name: AppRoutes.forgotPassword,
          page: () => const ForgotPasswordView(),
        ),
      ],
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockAuthRepository mockAuthRepo;

  setUp(() {
    Get.reset();
    Get.testMode = true;
    mockAuthRepo = MockAuthRepository();
    Get.put(AuthController(repository: mockAuthRepo));
    Get.put(ShellController());
    Get.put(StudioController(repository: FakeStudioRepository()));
    Get.put(
      ExploreController(
        repository: _SmokeExploreRepo(),
        categoryRepository: _SmokeCategoryRepo(),
      ),
    );
    Get.put(CollectionController());
    Get.put(LibraryController());
  });

  tearDown(() {
    mockAuthRepo.dispose();
    Get.reset();
  });

  group('QA Validation, Functional & Smoke Tests', () {
    test('Auth validators enforce email, password, and confirm-password rules', () {
      expect(AuthController.validateEmail(''), isNotNull);
      expect(AuthController.validateEmail('bad-email'), isNotNull);
      expect(AuthController.validateEmail('qa@craftai.studio'), isNull);

      expect(AuthController.validatePassword(''), isNotNull);
      expect(AuthController.validatePassword('12345'), isNotNull);
      expect(AuthController.validatePassword('123456'), isNull);

      expect(AuthController.validateConfirm('', '123456'), isNotNull);
      expect(AuthController.validateConfirm('wrong1', '123456'), isNotNull);
      expect(AuthController.validateConfirm('123456', '123456'), isNull);
    });

    testWidgets('Login, Signup, and ForgotPassword render cleanly on small phones (360x780) without overflow', (tester) async {
      tester.view.physicalSize = const Size(720, 1560);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_wrapScreen(const LoginView()));
      await tester.pump();
      expect(find.text('Sign In'), findsOneWidget);
      expect(find.text('Create account'), findsOneWidget);

      await tester.pumpWidget(_wrapScreen(const SignupView()));
      await tester.pump();
      expect(find.text('Create Account'), findsOneWidget);
      expect(find.text('Sign in'), findsOneWidget);

      await tester.pumpWidget(_wrapScreen(const ForgotPasswordView()));
      await tester.pump();
      expect(find.text('Send Reset Link'), findsOneWidget);
    });

    testWidgets('PostDetailsScreen surfaces monetization, stats, and remix CTA cleanly', (tester) async {
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final item = FeedItem(
        'card-qa-1',
        const FeedPost(
          image: 'assets/images/feed_woman.jpg',
          title: 'Neon Samurai QA',
          author: '@qa_creator',
          prompt: 'Cyberpunk neon samurai in rain',
          category: 'Cyberpunk',
          model: 'FLUX.1 Schnell',
          style: 'Neon',
          likes: 42,
          downloads: 17,
          views: 300,
          daysAgo: 2,
          remixFee: 4.0,
          creatorRoyaltyCut: 1.6,
        ),
        260,
      );

      PostAction? capturedAction;
      await tester.pumpWidget(
        _wrapScreen(
          PostDetailsScreen(
            item: item,
            onAction: (_, action) => capturedAction = action,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Neon Samurai QA'), findsOneWidget);
      expect(find.text(AppStrings.likesStatLabel), findsOneWidget);
      expect(find.text(AppStrings.downloadsStatLabel), findsOneWidget);
      expect(find.text(AppStrings.remixFeeLabel), findsOneWidget);
      expect(find.text(AppStrings.creatorRoyaltyCutLabel), findsOneWidget);
      expect(find.text(AppStrings.remixWithMyPhotoLabel), findsOneWidget);
      expect(capturedAction, isNull);
    });

    testWidgets('LibraryScreen switches cleanly between Creations and Collections tabs', (tester) async {
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrapScreen(
          const Scaffold(
            body: LibraryScreen(bottomInset: 80),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text(AppStrings.libraryCreationsTab), findsOneWidget);
      expect(find.text(AppStrings.libraryCollectionsTab), findsOneWidget);

      await tester.tap(find.text(AppStrings.libraryCollectionsTab));
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text(AppStrings.createCollection), findsOneWidget);
    });

    testWidgets('ProfileScreen renders without scrolling or overflow on small (360x640) and standard (390x844) phones', (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final size in const [Size(720, 1280), Size(780, 1688)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 2.0;

        await tester.pumpWidget(_wrapScreen(const ProfileScreen()));
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(SingleChildScrollView), findsNothing);
        expect(find.text(AppStrings.profileCreditsBilling), findsOneWidget);
        expect(find.text(AppStrings.signOutLabel), findsOneWidget);
        expect(find.bySemanticsLabel(AppStrings.backLabel), findsOneWidget);
      }
    });

    test('OnboardingController resets mode on sign-in while preserving language & AppTranslations covers en/hi/pa/ur', () {
      final onboarding = OnboardingController();
      onboarding.language.value = AppLanguage.hindi;
      onboarding.mode.value = AppMode.pro;
      onboarding.religions.add(AppReligion.all);
      onboarding.completed.value = true;

      onboarding.resetModeForSignIn();
      expect(onboarding.mode.value, isNull);
      expect(onboarding.language.value, AppLanguage.hindi);
      expect(onboarding.religions, contains(AppReligion.all));

      final keys = AppTranslations().keys;
      for (final code in ['en', 'hi', 'pa', 'ur']) {
        expect(keys[code]?[AppStrings.basicModeLabel], isNotEmpty);
        expect(keys[code]?[AppStrings.proModeLabel], isNotEmpty);
        expect(keys[code]?[AppStrings.signOutLabel], isNotEmpty);
      }
    });
  });
}
