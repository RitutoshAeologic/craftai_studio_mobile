# Pro Mode Regression & New-Flow Loophole Audit Brief

## 1. Context
- **Repository:** `craftai_studio_mobile` (branch `feat/designer-ui-adoption`)
- **Architecture Change:** The app was split from a single flow (no modes) into **Basic** (limited/templated flow) and **Pro** (all old features wired to Supabase and the backend).
- **Selective Port (Not a Direct Merge):** Designer updates come from a separate repo/zip that uses local/mock logic, but were **not** directly merged. Instead, they were selectively ported via an AI-assisted comparison and implementation plan (*CraftAI Studio — Production Adoption, Scale & Sync Implementation Plan*, Phases 1–3 completed), intentionally excluding local JSON/AI/credit mocks (`user_posts.dart`, `post_stats.dart`, `credits.dart`, `library_store.dart`).
- **Audit Goal:** Verify both (1) **Pro mode regressions** against `ecd7624` and (2) **loopholes, edge cases, and `rules.md` violations** inside the newly implemented flows (Basic, Onboarding, Native Share, Localization, Profile refactor) — do not assume designer flows or other-dev ports are bug-free.

### Intentional Changes & Known Pending Items
*(Do not flag the **design choice** itself as a regression, **but DO flag** if its implementation has bugs, leaks, or violates `rules.md`.)*
- **Explicit column projection:** Replacing `.select('*')` on `explore_prompts` (excluding `prompt_embedding`, `prompt_cipher`, `cipher_iv`) is intentional — only flag if a required Pro UI/model field was dropped.
- **Prompt DRM & authoritative backend:** `scene_prompt` and `choices[*].prompt` are intentionally hidden from clients; `POST /api/v1/generation/dispatch` resolves `template_id` + `choice_id` prompts/costs server-side.
- **Onboarding & Splash:** `OnboardingController.resetModeForSignIn()` on sign-in/sign-up/sign-out (so users choose Basic/Pro after signing in) and `SplashView`/`SplashGate` deferred `_showChild` + post-frame `logo_animation.mp4` init are intentional.
- **Profile & Localization:** `ProfileScreen` was intentionally refactored to a non-scrolling `ScreenUtil` layout with a live Basic/Pro mode switch; `AppTranslations` (`en`, `hi`, `pa`, `ur`) wired via `GetMaterialApp` / `Get.updateLocale`.
- **Local BasicCompose:** `BasicCompose` (388×514) intentionally runs locally in Basic mode with zero repeat egress.
- **Already-known pending items (out of scope):** (1) Uploading compressed WebP/720p MP4 template assets to the Supabase `templates` bucket (local bundled assets remain fallback); (2) filtering `BasicHomeScreen` / `ExploreScreen` templates by `OnboardingController.religions`; (3) iOS `CraftShare` wiring in `ios/Runner/AppDelegate.swift` (only Android `ShareHelper.kt` + `FileProvider` is included).

---

## 2. Reference Commits
- **Pre-mode Baseline:** `ecd7624` — `chore(release): update bundle id com.aeologic.craftaistudio, targetSdk 36, and iOS export compliance`
- **Target (`HEAD`):** `7332f06` — `Pure UI Adoption & Native Share Supabase Schema, Query Optimization & Backend Sync`
- *(Note: `0bfd8b9` on `features/LLM_integration` is the earlier pre-designer-UI baseline, listed only for context — the Basic/Pro split audit scope is `ecd7624..7332f06`.)*
- **Companion Backend/Supabase Context (from plan):** `011_dynamic_templates_and_taxonomy.sql` applied live (`categories` extended with `app_mode`, `cover_image_url`, `religion_tags`, `language_codes`; `app_templates` + `v_public_templates` created); FastAPI updated with `GET /api/v1/categories`, `GET /api/v1/templates`, and `template_id`/`choice_id` support on `POST /api/v1/generation/dispatch`.

---

