# CraftAI Studio Mobile — UI Adoption QA & Flow Diff Guide

**Branch:** `feat/designer-ui-adoption` (branched from `features/LLM_integration`)  
**Backend:** `http://130.210.0.250/api/v1` (Oracle Cloud VM, unchanged)  
**Purpose:** Help QA & developers test every user flow after adopting the designer UI (`Craft AI App`), compare **Before vs After**, and quickly spot any remaining flow/feature mismatches.

---

## 1. Before vs After Architecture Summary

| Area | Before (`features/LLM_integration`) | After (`feat/designer-ui-adoption`) | Status / Notes |
|---|---|---|---|
| **App Entry & Splash** | `SplashView` static icon + 2.2s delay | `SplashGate` plays `assets/videos/logo_animation.mp4` + `"CraftAI"` wordmark + `SplashEntrance` staggered reveal | Auth-aware: authenticated → `HomeShellView`; signed out → `LoginView` |
| **Auth Screens** | `LoginView`, `SignupView`, `ForgotPasswordView` (old theme) | Restyled with `CraftAuthScaffold`, `GlowBackground`, `GlassBox`, `CraftAuthField`, `BrandPill` | Uses existing `AuthController` validation & Supabase Auth |
| **Navigation Shell** | `HomeShellView` with 5-tab bar + `ExpandableNavigationFab` | Designer `HomeShellView`: 2-tab `NavPill` (`Explore` / `Library`) + jelly `CreateFab` + `CreateMenu` | All core GetX controllers registered permanently in `main.dart` |
| **Explore Feed** | `ExploreFeedView` (`ExploreController.filteredCards`) | Designer `ExploreScreen` + `MasonryFeed` + `FeedCard` (long-press radial menu) | Wired to `ExploreController.filteredCards`, `setCategory`, `setModel`, `setSearchQuery`, `toggleLike` |
| **Save / Collections** | `SaveToCollectionSheet` (`CollectionController`) | `handlePostAction(PostAction.save)` opens `SaveToCollectionSheet` | **Check:** `LibraryScreen` "Saved" tab still reads `SavedPosts.instance` (local) rather than `CollectionController.collections` |
| **Post Details & Remix** | `ExploreImageDetailView` (Remix Fee, Creator Royalty, Remix with My Photo, Like, Bookmark) | Designer `PostDetailsScreen` (Hero transition, Save, Like, Use Prompt) | **Mismatch:** Remix Fee / Creator Royalty Cut / "Remix with My Photo" UI is not yet surfaced in `PostDetailsScreen` |
| **Create Studio** | `CreationStudioView` (Batch count, Seed lock, Prompt Engine picker, Copilots, Starter templates) | Designer `CreateScreen` (Image/Video toggle, `PolishBorder`/`PolishText`, Style, Resolution, Aspect, Engine) | Wired via `designer_ai_facade.dart` to `StudioController.enhancePrompt()`, `generateVisual()`, `catalogModels` |
| **Generation Result** | Inline result + `StudioImageEditActionsSheet` | Designer `ResultScreen` (`GenerationOrb` + `GlassOrb` + `RetroPrint` reveal + `BeforeAfter` slider) | Downloads output to temp PNG + adds to `LibraryStore` |
| **AI Tools** | `AiToolsView` + 10 dedicated tool views (`MagicGrab`, `ObjectEraser`, `Colorizer`, `AiExpand`, `ProductDetail`, etc.) | Designer `ToolScreen` (`Edit Image`, `Remove Background`, `AI Backgrounds`, `Marketing Poster`, `Upscale 4K`) | **Mismatch:** `Magic Grab`, `Object Eraser`, `Photo Colorizer`, `AI Expand`, `Product Detail` are not in `CreateMenu` yet |
| **Library** | `CloudLibraryView` (My Creations + Collections + 4K Download Unlock + Publish to Explore) | Designer `LibraryScreen` (`Saved` + `Generated` tabs) | Synced `LibraryController.myCreations` & `deleteCreation()`. **Mismatch:** `Publish to Explore` & `4K Unlock` paywall UI not yet wired |
| **Profile & Wallet** | `ProfileView` + `WalletView` | Designer `ProfileScreen` (`ProfileRoute` hero morph) | Live name/email (`AuthController`), live credits (`WalletController`), `Recharge` → `AppRoutes.wallet`, `Sign Out` → `AuthController.signOut()` with loader |

