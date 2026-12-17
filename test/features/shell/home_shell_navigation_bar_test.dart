import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:craftai_studio_mobile/core/constants/app_strings.dart';
import 'package:craftai_studio_mobile/core/theme/theme_controller.dart';
import 'package:craftai_studio_mobile/features/auth/data/auth_repository.dart';
import 'package:craftai_studio_mobile/features/auth/domain/auth_user_model.dart';
import 'package:craftai_studio_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:craftai_studio_mobile/features/studio/presentation/views/creation_studio_view.dart';
import 'package:craftai_studio_mobile/features/tools/views/ai_tools_view.dart';
import 'package:craftai_studio_mobile/features/shell/controllers/shell_controller.dart';
import 'package:craftai_studio_mobile/features/shell/views/home_shell_view.dart';
import 'package:craftai_studio_mobile/shared/widgets/designer/bottom_bar.dart';

class _TestMockAuthRepository extends AuthRepository {
  final StreamController<AuthState> _authStateController =
      StreamController<AuthState>.broadcast();

  @override
  AuthUserModel? get currentUser => const AuthUserModel(
        id: '12345678-abcd-ef01-2345-6789abcdef01',
        email: 'creator@craftai.studio',
        displayName: 'Craft Creator',
      );

  @override
  Stream<AuthState> get authStateChanges => _authStateController.stream;

  @override
  Future<void> signOut() async {}

  void dispose() {
    _authStateController.close();
  }
}

Widget wrapWithScreenUtil(Widget child, {EdgeInsets padding = EdgeInsets.zero}) {
  return ScreenUtilInit(
    designSize: const Size(390, 844),
    builder: (context, _) => MediaQuery(
      data: MediaQueryData(
        size: const Size(390, 844),
        padding: padding,
        viewPadding: padding,
      ),
      child: GetMaterialApp(
        home: child,
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _TestMockAuthRepository mockRepo;
  late AuthController authController;

  setUp(() {
    Get.reset();
    mockRepo = _TestMockAuthRepository();
    authController = Get.put(AuthController(repository: mockRepo), permanent: true);
    authController.currentUser.value = mockRepo.currentUser;
    Get.put(ShellController());
    Get.put(ThemeController());
  });

  tearDown(() {
    mockRepo.dispose();
    Get.reset();
  });

  group('HomeShellView Bottom Navigation Bar Layout Tests', () {
    testWidgets('bottom bar displays icon+label for both active and inactive tabs cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      // Simulate iPhone 14/15/16 with 47px top notch and 34px bottom home indicator
      const iOSPadding = EdgeInsets.only(top: 47.0, bottom: 34.0);

      await tester.pumpWidget(wrapWithScreenUtil(const HomeShellView(), padding: iOSPadding));
      await tester.pump(const Duration(milliseconds: 300));

      final shellCtrl = Get.find<ShellController>();
      expect(shellCtrl.currentIndex.value, 0);

      // Bottom pill renders Explore and Library labels cleanly
      expect(find.text(AppStrings.tabExplore), findsOneWidget);
      expect(find.text(AppStrings.tabLibrary), findsOneWidget);

      // Verify secondary destinations are NOT present in the bottom pill
      expect(
        find.descendant(
          of: find.byType(NavPill),
          matching: find.text(AppStrings.tabStudio),
        ),
        findsNothing,
      );
      expect(find.text('AI Tools'), findsNothing);
      expect(find.text(AppStrings.tabProfile), findsNothing);
    });

    testWidgets('switching tab updates ShellController index and keeps bottom pill labels visible',
        (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(wrapWithScreenUtil(const HomeShellView()));
      await tester.pump(const Duration(milliseconds: 300));

      final shellCtrl = Get.find<ShellController>();
      expect(shellCtrl.currentIndex.value, 0);

      // Switch to Library (Tab 3)
      shellCtrl.switchTab(3);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(shellCtrl.currentIndex.value, 3);
      expect(find.text(AppStrings.tabLibrary), findsOneWidget);
      expect(find.text(AppStrings.tabExplore), findsOneWidget);
    });

    testWidgets('CreateFab is located in bottom-right corner and toggles Create menu on tap',
        (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(wrapWithScreenUtil(const HomeShellView()));
      await tester.pump(const Duration(milliseconds: 300));

      final triggerFinder = find.byType(CreateFab);
      expect(triggerFinder, findsOneWidget);

      final fabRect = tester.getRect(triggerFinder);
      expect(fabRect.right, greaterThan(300.0));

      // Tap trigger to expand menu
      await tester.tap(triggerFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('AI Generation'), findsOneWidget);

      // Tap trigger again to collapse
      await tester.tap(triggerFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('AI Generation'), findsNothing);
    });

    testWidgets('Tapping Library and Explore navigates between tabs correctly',
        (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(wrapWithScreenUtil(const HomeShellView()));
      await tester.pump(const Duration(milliseconds: 300));

      final shellCtrl = Get.find<ShellController>();
      expect(shellCtrl.currentIndex.value, 0);

      // Tap Library in bottom pill (right half of NavPill)
      final pillRect = tester.getRect(find.byType(NavPill));
      await tester.tapAt(Offset(pillRect.right - 30, pillRect.center.dy));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.widget<NavPill>(find.byType(NavPill)).tab, HomeTab.library);

      // Tap Explore in bottom pill (left half of NavPill)
      await tester.tapAt(Offset(pillRect.left + 30, pillRect.center.dy));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.widget<NavPill>(find.byType(NavPill)).tab, HomeTab.explore);
    });

    testWidgets('Tapping AI Generation in Create menu opens CreateScreen',
        (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(wrapWithScreenUtil(const HomeShellView()));
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byType(CreateFab));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.text('AI Generation'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Create Image'), findsWidgets);
    });

    testWidgets('Create menu lists AI tools cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(wrapWithScreenUtil(const HomeShellView()));
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byType(CreateFab));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Edit Image'), findsOneWidget);
      expect(find.text('Remove Background'), findsOneWidget);
      expect(find.text('Upscale 4K'), findsOneWidget);
    });

    testWidgets('Floating SnackBar renders on-screen above bottomNavigationBar without Scaffold overflow',
        (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(wrapWithScreenUtil(const HomeShellView()));
      await tester.pump(const Duration(milliseconds: 300));

      final ctx = tester.element(find.byType(Scaffold).first);
      ScaffoldMessenger.of(ctx).showSnackBar(
        const SnackBar(
          content: Text('Floating status check'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Floating status check'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