## 3. Changed Files (`git diff --stat ecd7624..HEAD`)
```text
 android/app/src/main/AndroidManifest.xml           |   18 +-
 .../com/aeologic/craftaistudio/MainActivity.kt     |   20 +-
 .../com/aeologic/craftaistudio/ShareHelper.kt      |   52 +
 android/app/src/main/res/xml/share_paths.xml       |    4 +
 assets/google_fonts/Inter-Bold.ttf                 |  Bin 0 -> 326444 bytes
 assets/google_fonts/Inter-Medium.ttf               |  Bin 0 -> 325280 bytes
 assets/icons/lang_arrow.svg                        |    5 +
 assets/icons/lang_circle.svg                       |    3 +
 assets/icons/nav_home.svg                          |    4 +
 assets/icons/nav_home_alt.svg                      |    3 +
 assets/images/basic/add_circle.svg                 |    9 +
 assets/images/basic/add_plus.svg                   |    6 +
 assets/images/basic/avatar_1.png                   |  Bin 0 -> 23692 bytes
 assets/images/basic/avatar_2.png                   |  Bin 0 -> 18787 bytes
 assets/images/basic/avatar_big.png                 |  Bin 0 -> 92756 bytes
 assets/images/basic/card_hanuman.jpg               |  Bin 0 -> 209029 bytes
 assets/images/basic/card_khatu.jpg                 |  Bin 0 -> 312736 bytes
 assets/images/basic/card_prewedding.jpg            |  Bin 0 -> 254730 bytes
 assets/images/basic/create_avatar.png              |  Bin 0 -> 35650 bytes
 assets/images/basic/creator_circle.svg             |    3 +
 assets/images/basic/heart.svg                      |    7 +
 assets/images/basic/heart_circle.svg               |    5 +
 assets/images/basic/preset_realistic.png           |  Bin 0 -> 8987 bytes
 assets/images/basic/remove_circle.svg              |    9 +
 assets/images/basic/remove_plus.svg                |    6 +
 assets/images/basic/remove_red.svg                 |    3 +
 assets/images/basic/search_white.svg               |    8 +
 assets/images/basic/theme_ai_trending.png          |  Bin 0 -> 45701 bytes
 assets/images/basic/theme_birthday.png             |  Bin 0 -> 39875 bytes
 assets/images/basic/theme_love.png                 |  Bin 0 -> 41632 bytes
 assets/images/basic/theme_prewedding.png           |  Bin 0 -> 43274 bytes
 assets/images/basic/theme_valentine.png            |  Bin 0 -> 43937 bytes
 assets/images/mode/arrow.svg                       |    5 +
 assets/images/mode/button_circle.svg               |    3 +
 assets/images/mode/top_ellipse.svg                 |    3 +
 assets/images/onboarding/cta_arrow.svg             |    5 +
 assets/images/onboarding/cta_circle.svg            |   22 +
 assets/images/onboarding/emblem.png                |  Bin 0 -> 40420 bytes
 assets/images/onboarding/o_34b8b.jpg               |  Bin 0 -> 117362 bytes
 assets/images/onboarding/o_3e35d.jpg               |  Bin 0 -> 90002 bytes
 assets/images/onboarding/o_4f3d3.jpg               |  Bin 0 -> 125073 bytes
 assets/images/onboarding/o_51f61.jpg               |  Bin 0 -> 239799 bytes
 assets/images/onboarding/o_5d22e.jpg               |  Bin 0 -> 171640 bytes
 assets/images/onboarding/o_66648.jpg               |  Bin 0 -> 82506 bytes
 assets/images/onboarding/o_6b6d5.jpg               |  Bin 0 -> 142752 bytes
 assets/images/onboarding/o_88d2f.jpg               |  Bin 0 -> 95554 bytes
 assets/images/onboarding/o_97d4d.jpg               |  Bin 0 -> 209470 bytes
 assets/images/onboarding/o_9c048.jpg               |  Bin 0 -> 86536 bytes
 assets/images/onboarding/o_a2514.jpg               |  Bin 0 -> 198929 bytes
 assets/images/onboarding/o_aac2c.jpg               |  Bin 0 -> 209572 bytes
 assets/images/onboarding/o_b0fb4.jpg               |  Bin 0 -> 147812 bytes
 assets/images/onboarding/o_bff51.jpg               |  Bin 0 -> 85349 bytes
 assets/images/onboarding/o_df769.jpg               |  Bin 0 -> 159352 bytes
 assets/images/onboarding/o_f3dd5.jpg               |  Bin 0 -> 157453 bytes
 assets/images/religion/all.svg                     |   16 +
 assets/images/religion/buddhist.svg                |   16 +
 assets/images/religion/check.svg                   |    5 +
 assets/images/religion/check_circle.svg            |   22 +
 assets/images/religion/christian.svg               |   11 +
 assets/images/religion/full/all.svg                |   16 +
 assets/images/religion/full/buddhist.svg           |   16 +
 assets/images/religion/full/christian.svg          |   11 +
 assets/images/religion/full/islam.svg              |   16 +
 assets/images/religion/full/jain.svg               |   28 +
 assets/images/religion/full/sikh.svg               |   16 +
 assets/images/religion/hindu.svg                   |   30 +
 assets/images/religion/hindu_selected.svg          |   30 +
 assets/images/religion/islam.svg                   |   16 +
 assets/images/religion/jain.svg                    |   28 +
 assets/images/religion/sikh.svg                    |   16 +
 assets/images/religion/tile_mask.svg               |    3 +
 assets/videos/basic_hanuman.mp4                    |  Bin 0 -> 5654134 bytes
 lib/core/constants/app_dimens.dart                 |   10 +
 lib/core/constants/app_strings.dart                |   39 +
 lib/core/design/craft_theme.dart                   |    4 +
 lib/core/localization/app_translations.dart        |  151 ++
 lib/core/routes/app_pages.dart                     |    4 +-
 lib/core/utils/share_service.dart                  |   51 +
 .../presentation/controllers/auth_controller.dart  |   10 +
 .../auth/presentation/views/splash_view.dart       |   13 +-
 .../basic/controllers/template_controller.dart     |   78 ++
 .../basic/data/template_remote_datasource.dart     |  268 ++++
 lib/features/basic/models/app_template_model.dart  |  202 +++
 lib/features/basic/services/basic_compose.dart     |  247 ++++
 lib/features/basic/services/image_utils.dart       |  182 +++
 lib/features/basic/services/media_info.dart        |   60 +
 lib/features/basic/views/basic_create_screen.dart  | 1480 ++++++++++++++++++++
 lib/features/basic/views/basic_home_screen.dart    | 1065 ++++++++++++++
 lib/features/basic/views/basic_library_screen.dart |  480 +++++++
 lib/features/basic/views/basic_shell.dart          |   72 +
 lib/features/basic/views/basic_text_layers.dart  |  622 ++++++++
 .../datasources/explore_remote_datasource.dart     |    5 +-
 .../explore/views/post_details_screen.dart         |    1 -
 .../controllers/onboarding_controller.dart         |  109 ++
 .../onboarding/models/onboarding_options.dart      |   37 +
 .../onboarding/views/get_started_screen.dart       |  826 +++++++++++
 lib/features/onboarding/views/language_screen.dart |  627 +++++++++
 lib/features/onboarding/views/mode_screen.dart     |  293 ++++
 .../onboarding/views/onboarding_flow_view.dart     |  150 ++
 lib/features/onboarding/views/religion_screen.dart |  916 ++++++++++++
 .../studio/presentation/views/result_screen.dart   |   10 +-
 lib/main.dart                                      |   14 +-
 lib/shared/widgets/designer/back_swipe.dart        |  156 +++
 lib/shared/widgets/designer/bottom_bar.dart        |  189 +++
 lib/shared/widgets/designer/common.dart            |    8 +
 lib/shared/widgets/designer/profile_route.dart     |    2 +-
 lib/shared/widgets/designer/profile_screen.dart    |  416 +++---
 lib/shared/widgets/designer/share_sheet.dart       |  285 ++++
 lib/shared/widgets/designer/splash_gate.dart       |  352 ++---
 pubspec.lock                                       |   40 +-
 pubspec.yaml                                       |    4 +
 test/features/basic/template_controller_test.dart  |  114 ++
 test/smoke/designer_qa_smoke_test.dart             |   42 +
 test/smoke/responsive_layout_test.dart             |  227 +++
 114 files changed, 9875 insertions(+), 485 deletions(-)
```