---

## 2. Step-by-Step QA Test Checklist

### A. Launch, Splash & Auth
1. **Cold start (Signed Out):**
   - Verify `logo_animation.mp4` plays smoothly on pure black with corner glows and `"CraftAI"` wordmark, then transitions to `LoginView`.
2. **Validation & Errors:**
   - Tap `Sign In` with empty/invalid email or short password → verify inline red validation errors (`#FF8A8A`) appear.
   - Enter wrong password → verify `CraftAuthErrorBanner` displays Supabase error.
   - Test `Create account` (`SignupView`) and `Forgot password?` (`ForgotPasswordView`).
3. **Cold start (Signed In):**
   - Verify `SplashGate` hands over directly to `HomeShellView` with staggered `SplashEntrance` animations and **no** `"XController not found"` exceptions.

### B. Explore, Search & Collections
1. **Remote Feed:**
   - Verify `ExploreScreen` loads cards from `ExploreController.filteredCards` (network URLs via `FeedPostImage`), not only local assets.
2. **Filters & Search:**
   - Test `Category`, `Trending` (Sort), and `Models` dropdown chips + `SearchScreen` hero transition.
3. **Long-Press & Post Details:**
   - Long-press a `FeedCard` → test `Like`, `Save`, and `Generate`.
   - Tap `Save` → verify `SaveToCollectionSheet` opens and saves to Supabase `CollectionController`.

### C. Create Studio, Prompt Polish & Result
1. **Prompt Polish:**
   - Type an idea (e.g. `"cyberpunk cat"`) → tap **Polish** → verify `StudioController.enhancePrompt()` runs (no `"Idea Required"` bug) and `PolishText` reveals the refined prompt.
2. **Image Generation:**
   - Tap **Generate** → verify `ResultScreen` opens with `GenerationOrb` + `GlassOrb`, calls `StudioController.generateVisual()`, and reveals the generated image.
   - Test with a **Reference Photo** attached (`isImageEditMode = true`).

### D. AI Tools
- Open `CreateFab` → test **Remove Background**, **AI Backgrounds**, **Marketing Poster**, **Upscale 4K**, and **Edit Image**.
- Verify `BeforeAfter` slider works on **Upscale 4K**.

### E. Library, Profile & Sign Out
1. **Library:** Verify generated images from `LibraryController.myCreations` (`https://` URLs) render and `Delete` removes them.
2. **Profile & Wallet:** Tap top-right avatar → verify `ProfileRoute` hero morph, live credits, `Recharge` → `WalletView`, and `Sign Out` shows the loading spinner and returns to `LoginView`.

---

## 3. Known Remaining Gaps to Fix Next
1. **`LibraryScreen` Saved Tab:** Wire to `CollectionController.collections` (folders) instead of only `SavedPosts.instance`.
2. **`PostDetailsScreen` Monetization:** Add Remix Fee, Creator Royalty Cut, and "Remix with My Photo" actions from `ExploreImageDetailView`.
3. **`LibraryScreen` Actions:** Wire `Publish to Explore` and `4K Download Unlock` paywall sheet.
4. **Extra AI Tools:** Expose `Magic Grab`, `Object Eraser`, `Photo Colorizer`, `AI Expand`, and `Product Detail` in `CreateMenu` or a "More Tools" section.
5. **Trending Ideas:** Move `trendingIdeas` from `designer_catalog.dart` to Supabase remote config.
