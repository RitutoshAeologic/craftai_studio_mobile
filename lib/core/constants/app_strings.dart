class AppStrings {
  static const String appName = "CraftAI Studio";
  static const String appTagline = "Create, Remix & Monetize AI Visuals";
  static const String tabExplore = "Explore";
  static const String tabStudio = "Studio";
  static const String tabLibrary = "Library";
  static const String tabWallet = "Wallet";
  static const String tabProfile = "Profile";

  // Studio & Creation
  static const String studioTitle = "Creation Studio";
  static const String quickStarterTemplates = "Quick Starter Templates";
  static const String promptInputHint = "Describe your scene or tap a starter template above...";
  static const String btnCopilot = "Copilot";
  static const String btnEnhance = "Enhance";
  static const String btnAiEdit = "AI Edit";
  static const String consistentCharacterTitle = "Consistent Character & References";
  static const String defaultCharacterName = "Aria Stark (3-Angle Face Lock)";
  static const String studioControls = "Studio Controls";
  static const String aiModelTitle = "Image Model";
  static const String batchCount = "Batch Count";
  static const String seedLock = "Seed Lock";
  static const String seedLocked = "Locked (🔒)";
  static const String seedRandom = "Random";
  static const String aspectRatioTitle = "Aspect Ratio";
  static const String resolutionTitle = "Resolution";
  static const String btnGenerate = "Generate";
  static const String credits = "Credits";
  static const String cr = "Cr";
  static const String generatingOnGpu = "Generating on GPU...";
  static const String processingGpuTask = "Processing GPU task...";
  static const String queuedInWorker = "Queued in worker";
  static const String generationCompleted = "Generation Completed ✨";
  static const String generationCompletedSub = "Asset ready in library. Tap \"Refine in Chat\" to customize.";
  static const String btnRefineInChat = "Refine in Chat";
  static const String magicPromptEnhanced = "Magic Prompt Enhanced ✨";
  static const String magicPromptEnhancedSub = "Studio tokens and optics injected via AI";
  static const String aiEditActivated = "AI Edit Activated ✨";
  static const String aiEditActivatedSub = "Subject locked: only clothing, background & lighting will adjust";
  static const String insufficientCredits = "Insufficient Credits";
  static const String insufficientCreditsMsg = "Please top up your wallet to continue.";
  static const String referenceAdded = "Reference Added";
  static const String referenceAddedMsg = "Image loaded as style/pose reference";
  static const String templateLoadedSuffix = "Loaded";
  static const String templateAppliedMsg = "Template prompt applied. Tap Generate or customize below.";
  static const String remixLoaded = "Prompt Loaded for Remix";

  // Copilot Chat Screen
  static const String copilotTitle = "Prompt Copilot";
  static const String copilotSubtitle = "Conversational Refinement Mode";
  static const String refinesSuffix = "Refines";
  static const String activeBasePromptTitle = "Active Base Prompt";
  static const String noPromptSet = "No prompt set";
  static const String copilotInputHint = 'e.g. "rain add karo, lighting dark karo"';
  static const String btnGenerateWithRefined = "Generate With Refined Prompt";
  static const String btnGenerateWithRefinedShort = "Generate Now";
  static const String btnUseInStudio = "Use in Studio";
  static const String promptAppliedToStudio = "Prompt Applied to Studio 🎨";
  static const String promptAppliedToStudioSub = "Prompt copied to Studio. Adjust settings or tap Generate.";
  static const String refinementCapReached = "Refinement Cap Reached";
  static const String refinementCapReachedMsg = "Free prompt refinement limit reached for this session. Tap 'Generate Image' to commit changes.";
  static const String copilotWelcomeEmpty = "Hello! Tell me what changes you want to make, or tap any 1-click action chip below.";
  static const String copilotWelcomeLoaded = "Active prompt loaded. Tell me what to modify (e.g. 'add rain', 'make it darker'), or tap a quick chip.";

  // Quick Action Chips
  static const String chipChangeBackground = "Change Background";
  static const String chipChangeTheme = "Change Theme";
  static const String chipStudioLighting = "Studio Lighting";
  static const String chipUpscale4k = "Upscale 4K";

  // Delta Tags & Labels
  static const String addedPrefix = "Added:";
  static const String removedPrefix = "Removed:";
  static const String toolAppliedSuccess = "Tool applied! Subject foreground preserved.";

  // Reference Upload & Validation
  static const String addReferencePhoto = "Add Reference";
  static const String referencePhotos = "Reference Photos (Max 3)";
  static const String promptEmptyError = "Please describe your scene before generating.";
  static const String promptRequired = "Prompt Required";
  static const String charLimitExceeded = "Prompt exceeds 500 character limit.";
  static const String faceLockActive = "Face-Lock Active (Tier 1)";
  static const String selectSampleReference = "Select Reference Photo";
  static const String uploadFromDevice = "Upload from Device (Max 10MB)";
  static const String retry = "Retry";
  static const String dismiss = "Dismiss";

  // AI Prompt Tool Selection
  static const String aiPromptEngineTitle = "AI Prompt Assistant";
  static const String selectAiPromptEngine = "Select AI Prompt Tool";
  static const String promptEngineGroq = "Groq LPU (Qwen 2.5)";
  static const String promptEngineGemini = "Gemini 2.5 Flash";
  static const String promptEngineClaude = "Claude 3.5 Sonnet";
  static const String promptEngineGpt = "GPT-4o Mini";
  static const String promptEngineGroqDesc = "Sub-second LPU speed";
  static const String promptEngineGeminiDesc = "Creative & multimodal";
  static const String promptEngineClaudeDesc = "Photoreal master prompter";
  static const String promptEngineGptDesc = "Balanced diffusion syntax";

  // Explore Details, Monetization & Downloads
  static const String remixFeeLabel = "Remix Fee";
  static const String creatorRoyaltyCutLabel = "Creator Royalty Cut";
  static const String remixWithMyPhotoLabel = "Remix with My Photo";
  static const String remixLabLabel = "Remix Lab";
  static const String likesStatLabel = "Likes";
  static const String downloadsStatLabel = "Downloads";
  static const String trendingStatLabel = "Trending";
  static const String photoPermissionRequired =
      "Photo library permission is required to save to gallery.";
  static const String downloadDataError = "Could not download image data.";
  static const String savedToGallerySuccess = "Saved to your gallery";
  static const String downloadedToGallerySuccess = "Downloaded to your gallery";
  static const String saveToGalleryError = "Couldn't save to the gallery. Please try again.";

  // Library & Collections
  static const String libraryCollectionsTab = "Collections";
  static const String libraryCreationsTab = "Creations";
  static const String newCollection = "New Collection";
  static const String createCollection = "Create Collection";
  static const String noCollectionsSubtitle =
      "No collections yet.\nSave posts from Explore to organize them here.";
  static const String publishToExplore = "Publish to Explore";
  static const String unlock4kLabel = "4K Unlock";

  // Social Share Sheet & Basic Mode
  static const String shareLabel = "Share";
  static const String shareYourImage = "Share your picture";
  static const String shareYourVideo = "Share your video";
  static const String shareWhatsApp = "WhatsApp";
  static const String shareInstagram = "Instagram";
  static const String shareFacebook = "Facebook";
  static const String shareMore = "More";
  static const String shareNotInstalledSuffix = " isn’t installed on this phone.";
  static const String sharePhotoPermissionSuffix = "Allow adding to Photos in Settings to share to ";
  static const String shareFailedPrefix = "Couldn’t share: ";
  static const String shareUnavailableOnDevice =
      "Direct sharing is not supported on this device yet.";
  static const String basicHomeTab = "Home";
  static const String basicLibraryTab = "Library";
  static const String basicCreateImageTab = "Create Image";
  static const String basicCreateVideoTab = "Create Video";
  static const String basicSuggestionsTitle = "Suggestions";
  static const String basicThemeStyleTitle = "Theme style";
  static const String basicModeLabel = "Basic Mode";
  static const String proModeLabel = "Pro Mode";
  static const String cancel = "Cancel";
  static const String post = "Post";

  // Profile Screen
  static const String backLabel = "Back";
  static const String signOutLabel = "Sign Out";
  static const String profileBasicPlan = "Basic Plan";
  static const String profileCreditsBilling = "Craft AI Credits & Billing";
  static const String profileRecharge = "Recharge";
  static const String profileMenuProfile = "Profile";
  static const String profileMenuGeneral = "General";
  static const String profileMenuTerms = "Terms of Service";
  static const String profileMenuPrivacy = "Privacy Policy";
  static const String profileMenuRefund = "Refund";
  static const String profileSwitchToProMode = "Switch to Pro Mode";
  static const String profileSwitchToBasicMode = "Switch to Basic Mode";
  static const String profileComingSoonSuffix = " is coming soon";
}

