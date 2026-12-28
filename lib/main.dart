import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'core/design/craft_theme.dart';
import 'core/design/design_scale.dart';
import 'core/localization/app_translations.dart';
import 'core/routes/app_pages.dart';
import 'core/routes/app_routes.dart';
import 'core/constants/app_strings.dart';
import 'core/services/network_service.dart';
import 'core/services/supabase_service.dart';
import 'core/theme/theme_controller.dart';
import 'features/auth/presentation/controllers/auth_controller.dart';
import 'features/explore/controllers/explore_controller.dart';
import 'features/library/controllers/collection_controller.dart';
import 'features/library/controllers/library_controller.dart';
import 'features/onboarding/controllers/onboarding_controller.dart';
import 'features/profile/controllers/profile_controller.dart';
import 'features/shell/controllers/shell_controller.dart';
import 'features/studio/data/repositories/studio_repository_impl.dart';
import 'features/studio/domain/repositories/i_studio_repository.dart';
import 'features/studio/presentation/controllers/studio_controller.dart';
import 'features/tools/controllers/tools_controller.dart';
import 'features/wallet/controllers/wallet_controller.dart';
import 'shared/widgets/image_upload_overlay.dart';
import 'shared/widgets/offline_banner.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final themeController = Get.put(ThemeController(), permanent: true);
  final onboardingController = Get.put(OnboardingController(), permanent: true);

  // Initialize core services and preferences in parallel so runApp() is never
  // blocked by sequential I/O on the native splash screen.
  await Future.wait([
    SupabaseService.initialize(),
    Get.putAsync<NetworkService>(
      () => NetworkService().init(),
      permanent: true,
    ),
    themeController.loadSavedTheme(),
    onboardingController.loadSavedPreferences(),
  ]);

  // Register core launch controllers eagerly and defer feature controllers
  // via lazyPut(fenix: true) so frame-1 / SplashGate video stays stutter-free.
  Get.put<IStudioRepository>(StudioRepositoryImpl(), permanent: true);
  Get.put(ShellController(), permanent: true);
  Get.put(StudioController(), permanent: true);
  Get.put(LibraryController(), permanent: true);
  Get.put(ExploreController(), permanent: true);
  Get.put(AuthController(), permanent: true);

  Get.lazyPut<CollectionController>(() => CollectionController(), fenix: true);
  Get.lazyPut<ToolsController>(() => ToolsController(), fenix: true);
  Get.lazyPut<WalletController>(() => WalletController(), fenix: true);
  Get.lazyPut<ProfileController>(() => ProfileController(), fenix: true);

  runApp(const CraftAIStudioApp());
}

class CraftAIStudioApp extends StatelessWidget {
  const CraftAIStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(390, 844),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) {
        final savedLang = Get.find<OnboardingController>().language.value?.code;
        return GetMaterialApp(
          title: AppStrings.appName,
          debugShowCheckedModeBanner: false,
          translations: AppTranslations(),
          locale: Get.locale ?? Locale(savedLang ?? 'en'),
          fallbackLocale: const Locale('en'),
          theme: buildAppTheme(),
          darkTheme: buildAppTheme(),
          themeMode: ThemeMode.dark,
          initialRoute: AppRoutes.splash,
          getPages: AppPages.pages,
          defaultTransition: Transition.fadeIn,
          transitionDuration: const Duration(milliseconds: 250),
          builder: (context, widget) {
            return Directionality(
              textDirection: TextDirection.ltr,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
                child: DesignScale(
                  child: ImageUploadOverlay(
                    child: OfflineBannerOverlay(
                      child: widget ?? const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
