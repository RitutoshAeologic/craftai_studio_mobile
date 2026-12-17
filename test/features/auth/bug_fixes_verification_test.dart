import 'dart:async';

import 'package:craftai_studio_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:craftai_studio_mobile/features/auth/presentation/views/login_view.dart';
import 'package:craftai_studio_mobile/features/auth/presentation/views/signup_view.dart';
import 'package:craftai_studio_mobile/shared/widgets/image_upload_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../mocks/mock_auth_repository.dart';

Widget _buildTestApp(Widget home) {
  return ScreenUtilInit(
    designSize: const Size(390, 844),
    minTextAdapt: true,
    builder: (_, __) => GetMaterialApp(
      key: UniqueKey(),
      builder: (context, widget) {
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: ImageUploadOverlay(
            child: widget ?? const SizedBox.shrink(),
          ),
        );
      },
      home: home,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockAuthRepository mockRepo;
  late AuthController controller;

  setUp(() {
    Get.testMode = true;
    mockRepo = MockAuthRepository();
    controller = AuthController(repository: mockRepo);
    Get.put<AuthController>(controller);
  });

  tearDown(() {
    ImageUploadTracker.isUploading.value = false;
    mockRepo.dispose();
    Get.reset();
  });

  void configureViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  group('Bug Fixes & UI/UX Verification', () {
    testWidgets(
      'SignupView: Entering Display Name does NOT trigger errors in Email, Password, or Confirm Password',
      (tester) async {
        configureViewport(tester);
        await tester.pumpWidget(_buildTestApp(const SignupView()));
        await tester.pumpAndSettle();

        final displayNameField =
            find.widgetWithText(TextFormField, 'Your creator name');
        await tester.enterText(displayNameField, 'Jane Doe');
        await tester.pumpAndSettle();

        expect(find.text('Email is required'), findsNothing);
        expect(find.text('Password is required'), findsNothing);
        expect(find.text('Please confirm your password'), findsNothing);
      },
    );

    testWidgets(
      'SignupView: Password hint text and Confirm Password mismatch message match spec',
      (tester) async {
        configureViewport(tester);
        await tester.pumpWidget(_buildTestApp(const SignupView()));
        await tester.pumpAndSettle();

        expect(
          find.widgetWithText(
            TextFormField,
            'Password should be at least 6 characters.',
          ),
          findsOneWidget,
        );

        final passwordField = find.byType(TextFormField).at(2);
        final confirmField = find.byType(TextFormField).at(3);

        await tester.enterText(passwordField, 'secret123');
        await tester.enterText(confirmField, 'different');
        await tester.pumpAndSettle();

        expect(find.text('Password does not match.'), findsOneWidget);
        expect(find.text('Passwords do not match'), findsNothing);
      },
    );

    testWidgets(
      'LoginView: Password visibility IconButton disables ripple effect',
      (tester) async {
        configureViewport(tester);

        await tester.pumpWidget(_buildTestApp(const LoginView()));
        await tester.pumpAndSettle();

        final loginEyeBtn = tester.widget<IconButton>(
          find.ancestor(
            of: find.byIcon(Icons.visibility_outlined),
            matching: find.byType(IconButton),
          ),
        );
        expect(loginEyeBtn.splashColor, Colors.transparent);
        expect(loginEyeBtn.highlightColor, Colors.transparent);
        expect(loginEyeBtn.style?.splashFactory, NoSplash.splashFactory);

        // Verify toggle still works
        await tester.tap(find.byIcon(Icons.visibility_outlined));
        await tester.pumpAndSettle();
        expect(controller.isPasswordVisible.value, isTrue);
      },
    );

    testWidgets(
      'SignupView: Password visibility IconButtons disable ripple effect',
      (tester) async {
        configureViewport(tester);

        await tester.pumpWidget(_buildTestApp(const SignupView()));
        await tester.pumpAndSettle();

        final signupEyeBtns = tester.widgetList<IconButton>(
          find.ancestor(
            of: find.byIcon(Icons.visibility_outlined, skipOffstage: false),
            matching: find.byType(IconButton, skipOffstage: false),
          ),
        );
        expect(signupEyeBtns.length, 2);
        for (final btn in signupEyeBtns) {
          expect(btn.splashColor, Colors.transparent);
          expect(btn.highlightColor, Colors.transparent);
          expect(btn.style?.splashFactory, NoSplash.splashFactory);
        }
      },
    );

    testWidgets(
      'Keyboard dismissal: Tapping outside an input field unfocuses it without blocking buttons',
      (tester) async {
        configureViewport(tester);
        var buttonTapped = false;
        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);

        await tester.pumpWidget(
          _buildTestApp(
            Scaffold(
              body: Column(
                children: [
                  const SizedBox(height: 40),
                  TextField(key: const Key('input_field'), focusNode: focusNode),
                  const SizedBox(height: 40),
                  const Text('Empty area'),
                  const SizedBox(height: 40),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      splashFactory: NoSplash.splashFactory,
                    ),
                    onPressed: () => buttonTapped = true,
                    child: const Text('Action'),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('input_field')));
        await tester.pump();
        expect(focusNode.hasFocus, isTrue);

        // Tap outside on empty area -> unfocuses
        await tester.tap(find.text('Empty area'));
        await tester.pump();
        expect(focusNode.hasFocus, isFalse);

        // Re-focus and tap button -> button still fires
        await tester.tap(find.byKey(const Key('input_field')));
        await tester.pump();
        expect(focusNode.hasFocus, isTrue);
        await tester.tap(find.text('Action'));
        await tester.pump();
        expect(buttonTapped, isTrue);
      },
    );

    testWidgets(
      'ImageUploadOverlay: Displays loader while uploading, hides on completion/error, and blocks duplicate uploads',
      (tester) async {
        configureViewport(tester);
        await tester.pumpWidget(
          _buildTestApp(const Scaffold(body: Center(child: Text('Menu')))),
        );
        await tester.pumpAndSettle();

        expect(find.byType(CircularProgressIndicator), findsNothing);

        final completer = Completer<String>();
        var callCount = 0;

        // First upload starts
        final firstFuture = ImageUploadTracker.run(() {
          callCount++;
          return completer.future;
        });

        await tester.pump();
        expect(ImageUploadTracker.active, isTrue);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text('Uploading photo...'), findsOneWidget);

        // Duplicate upload while first is in progress is blocked
        final duplicateResult = await ImageUploadTracker.run(() async {
          callCount++;
          return 'duplicate';
        });
        expect(duplicateResult, isNull);
        expect(callCount, 1);

        // Complete first upload -> loader hides
        completer.complete('done');
        expect(await firstFuture, 'done');
        await tester.pump();
        expect(ImageUploadTracker.active, isFalse);
        expect(find.byType(CircularProgressIndicator), findsNothing);

        // Failure case -> loader still hides
        await expectLater(
          ImageUploadTracker.run(() async {
            throw Exception('Upload failed');
          }),
          throwsException,
        );
        await tester.pump();
        expect(ImageUploadTracker.active, isFalse);
        expect(find.byType(CircularProgressIndicator), findsNothing);
      },
    );
  });
}
