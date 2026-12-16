import 'package:craftai_studio_mobile/core/constants/app_strings.dart';
import 'package:craftai_studio_mobile/core/design/craft_theme.dart';
import 'package:craftai_studio_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:craftai_studio_mobile/features/onboarding/controllers/onboarding_controller.dart';
import 'package:craftai_studio_mobile/features/onboarding/models/onboarding_options.dart';
import 'package:craftai_studio_mobile/features/onboarding/views/get_started_screen.dart';
import 'package:craftai_studio_mobile/features/onboarding/views/language_screen.dart';
import 'package:craftai_studio_mobile/features/onboarding/views/mode_screen.dart';
import 'package:craftai_studio_mobile/features/onboarding/views/religion_screen.dart';
import 'package:craftai_studio_mobile/shared/widgets/designer/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../mocks/mock_auth_repository.dart';

class _DeviceProfile {
  const _DeviceProfile({
    required this.name,
    required this.logicalSize,
    required this.paddingTop,
    required this.paddingBottom,
  });

  final String name;
  final Size logicalSize;
  final double paddingTop;
  final double paddingBottom;
}

const _devices = <_DeviceProfile>[
  _DeviceProfile(
    name: 'Android Small + 3-button nav (360x640)',
    logicalSize: Size(360, 640),
    paddingTop: 24,
    paddingBottom: 48,
  ),
  _DeviceProfile(
    name: 'Android Gesture (360x800)',
    logicalSize: Size(360, 800),
    paddingTop: 24,
    paddingBottom: 16,
  ),
  _DeviceProfile(
    name: 'iOS Notch (390x844)',
    logicalSize: Size(390, 844),
    paddingTop: 47,
    paddingBottom: 34,
  ),
  _DeviceProfile(
    name: 'Large Pro Max (430x932)',
    logicalSize: Size(430, 932),
    paddingTop: 59,
    paddingBottom: 34,
  ),
];

Widget _wrap(_DeviceProfile d, Widget child) {
  return MediaQuery(
    data: MediaQueryData(
      size: d.logicalSize,
      padding: EdgeInsets.only(top: d.paddingTop, bottom: d.paddingBottom),
      viewPadding: EdgeInsets.only(top: d.paddingTop, bottom: d.paddingBottom),
      devicePixelRatio: 2.0,
    ),
    child: ScreenUtilInit(
      designSize: const Size(390, 844),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (_, _) => GetMaterialApp(
        theme: buildAppTheme(),
        home: child,
      ),
    ),
  );
}

void _expectInSafeBounds(WidgetTester tester, Finder finder, _DeviceProfile d) {
  expect(finder, findsOneWidget, reason: '${d.name}: widget missing');
  final rect = tester.getRect(finder);
  expect(
    rect.left,
    greaterThanOrEqualTo(0.0),
    reason: '${d.name}: clipped on left ($rect)',
  );
  expect(
    rect.right,
    lessThanOrEqualTo(d.logicalSize.width + 0.5),
    reason: '${d.name}: clipped on right ($rect)',
  );
  expect(
    rect.top,
    greaterThanOrEqualTo(d.paddingTop - 0.5),
    reason: '${d.name}: overlaps top status bar ($rect)',
  );
  expect(
    rect.bottom,
    lessThanOrEqualTo(d.logicalSize.height - d.paddingBottom + 0.5),
    reason: '${d.name}: overlaps bottom system nav bar ($rect)',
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
    Get.put(OnboardingController()..mode.value = AppMode.pro);
  });

  tearDown(() {
    mockAuthRepo.dispose();
    Get.reset();
  });

  for (final d in _devices) {
    group(d.name, () {
      testWidgets('ProfileScreen fits without overflow or nav-bar overlap', (tester) async {
        tester.view.physicalSize = d.logicalSize * 2.0;
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(_wrap(d, const ProfileScreen()));
        await tester.pump(const Duration(milliseconds: 50));

        _expectInSafeBounds(
          tester,
          find.text(AppStrings.profileSwitchToBasicMode),
          d,
        );
        _expectInSafeBounds(
          tester,
          find.text(AppStrings.signOutLabel),
          d,
        );
        _expectInSafeBounds(
          tester,
          find.text(AppStrings.profileCreditsBilling),
          d,
        );
      });

      testWidgets('ModeScreen fits both Basic and Pro choices inside safe bounds', (tester) async {
        tester.view.physicalSize = d.logicalSize * 2.0;
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrap(
            d,
            ModeScreen(
              onPro: () {},
              onBasic: () {},
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 1100));

        _expectInSafeBounds(tester, find.bySemanticsLabel('Basic Mode'), d);
        _expectInSafeBounds(tester, find.bySemanticsLabel('Pro Mode'), d);
      });

      testWidgets('LanguageScreen rows and Continue fit inside safe bounds', (tester) async {
        tester.view.physicalSize = d.logicalSize * 2.0;
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrap(
            d,
            LanguageScreen(initial: AppLanguage.english, onChosen: (_) {}),
          ),
        );
        await tester.pump(const Duration(seconds: 2));

        _expectInSafeBounds(tester, find.bySemanticsLabel('English'), d);
        _expectInSafeBounds(tester, find.bySemanticsLabel('Urdu'), d);
        _expectInSafeBounds(tester, find.text('Continue'), d);
      });

      testWidgets('ReligionScreen grid fits inside safe bounds', (tester) async {
        tester.view.physicalSize = d.logicalSize * 2.0;
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrap(
            d,
            ReligionScreen(onChosen: (_) {}),
          ),
        );
        await tester.pump(const Duration(seconds: 2));

        _expectInSafeBounds(tester, find.bySemanticsLabel('Hindu'), d);
        _expectInSafeBounds(tester, find.bySemanticsLabel('All'), d);
        _expectInSafeBounds(tester, find.bySemanticsLabel('Continue'), d);
      });

      testWidgets('GetStartedScreen CTA fits inside safe bounds', (tester) async {
        tester.view.physicalSize = d.logicalSize * 2.0;
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrap(
            d,
            GetStartedScreen(onContinue: () {}),
          ),
        );
        await tester.pump(const Duration(seconds: 3));

        _expectInSafeBounds(tester, find.bySemanticsLabel('Get started'), d);
      });
    });
  }
}