---

## 4. Audit Instructions for Next AI
Restrict the audit strictly to the files listed in Section 3 (comparing `ecd7624..7332f06` via `git diff ecd7624..7332f06 -- <file>`, plus newly added Dart/Kotlin/XML files), skipping the known intentional/pending items in Section 1 unless actually broken.

### Part A — Pro Mode Regressions (`ecd7624..7332f06`)
Prioritize the modified shared/Pro/core/routing/config files first:
`lib/main.dart`, `lib/core/routes/app_pages.dart`, `lib/features/auth/presentation/controllers/auth_controller.dart`, `lib/features/auth/presentation/views/splash_view.dart`, `lib/features/explore/data/datasources/explore_remote_datasource.dart`, `lib/features/explore/views/post_details_screen.dart`, `lib/features/studio/presentation/views/result_screen.dart`, `lib/shared/widgets/designer/bottom_bar.dart`, `lib/shared/widgets/designer/common.dart`, `lib/shared/widgets/designer/profile_route.dart`, `lib/shared/widgets/designer/profile_screen.dart`, `lib/shared/widgets/designer/splash_gate.dart`.

Check specifically for:
- **(a) Supabase/API calls overwritten by local/mock state:** Verify no local/mock stores (`user_posts`, `post_stats`, `credits`, `library_store`, hardcoded designer lists) or client-side credit/prompt logic leaked into Pro or shared widgets.
- **(b) Basic mode limits leaking into Pro:** Verify mode gating, `resetModeForSignIn()`, navigation/shell routing (`HomeShellView` vs `BasicShell`), Profile mode switcher, and `OnboardingController` defaults do not cap, trap, or hide Pro features/controllers.
- **(c) Dropped UI/props/routes/payloads:** Verify `explore_remote_datasource.dart`'s explicit column projection covers every field read by `ExploreCardModel.fromJson` in Pro; check for removed callbacks, broken `GetPage` routes, dropped splash/auth/profile wiring (e.g., `Sign Out` loader, live wallet credits, `Recharge` route, `BackSwipe` edge conflicts), missing actions on `post_details_screen.dart` / `result_screen.dart`, or altered request/response payloads.

