import 'dart:async';

import 'package:craftai_studio_mobile/core/routes/app_routes.dart';
import 'package:craftai_studio_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:craftai_studio_mobile/features/auth/presentation/views/forgot_password_view.dart';
import 'package:craftai_studio_mobile/features/auth/presentation/views/login_view.dart';
import 'package:craftai_studio_mobile/features/auth/presentation/views/signup_view.dart';
import 'package:craftai_studio_mobile/features/studio/presentation/views/create_screen.dart';
import 'package:craftai_studio_mobile/features/studio/presentation/views/result_screen.dart';
import 'package:craftai_studio_mobile/core/design/designer_ai_facade.dart';
import 'package:craftai_studio_mobile/shared/widgets/designer/common.dart';
import 'package:craftai_studio_mobile/features/tools/views/tool_screen.dart';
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
      theme: ThemeData(splashFactory: NoSplash.splashFactory),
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
      getPages: [
        GetPage(name: AppRoutes.login, page: () => const LoginView()),
        GetPage(name: AppRoutes.signup, page: () => const SignupView()),
        GetPage(
          name: AppRoutes.forgotPassword,
          page: () => const ForgotPasswordView(),
        ),
        GetPage(
          name: AppRoutes.home,
          page: () => const Scaffold(body: Text('Home')),
        ),
      ],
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

    testWidgets(
      'Round 2 #1: Password reset clears email, password, and validation errors on LoginView',
      (tester) async {
        configureViewport(tester);
        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(390, 844),
            minTextAdapt: true,
            builder: (_, __) => GetMaterialApp(
              key: UniqueKey(),
              theme: ThemeData(splashFactory: NoSplash.splashFactory),
              defaultTransition: Transition.noTransition,
              initialRoute: AppRoutes.forgotPassword,
              getPages: [
                GetPage(name: AppRoutes.login, page: () => const LoginView()),
                GetPage(
                  name: AppRoutes.forgotPassword,
                  page: () => const ForgotPasswordView(),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Simulate previously entered email & password from LoginView
        controller.emailCtrl.text = 'user@example.com';
        controller.passwordCtrl.text = 'secret123';
        await tester.pumpAndSettle();

        await controller.sendPasswordReset();
        await tester.pumpAndSettle();

        // Returned to LoginView with clean fields and no validation errors
        expect(controller.emailCtrl.text, isEmpty);
        expect(controller.passwordCtrl.text, isEmpty);
        expect(controller.errorMessage.value, isEmpty);
        expect(find.text('Email is required'), findsNothing);
        expect(find.text('Password is required'), findsNothing);
      },
    );

    testWidgets(
      'Round 2 #2 & #3: CreateScreen has back button and keeps prompt unfocused after picking options',
      (tester) async {
        configureViewport(tester);
        await tester.pumpWidget(
          _buildTestApp(
            Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: GestureDetector(
                    onTap: () => Navigator.of(ctx).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const CreateScreen(),
                      ),
                    ),
                    child: const Text('Open Studio'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Studio'));
        await tester.pumpAndSettle();

        // Back button is present
        expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);

        // Focus prompt and type text
        final promptField = find.byType(TextField);
        await tester.tap(promptField);
        await tester.enterText(promptField, 'A futuristic city');
        await tester.pump();
        expect(
          tester.widget<TextField>(promptField).focusNode?.hasFocus,
          isTrue,
        );

        // Open Resolution picker and select '2k'
        await tester.tap(find.text('Resolution'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('2k'));
        await tester.pumpAndSettle();

        // Prompt field remains unfocused after returning from picker
        expect(
          tester.widget<TextField>(promptField).focusNode?.hasFocus ?? false,
          isFalse,
        );

        // Back button pops back to previous screen
        await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
        await tester.pumpAndSettle();
        expect(find.text('Open Studio'), findsOneWidget);
      },
    );

    testWidgets(
      'Edit Image: Prompt text field renders a visible border that highlights on focus',
      (tester) async {
        configureViewport(tester);
        await tester.pumpWidget(
          _buildTestApp(const ToolScreen(tool: AppTool.edit)),
        );
        await tester.pumpAndSettle();

        final textFieldFinder = find.byType(TextField);
        expect(textFieldFinder, findsOneWidget);

        final boxFinder = find.ancestor(
          of: textFieldFinder,
          matching: find.byType(AnimatedContainer),
        );
        expect(boxFinder, findsOneWidget);

        final unfocusedDecoration =
            tester.widget<AnimatedContainer>(boxFinder).decoration
                as BoxDecoration;
        expect(unfocusedDecoration.border, isNotNull);

        await tester.tap(textFieldFinder);
        await tester.pumpAndSettle();

        final focusedDecoration =
            tester.widget<AnimatedContainer>(boxFinder).decoration
                as BoxDecoration;
        expect(focusedDecoration.border, isNotNull);
        expect(focusedDecoration.border, isNot(equals(unfocusedDecoration.border)));
      },
    );

    testWidgets(
      'Round 3 #1 & #2: ResultScreen uses AppBackButton aligned to first line of multiline title',
      (tester) async {
        configureViewport(tester);
        final job = GenJob(
          1,
          GenRequest(
            model: ModelCatalog.auto,
            prompt: 'Swap my face',
            width: 720,
            height: 1280,
            seed: 1,
          ),
          const GenSettings(
            resolution: '9:16 · High Resolution Ultra Detail Mode',
            aspect: '9:16',
            style: 'Realistic',
            hasReference: true,
          ),
        );

        await tester.pumpWidget(_buildTestApp(ResultScreen(job: job)));
        await tester.pump();

        final backBtn = find.byType(AppBackButton);
        expect(backBtn, findsOneWidget);

        final titleText = find.textContaining('9:16 · High Resolution');
        expect(titleText, findsOneWidget);

        // Back button top is near the top of the header row (aligned with first line,
        // not shifted down to the vertical center of a tall multiline title)
        final backRect = tester.getRect(backBtn);
        final titleRect = tester.getRect(titleText);
        expect(backRect.top, lessThan(titleRect.top));
        expect((titleRect.top - backRect.top).abs(), lessThanOrEqualTo(16));
      },
    );

    testWidgets(
      'Round 3 #3: LoginView keyboard Done only dismisses keyboard; Sign In button submits & dismisses',
      (tester) async {
        configureViewport(tester);
        await tester.pumpWidget(_buildTestApp(const LoginView()));
        await tester.pumpAndSettle();

        final emailField = find.widgetWithText(TextFormField, 'you@example.com');
        final passwordField = find.widgetWithText(TextFormField, '••••••••');

        await tester.enterText(emailField, 'user@example.com');
        await tester.enterText(passwordField, 'secret123');
        await tester.pumpAndSettle();

        // Focus password field and press keyboard Done
        await tester.tap(passwordField);
        await tester.pump();
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        // Done must NOT trigger sign-in
        expect(mockRepo.signInCalls, 0);

        // Re-focus password field, then explicitly tap Sign In button
        await tester.tap(passwordField);
        await tester.pump();
        await tester.tap(find.text('Sign In'));
        await tester.pumpAndSettle();

        expect(mockRepo.signInCalls, 1);
      },
    );
  });
}
