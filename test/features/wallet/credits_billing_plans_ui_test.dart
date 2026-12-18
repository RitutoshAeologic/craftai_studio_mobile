import 'package:craftai_studio_mobile/core/routes/app_pages.dart';
import 'package:craftai_studio_mobile/features/wallet/views/credits_billing_view.dart';
import 'package:craftai_studio_mobile/features/wallet/views/plans_view.dart';
import 'package:craftai_studio_mobile/shared/widgets/designer/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

Widget _buildTestApp(Widget home) {
  return ScreenUtilInit(
    designSize: const Size(390, 844),
    minTextAdapt: true,
    builder: (_, __) => GetMaterialApp(
      key: UniqueKey(),
      theme: ThemeData(splashFactory: NoSplash.splashFactory),
      getPages: AppPages.pages,
      home: home,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void configureViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  group('Credits & Billing and Choose a Plan UI Screens', () {
    testWidgets('CreditsBillingView renders all sections and navigates to PlansView', (tester) async {
      configureViewport(tester);
      await tester.pumpWidget(_buildTestApp(const CreditsBillingView()));
      await tester.pumpAndSettle();

      expect(find.byType(AppBackButton), findsOneWidget);
      expect(find.text('Credits & Billing'), findsOneWidget);
      expect(find.text('Available credits'), findsOneWidget);
      expect(find.text('240'), findsOneWidget);
      expect(find.text('Basic Plan'), findsOneWidget);
      expect(find.text('Renews on 10 Jan 2027'), findsOneWidget);

      expect(find.text('Buy credits'), findsOneWidget);
      expect(find.text('100'), findsOneWidget);
      expect(find.text('500'), findsOneWidget);
      expect(find.text('1,500'), findsOneWidget);
      expect(find.text('Popular'), findsOneWidget);

      expect(find.text('Current plan'), findsOneWidget);
      expect(find.text('Payment method'), findsOneWidget);
      expect(find.text('Visa •••• 4242'), findsOneWidget);
      expect(find.text('Billing history'), findsOneWidget);
      expect(find.text('Recent transactions'), findsOneWidget);
      expect(find.text('500 credits · 02 Dec'), findsOneWidget);
      expect(find.text('100 credits · 14 Nov'), findsOneWidget);
      expect(find.text('Recharge Now'), findsOneWidget);

      // Select another credit pack
      await tester.tap(find.text('1,500'));
      await tester.pumpAndSettle();

      // Tapping Current plan navigates to Choose a Plan
      await tester.tap(find.text('Current plan'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a Plan'), findsOneWidget);
    });

    testWidgets('PlansView renders all plans and updates CTA on selection', (tester) async {
      configureViewport(tester);
      await tester.pumpWidget(_buildTestApp(const PlansView()));
      await tester.pumpAndSettle();

      expect(find.byType(AppBackButton), findsOneWidget);
      expect(find.text('Choose a Plan'), findsOneWidget);
      expect(
        find.text('Pick the plan that fits how you create. Upgrade or cancel anytime.'),
        findsOneWidget,
      );

      expect(find.text('Basic'), findsOneWidget);
      expect(find.text('Free'), findsOneWidget);
      expect(find.text('Current'), findsOneWidget);
      expect(find.text('Pro'), findsOneWidget);
      expect(find.text('\$12'), findsOneWidget);
      expect(find.text('Popular'), findsOneWidget);
      expect(find.text('Studio'), findsOneWidget);
      expect(find.text('\$29'), findsOneWidget);

      // Default selected is Pro -> Upgrade to Pro
      expect(find.text('Upgrade to Pro'), findsOneWidget);

      // Tap Studio -> CTA updates to Upgrade to Studio
      await tester.tap(find.text('Studio'));
      await tester.pumpAndSettle();
      expect(find.text('Upgrade to Studio'), findsOneWidget);

      // Tap Basic -> CTA updates to Current Plan
      await tester.tap(find.text('Basic'));
      await tester.pumpAndSettle();
      expect(find.text('Current Plan'), findsOneWidget);
    });
  });
}