### Part B — New-Flow Loopholes & `rules.md` Compliance
Audit across **all** new and modified files in Section 3 (especially `lib/features/basic/**`, `lib/features/onboarding/**`, `lib/core/localization/**`, `lib/core/utils/share_service.dart`, `android/.../ShareHelper.kt`, `share_paths.xml`, and `lib/shared/widgets/designer/**`):

- **(d) Flow Loopholes, Security & Runtime Edge Cases:**
  - *Auth/Onboarding traps:* Reaching `BasicShell`/`HomeShellView` without auth or valid mode, broken Android back / `PopScope` / `BackSwipe` loops, stale user/template/mode state after `signOut` or account switch, cold-start vs warm-resume.
  - *Trust boundary & DRM:* Client sending raw `scene_prompt` or `credit_cost`, bypassing credit preflight or backend moderation, exposing hidden/private templates.
  - *Lifecycle & concurrency:* Missing double-tap/in-flight locks (generate, share, save, mode switch), missing `mounted` checks after `await`, undisposed controllers/timers/streams (`VideoPlayerController`, `AnimationController`, `TextEditingController`, `ScrollController`).
  - *Error, empty & offline states:* Silent `catch (_) {}` swallowing errors, stuck loading spinners, null/malformed JSON crashes, missing retry paths when `TemplateRemoteDataSource` or `BasicCompose` fails.
  - *Permissions, memory & native share:* Direct `ImagePicker`/`Gal`/camera/storage calls bypassing `AppPermissionHelper`, leaked temp files after compose/share, overly broad `FileProvider` `share_paths.xml`, unbounded image decoding / OOM risks in `basic_compose.dart` / `image_utils.dart`.
  - *Scale & billing hazards:* Accidental `SELECT *`, N+1 queries inside loops, network calls triggered inside `build()`, unthrottled search/filter requests, heavy bundled video (`assets/videos/basic_hanuman.mp4`, ~5.6 MB) memory/disposal handling.
- **(e) `rules.md` & Repo Convention Violations:**
  - First check if `rules.md` exists in the repo root (and inspect it) to verify compliance across all new/modified code.
  - Hardcoded user-facing strings (bypassing `AppStrings` / `AppTranslations` `.tr`), hardcoded colors/magic spacing/radii (bypassing `AppColors` / `craft_theme.dart` / `AppDimens`), duplicated widgets instead of reusing `lib/shared/widgets/designer/`.
  - Localization parity (`en`, `hi`, `pa`, `ur` in `app_translations.dart` — missing keys, text overflow with longer Hindi/Punjabi strings, RTL layout behavior for `ur`).
  - Architecture & DI boundaries (direct Supabase/HTTP calls inside `views/` instead of controller/repository/datasource, ad-hoc navigation vs `AppPages`/`AppRoutes`, `Get.find<T>()` without guaranteed registration in `main.dart`).
  - Business logic tangled inside large UI files (`basic_create_screen.dart` 1480 lines, `basic_home_screen.dart` 1065 lines, `religion_screen.dart` 916 lines, `get_started_screen.dart` 826 lines) or unguarded `setState`.
- **(f) Plan-vs-Code Verification (Do Not Trust Summary Blindly):**
  - Verify key claims directly in code: explicit column projection actually removed `.select('*')`, `resetModeForSignIn()` actually runs on all 3 auth paths (sign-in, sign-up, sign-out), `ProfileScreen` non-scrolling layout does not clip/overflow on small screens (e.g., 360×780 with 3-button nav), and `TemplateController` behaves cleanly offline/empty.

### Output Format
- Group findings by `(a)`–`(f)` with: **File & line/symbol**, **Severity** (`P0` Crash/Security/Blocker, `P1` Broken Flow/Bug, `P2` Rule/Convention Violation, `P3` Low/Cleanup), **Evidence**, and **Minimal Fix**.
- Tag each item as **Confirmed in code** vs **Needs manual/runtime QA**.
- Also report status/root cause for all 13 items in **Section 5**.

---

## 5. Reported Issues to Review & Fix (13 Items)

### Auth
1. `[ ]` **Login keyboard dismiss:** Tapping the Login button must close the keyboard (`FocusScope.of(context).unfocus()` / `FocusManager.instance.primaryFocus?.unfocus()`).

### Home, Search & Basic Mode
2. `[ ]` **Home "View all" button:** Not working / unresponsive on Home.
3. `[ ]` **Static template details from Search:** Opening template details from Search shows static/hardcoded data instead of the selected dynamic template.
4. `[ ]` **Basic mode search scope:** In Basic mode, search results must be limited to Basic items only (do not leak Pro/all-mode items).
5. `[ ]` **Search bar scroll animation distortion:** On scrolling, the search bar should be either fully visible or collapsed to just a button — leaving a scroll mid-way leaves the animation distorted (needs snapping/clamped state).
6. `[ ]` **Basic mode theme style row:** In Basic mode, the Theme Style row must **not** be shown — display **only Trending** ones.
7. `[ ]` **Theme style selection empty toast:** Selecting a template from the Theme Style row shows a message with inverted commas only (e.g., empty/missing title/name interpolation).

### Studio / Image Generation
8. `[ ]` **Halted generation timer:** The elapsed timer during image generation appears halted.
9. `[ ]` **Back during generation / stuck loading button:** Pressing back while generating must stop/cancel generation (currently the button remains stuck in a loading state); selecting another prompt/image and returning to the studio screen also leaves the button stuck in a loading state.

### Library
10. `[ ]` **Failed image empty entry:** When image generation fails, an empty/broken entry is still submitted and shown in Library — failed generations must not appear as saved entries.
11. `[ ]` **Delete progress indicator:** When deleting an image in Library, show a loader or status message indicating deletion is in progress (plus disable repeat taps).
12. `[ ]` **Save to gallery error:** Saving an image to the gallery from Library shows an error.

### Global UX
13. `[ ]` **Snackbar queueing:** Clicking something multiple times queues repeated snackbars — show only one snackbar at a time (dismiss/replace existing or debounce; no queue).

For each item above, include in the audit report: **Status** (`Reproduced in code` / `Already fixed` / `Needs runtime check`), **Root cause (file & line)**, and **Minimal fix** (noting whether it affects Basic, Pro, or both).
