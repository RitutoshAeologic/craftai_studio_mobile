import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:craftai_studio_mobile/shared/utils/reference_image_uploader.dart';
import 'package:craftai_studio_mobile/shared/widgets/image_upload_overlay.dart';
import 'package:craftai_studio_mobile/core/constants/app_colors.dart';
import 'package:craftai_studio_mobile/core/constants/app_strings.dart';
import 'package:craftai_studio_mobile/data/models/explore_card_model.dart';
import 'package:craftai_studio_mobile/data/models/character_model.dart';
import 'package:craftai_studio_mobile/features/shell/controllers/shell_controller.dart';
import 'package:craftai_studio_mobile/features/library/controllers/library_controller.dart';
import 'package:craftai_studio_mobile/features/wallet/widgets/wallet_top_up_sheet.dart';
import '../../domain/models/ai_model_item.dart';
import '../../domain/models/structured_prompt_metadata.dart';
import '../../domain/repositories/i_studio_repository.dart';
import '../../domain/failures/studio_failure.dart';
import '../../data/repositories/studio_repository_impl.dart';
import '../views/prompt_chat_copilot_view.dart';
import '../widgets/studio_error_sheet.dart';
import '../widgets/studio_prompt_inspector_sheet.dart';
import 'package:craftai_studio_mobile/core/services/supabase_service.dart';
import 'package:craftai_studio_mobile/core/services/network_service.dart';
import 'package:craftai_studio_mobile/core/network/api_client.dart';
import 'package:craftai_studio_mobile/core/utils/app_logger.dart';
import 'package:dio/dio.dart';

/// [StudioController] is the central brain of the MeiGen creative canvas.
///
/// Core Responsibilities:
/// - Manages user creative state (prompt text, aspect ratio, resolution, model selection)
/// - Handles reference photo selection and zero-retention ephemeral privacy uploads
/// - Connects to LLM prompt expanders ([enhancePrompt] via Gemini, Groq, Claude)
/// - Implements Subject-Lock prompt synthesis for character consistency
/// - Orchestrates generation dispatch, WebSocket progress tracking, and [LibraryController] persistence
class StudioController extends GetxController with WidgetsBindingObserver {
  final IStudioRepository _repository;

  StudioController({IStudioRepository? repository})
      : _repository = repository ??
            (Get.isRegistered<IStudioRepository>()
                ? Get.find<IStudioRepository>()
                : StudioRepositoryImpl());

  /// Text controller managing the prompt input field.
  final TextEditingController promptController = TextEditingController();
  StreamSubscription? _progressSubscription;
  RealtimeChannel? _jobRealtimeChannel;
  String? _activeTaskId;
  double _activeTaskCost = 0.0;

  /// Number of images to generate concurrently (default 1).
  final RxInt batchCount = 1.obs;

  /// Whether the diffusion seed should remain locked across successive generations.
  final RxBool isSeedLocked = false.obs;
  final RxInt seedValue = 42.obs;

  /// Target aspect ratio for generation ('1:1', '9:16', '16:9', '4:5', 'Auto').
  final RxString selectedAspectRatio = '1:1'.obs;

  /// Target image resolution tier ('HD', '2K', '4K').
  final RxString selectedResolution = '2K'.obs;

  /// Currently selected diffusion model ('auto' recommended, or a model_key).
  final RxString selectedModel = 'auto'.obs;

  /// Whether backend LLM prompt enhancement should run on dispatch
  /// (automatically forced false on curated Trending Template remixes).
  final RxBool enhancePromptOnDispatch = false.obs;

  /// Live model catalog from `GET /api/v1/models`, seeded with offline fallback models.
  final RxList<AiModelItem> catalogModels = AiModelItem.defaultSeedCatalog.obs;
  final RxBool isLoadingModels = false.obs;

  /// Currently selected LLM for prompt expansion ('gemini', 'groq', 'claude', 'gpt4').
  final RxString selectedPromptEngine = 'gemini'.obs;

  /// Available prompt engineering LLM engines with speed and quality descriptors.
  final List<Map<String, String>> availablePromptEngines = const [
    {
      'id': 'gemini',
      'name': 'Gemini 2.5 Flash',
      'desc': 'Rich visual semantics & optics',
      'icon': '♊',
      'badge': 'Creative',
    },
    {
      'id': 'groq',
      'name': 'Groq LPU (Llama 3.3)',
      'desc': 'Ultra-fast sub-second generation',
      'icon': '⚡',
      'badge': '<0.3s',
    },
    {
      'id': 'claude',
      'name': 'Claude 3.5 Sonnet',
      'desc': 'Photorealistic master prompter',
      'icon': '🧠',
      'badge': 'Photoreal',
    },
    {
      'id': 'gpt4',
      'name': 'GPT-4o Mini',
      'desc': 'Balanced diffusion syntax',
      'icon': '🤖',
      'badge': 'Balanced',
    },
  ];

  /// Updates the active LLM engine used for the "✨ Enhance" Magic Wand feature.
  void setPromptEngine(String id) {
    if (isBusy) return;
    selectedPromptEngine.value = id;
  }

  /// List of local file paths or remote Supabase URLs used as reference photos.
  final RxList<String> referenceImages = <String>[].obs;

  /// Attribution ID if this creation was remixed from a community prompt card.
  final RxnString remixedFromPromptId = RxnString();

  /// Currently locked character consistency profile (if active).
  final Rxn<CharacterModel> selectedCharacter = Rxn<CharacterModel>();

  /// Whether the creative canvas is currently editing an existing image (image-to-image).
  final RxBool isImageEditMode = false.obs;

  /// Remaining free image-to-image edit attempts (starts with 5 free attempts per user specification).
  final RxInt freeEditAttemptsRemaining = 5.obs;

  /// Indicates whether generation is actively in-flight.
  final RxBool isGenerating = false.obs;

  /// Indicates whether prompt enhancement is actively in-flight (prevents double-tap spam).
  final RxBool isEnhancing = false.obs;

  /// Indicates if a zero-token background removal is in-flight.
  final RxBool isRemovingBackground = false.obs;

  /// Unified state indicator: true if ANY heavy processing task is active in Studio.
  /// Used to block conflicting tasks, disable interactive inputs, and prevent race conditions.
  bool get isBusy => isGenerating.value || isEnhancing.value || isRemovingBackground.value;

  /// Real-time progress percentage (0 - 100) streamed from backend worker.
  final RxInt generationProgress = 0.obs;

  /// Descriptive human-readable generation phase message (e.g. "Queued in worker").
  final RxString generationPhase = ''.obs;

  /// Latest user-facing error message when generation fails.
  final RxnString lastErrorMessage = RxnString();

  /// Live character count of the active prompt text.
  final RxInt promptLength = 0.obs;

  /// 1. What user typed (raw draft captured before AI enhancement)
  final RxString userTypedPrompt = ''.obs;

  /// 2. What Gemini refined (AI master prompt + negative prompt tokens)
  final RxString geminiRefinedPrompt = ''.obs;
  final RxString geminiNegativePrompt = ''.obs;
  final RxString geminiModelUsed = ''.obs;
  final Rxn<StructuredPromptMetadata> activeStructuredMetadata = Rxn<StructuredPromptMetadata>();

  /// 3. What is sent for image generation (exact diffusion payload)
  final RxString lastDispatchedPrompt = ''.obs;
  final RxString lastDispatchedModel = ''.obs;
  final RxString lastDispatchedDimensions = ''.obs;

  /// Currently selected starter template title (null if custom prompt or none selected).
  final RxnString selectedStarterTemplate = RxnString();

  /// The most recently generated image URL (displayed in-studio hero reveal card).
  final RxnString lastGeneratedImageUrl = RxnString();

  /// Whether the hero result view is currently showing in the Studio.
  final RxBool showResultHero = false.obs;

  /// Active visual style preset (e.g., 'Realistic Photo', '3D Cartoon', 'Anime / Manga', etc.)
  final RxString selectedStylePreset = 'Realistic Photo'.obs;

  /// Curated visual style presets for zero-typing 1-tap aesthetic direction (Pinterest/PromptHero tier)
  final List<Map<String, dynamic>> visualStyles = const [
    {
      'name': 'Realistic Photo',
      'subtitle': '8K DSLR Optics',
      'category': 'Photorealism',
      'iconName': 'camera',
      'gradientStart': 0xFF1E2022,
      'gradientEnd': 0xFF3B3E42,
      'prompt': 'A majestic royal lion wearing an ornate golden crown, dramatic studio lighting, 8k resolution',
      'promptSuffix': ', professional 8k photography, 85mm portrait lens, ultra-detailed textures, realistic lighting',
      'aspectRatio': '1:1',
    },
    {
      'name': '3D Cartoon',
      'subtitle': 'Cute Claymation',
      'category': '3D Render',
      'iconName': '3d',
      'gradientStart': 0xFF9A3412,
      'gradientEnd': 0xFFEA580C,
      'prompt': 'Adorably cute 3D Pixar style anime chef cooking magical glowing pancakes in cozy kitchen',
      'promptSuffix': ', cute 3D animation style, Pixar inspired, soft clay render, ambient occlusion, bright vibrant colors',
      'aspectRatio': '1:1',
    },
    {
      'name': 'Anime / Manga',
      'subtitle': 'Makoto Shinkai',
      'category': 'Anime',
      'iconName': 'anime',
      'gradientStart': 0xFF4C1D95,
      'gradientEnd': 0xFF7C3AED,
      'prompt': 'Enchanted fairytale castle surrounded by glowing cherry blossoms and waterfalls, fantasy art',
      'promptSuffix': ', Makoto Shinkai anime aesthetic, cel shaded, expressive eyes, vibrant detailed background',
      'aspectRatio': '9:16',
    },
    {
      'name': 'Cyberpunk Neon',
      'subtitle': 'Blade Runner 2049',
      'category': 'Cyberpunk',
      'iconName': 'neon',
      'gradientStart': 0xFF0E7490,
      'gradientEnd': 0xFF0284C7,
      'prompt': 'A cute cyber kitten with glowing neon goggles sitting on a Tokyo rooftop in rain',
      'promptSuffix': ', cyberpunk aesthetic, glowing neon lights, rain reflections, futuristic tech, dramatic volumetric fog',
      'aspectRatio': '9:16',
    },
    {
      'name': 'Cinematic Art',
      'subtitle': '35mm Film Grain',
      'category': 'Photorealism',
      'iconName': 'film',
      'gradientStart': 0xFF78350F,
      'gradientEnd': 0xFFB45309,
      'prompt': 'Sleek luxury flying sports car gliding through futuristic sky clouds at golden sunset',
      'promptSuffix': ', cinematic movie still, anamorphic widescreen, atmospheric lighting, Hollywood blockbuster composition',
      'aspectRatio': '16:9',
    },
    {
      'name': 'Oil Painting',
      'subtitle': 'Textured Canvas',
      'category': 'Character',
      'iconName': 'paint',
      'gradientStart': 0xFF312E81,
      'gradientEnd': 0xFF4338CA,
      'prompt': 'Classical Renaissance oil painting portrait of an ethereal noblewoman, visible brush strokes, textured canvas, dramatic chiaroscuro',
      'promptSuffix': ', classical Renaissance oil painting, rich visible brush strokes, textured canvas, dramatic chiaroscuro',
      'aspectRatio': '4:5',
    },
  ];

  /// Fun surprise prompts for non-typing / illiterate users.
  final List<Map<String, String>> surprisePrompts = const [
    {
      'title': 'Royal Golden Lion',
      'icon': '🦁',
      'prompt': 'A majestic royal lion wearing an ornate golden crown, dramatic studio lighting, 8k resolution',
      'style': 'Realistic Photo',
      'ratio': '1:1',
    },
    {
      'title': 'Neon Cyberpunk Cat',
      'icon': '🐱',
      'prompt': 'A cute cyber kitten with glowing neon goggles sitting on a Tokyo rooftop in rain',
      'style': 'Cyberpunk Neon',
      'ratio': '9:16',
    },
    {
      'title': 'Cute 3D Anime Chef',
      'icon': '🧑‍🍳',
      'prompt': 'Adorably cute 3D Pixar style anime chef cooking magical glowing pancakes in cozy kitchen',
      'style': '3D Cartoon',
      'ratio': '1:1',
    },
    {
      'title': 'Futuristic Flying Car',
      'icon': '🏎️',
      'prompt': 'Sleek luxury flying sports car gliding through futuristic sky clouds at golden sunset',
      'style': 'Cinematic Art',
      'ratio': '16:9',
    },
    {
      'title': 'Magical Fairytale Castle',
      'icon': '🏰',
      'prompt': 'Enchanted fairytale castle surrounded by glowing cherry blossoms and waterfalls, fantasy art',
      'style': 'Anime / Manga',
      'ratio': '9:16',
    },
    {
      'title': 'Gourmet Chocolate Cake',
      'icon': '🍰',
      'prompt': 'Delicious luxury Belgian chocolate lava cake with fresh raspberries and powdered sugar, food photography',
      'style': 'Realistic Photo',
      'ratio': '4:5',
    },
    {
      'title': 'Renaissance Noble Portrait',
      'icon': '🎨',
      'prompt': 'Classical Renaissance oil painting portrait of an ethereal noblewoman, visible brush strokes, textured canvas, dramatic chiaroscuro',
      'style': 'Oil Painting',
      'ratio': '4:5',
    },
  ];

  int _surpriseIndex = 0;

  Future<void> _fetchDynamicLlmConfig() async {
    try {
      final res = await _repository.fetchLlmConfig();
      if (res.data != null) {
        final active = res.data!['active_provider'] as String?;
        if (active != null && active.isNotEmpty) {
          selectedPromptEngine.value = active;
          AppLogger.i('Dynamic LLM provider hot-reloaded: $active', tag: 'STUDIO_CONFIG');
        }
      }
    } catch (_) {}
  }

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _fetchDynamicLlmConfig();
    fetchAvailableModels();
    promptController.addListener(() {
      promptLength.value = promptController.text.length;

      final currentText = promptController.text.trim();
      Map<String, String>? match;
      for (final t in starterTemplates) {
        if ((t['prompt'] ?? '').trim() == currentText) {
          match = t;
          break;
        }
      }
      selectedStarterTemplate.value = match?['title'];

      // If user typed, modified, or replaced the prompt text after enhancement,
      // disarm the stale enhanced prompt so the new prompt is sent for generation.
      if (geminiRefinedPrompt.value.isNotEmpty && currentText != userTypedPrompt.value) {
        geminiRefinedPrompt.value = '';
        geminiNegativePrompt.value = '';
        geminiModelUsed.value = '';
        activeStructuredMetadata.value = null;
      }
    });
  }

  final List<String> aspectRatios = const ['Auto', '1:1', '9:16', '16:9', '4:5'];
  final List<String> resolutions = const ['HD', '2K', '4K'];

  final List<Map<String, String>> starterTemplates = const [
    {
      'title': 'Cyberpunk Ronin',
      'icon': '⚡',
      'prompt': 'Cyberpunk ronin standing in neon rain, volumetric lighting, reflective wet asphalt, 8k',
    },
    {
      'title': 'Cinematic Portrait',
      'icon': '📸',
      'prompt': 'Editorial studio portrait, 85mm f/1.4 lens, Rembrandt lighting, photorealistic textures',
    },
    {
      'title': 'Anime Dreamscape',
      'icon': '🌸',
      'prompt': 'Makoto Shinkai aesthetic, golden hour clouds, floating islands, anime scenery, masterpiece',
    },
    {
      'title': '3D Isometric',
      'icon': '🎮',
      'prompt': 'Cute 3D isometric cyberpunk gaming room, clay render, octane lighting, blender 3d',
    },
  ];

  /// Active Studio task key used to filter compatible models in [StudioModelSheet].
  String get activeStudioTask {
    if (isImageEditMode.value) return 'image_edit';
    if (referenceImages.isNotEmpty || selectedCharacter.value != null) {
      return 'face_lock_remix';
    }
    return 'text_to_image';
  }

  /// Backward-compatible legacy map view of [catalogModels].
  List<Map<String, String>> get availableModels =>
      catalogModels.map((m) => m.toLegacyMap()).toList();

  /// Returns the currently selected [AiModelItem] from [catalogModels].
  AiModelItem get selectedModelItem {
    return catalogModels.firstWhere(
      (m) => m.modelKey == selectedModel.value,
      orElse: () => catalogModels.isNotEmpty
          ? catalogModels.first
          : AiModelItem.defaultSeedCatalog.first,
    );
  }

  /// Whether [model] can be selected for the current Studio task.
  bool isModelSelectable(AiModelItem model) {
    return model.isAvailable && model.supportsTask(activeStudioTask);
  }

  /// Fetches the live model catalog from `GET /api/v1/models`, retaining the
  /// hardcoded [AiModelItem.defaultSeedCatalog] when offline or on cold-start.
  Future<void> fetchAvailableModels() async {
    isLoadingModels.value = true;
    try {
      final res = await _repository.fetchModels();
      final fetched = res.data;
      if (fetched != null && fetched.isNotEmpty) {
        final hasAuto = fetched.any((m) => m.modelKey == 'auto');
        final merged = <AiModelItem>[
          if (!hasAuto) AiModelItem.defaultSeedCatalog.first,
          ...fetched,
        ];
        catalogModels.assignAll(merged);

        // If selected model is no longer available or missing (and not a legacy alias), reset to auto
        final sel = selectedModel.value;
        final isLegacyAlias = sel == 'flux' || sel == 'local';
        final match = merged.firstWhereOrNull((m) => m.modelKey == sel);
        if (!isLegacyAlias && sel != 'auto' && (match == null || !match.isAvailable)) {
          selectedModel.value = 'auto';
        }
      }
    } catch (e) {
      AppLogger.d('Using offline seed model catalog: $e', tag: 'STUDIO_CONFIG');
    } finally {
      isLoadingModels.value = false;
    }
  }

  /// Calculates the total credit cost based on the active diffusion model,
  /// selected resolution (e.g. 4K surcharge), and batch count multiplier.
  /// If in Image Edit Mode and the user has free attempts remaining, cost is 0 Credits (Free Attempt).
  int get calculatedCreditCost {
    if (isImageEditMode.value && freeEditAttemptsRemaining.value > 0) {
      return 0;
    }
    int base = selectedModelItem.creditCost.round();
    if (selectedModel.value == 'gemini' && base <= 2) base = 3;
    if (selectedModel.value == 'chatgpt' && base <= 2) base = 3;
    if (selectedResolution.value == '4K') base += 2;
    return base * batchCount.value;
  }

  /// Sets the active diffusion model key ('auto', 'local_sdxl', 'flux_schnell', etc.).
  void setModel(String modelId) {
    if (isBusy) return;
    final match = catalogModels.firstWhereOrNull((m) => m.modelKey == modelId);
    if (match != null && !isModelSelectable(match)) {
      if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        Get.snackbar(
          'Model Unavailable',
          !match.isAvailable
              ? '${match.displayName} requires an active provider key. Switch to Auto (Recommended).'
              : '${match.displayName} does not support $activeStudioTask mode.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surface,
          colorText: AppColors.accentWarning,
        );
      }
      return;
    }
    selectedModel.value = modelId;
  }

  /// Unified method to apply a creative prompt, style preset, and aspect ratio.
  /// Keeps promptController, selectedStylePreset, selectedAspectRatio,
  /// selectedStarterTemplate, and UI in sync.
  void applyCreativePrompt({
    required String prompt,
    required String style,
    String? ratio,
    String? title,
    bool showSnackbar = false,
  }) {
    promptController.text = prompt;
    selectedStylePreset.value = style;
    if (ratio != null && ratio.isNotEmpty) {
      setAspectRatio(ratio);
    }
    selectedStarterTemplate.value = title;
    if (showSnackbar && !Platform.environment.containsKey('FLUTTER_TEST')) {
      Get.snackbar(
        'Idea Loaded! 💡',
        'Selected "${title ?? style}". Tap "Create Image" to generate!',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.surface,
        colorText: AppColors.primary,
        duration: const Duration(seconds: 2),
      );
    }
  }

  /// Triggers a surprise creative idea for simple / non-typing users.
  void triggerSurpriseMe() {
    if (isBusy) {
      AppLogger.w('Surprise me blocked: Studio is currently busy', tag: 'STUDIO_GEN');
      return;
    }
    HapticFeedback.mediumImpact();
    final item = surprisePrompts[_surpriseIndex % surprisePrompts.length];
    _surpriseIndex++;
    applyCreativePrompt(
      prompt: item['prompt']!,
      style: item['style']!,
      ratio: item['ratio'],
      title: item['title'],
      showSnackbar: true,
    );
  }

  /// Sets the active visual style preset (e.g. Realistic Photo, 3D Cartoon)
  /// and updates the prompt text field with the corresponding creative prompt.
  void selectVisualStyle(Map<String, dynamic> style, {String? customPrompt, bool showSnackbar = false}) {
    if (isBusy) {
      AppLogger.w('Style selection blocked: Studio is currently busy', tag: 'STUDIO_GEN');
      return;
    }
    HapticFeedback.selectionClick();
    final styleName = style['name'] as String? ?? 'Realistic Photo';
    final resolvedPrompt = (customPrompt != null && customPrompt.isNotEmpty)
        ? customPrompt
        : (style['prompt'] as String? ??
            surprisePrompts.firstWhereOrNull((p) => p['style'] == styleName)?['prompt'] ??
            '');
    final ratio = style['aspectRatio'] as String?;
    final title = style['title'] as String? ?? style['subtitle'] as String? ?? styleName;

    applyCreativePrompt(
      prompt: resolvedPrompt,
      style: styleName,
      ratio: ratio,
      title: title,
      showSnackbar: showSnackbar,
    );
  }

  /// Closes the in-studio result hero card
  void closeResultHero() {
    showResultHero.value = false;
  }

  /// Populates the prompt field with a curated starter template prompt,
  /// or deselects it and clears the prompt if the same template is tapped again.
  void selectStarterTemplate(Map<String, String> template) {
    if (isBusy) {
      if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        Get.snackbar(
          'Studio is Busy ⏳',
          'Please wait for the current task to finish before loading a template.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surface,
          colorText: AppColors.primary,
          duration: const Duration(seconds: 2),
        );
      }
      return;
    }

    final title = template['title'] ?? '';
    final prompt = template['prompt'] ?? '';

    // If already selected with the exact same prompt, tap again to deselect & clear
    if (selectedStarterTemplate.value == title &&
        promptController.text.trim() == prompt.trim()) {
      selectedStarterTemplate.value = null;
      promptController.clear();
      if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        Get.snackbar(
          'Template Deselected',
          'Prompt cleared.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surface,
          colorText: AppColors.textSecondary,
          duration: const Duration(seconds: 2),
        );
      }
      return;
    }

    selectedStarterTemplate.value = title;
    promptController.text = prompt;
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      Get.snackbar(
        '${template['icon']} $title ${AppStrings.templateLoadedSuffix.tr}',
        AppStrings.templateAppliedMsg.tr,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.surface,
        colorText: AppColors.primary,
        duration: const Duration(seconds: 2),
      );
    }
  }

  /// Opens the conversational AI prompt refinement copilot modal sheet.
  void openPromptChatCopilot({String? imageUrl}) {
    if (isGenerating.value) {
      Get.snackbar(
        'Generation in Progress ⏳',
        'Copilot will be available right after image generation completes.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.surface,
        colorText: AppColors.primary,
        duration: const Duration(seconds: 2),
      );
      return;
    }
    Get.to(
      () => const PromptChatCopilotView(),
      arguments: {
        'prompt': promptController.text,
        'imageUrl': imageUrl ?? '',
        'aiEngine': selectedPromptEngine.value,
      },
      transition: Transition.downToUp,
    );
  }

  /// Updates the number of images to generate concurrently.
  void setBatchCount(int count) {
    if (isBusy) return;
    batchCount.value = count;
  }

  /// Toggles seed locking for deterministic repeat generations.
  void toggleSeedLock() {
    if (isBusy) return;
    isSeedLocked.value = !isSeedLocked.value;
  }

  /// Updates target aspect ratio ('1:1', '9:16', '16:9', etc.).
  void setAspectRatio(String ratio) {
    if (isBusy) return;
    selectedAspectRatio.value = ratio;
  }

  /// Resolves pixel width & height from aspect ratio string.
  (int, int) resolveVisualDimensions(String ratio) {
    switch (ratio) {
      case '9:16':
        return (768, 1344);
      case '16:9':
        return (1344, 768);
      case '4:5':
        return (896, 1120);
      case '1:1':
      case 'Auto':
      default:
        return (1024, 1024);
    }
  }

  /// Updates target resolution tier ('HD', '2K', '4K').
  void setResolution(String res) {
    if (isBusy) return;
    selectedResolution.value = res;
  }

  /// Adds a local selfie file to the reference photo list.
  ///
  /// Zero-Retention Privacy Note:
  /// The photo remains strictly on the device at 0ms latency.
  /// It is NOT uploaded until the user explicitly hits "Generate".
  void addReferencePhotoFile(File file) {
    if (isBusy) return;

    final validationErr = ReferenceImageUploader.validateFile(file);
    if (validationErr != null) {
      if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        Get.snackbar(
          'Invalid Photo',
          validationErr.message,
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surface,
          colorText: AppColors.accentWarning,
        );
      }
      return;
    }

    if (referenceImages.length < 3) {
      referenceImages.add(file.path);
      Get.snackbar(
        AppStrings.referenceAdded.tr,
        'Photo selected. Ready for generation.',
        borderColor: AppColors.border,
        borderWidth: 1,
        borderRadius: 12,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        duration: const Duration(seconds: 2),
        icon: Icon(Icons.check_circle_outline, color: AppColors.accentSuccess),
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.surface,
        colorText: AppColors.textPrimary,
      );
    }
  }

  /// Adds a remote reference image URL (e.g. from Explore card or web).
  void addReferenceImage(String url) {
    if (isBusy) return;
    if (referenceImages.length < 3) {
      referenceImages.add(url);
      Get.snackbar(
        AppStrings.referenceAdded.tr,
        AppStrings.referenceAddedMsg.tr,
        borderColor: AppColors.border,
        borderWidth: 1,
        borderRadius: 12,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        duration: const Duration(seconds: 2),
        icon: Icon(Icons.check_circle_outline, color: AppColors.accentSuccess),
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.surface,
        colorText: AppColors.textPrimary,
      );
    }
  }

  /// Explicitly uploads a local reference file to Supabase storage.
  Future<void> uploadReferencePhoto(File file) async {
    if (isBusy) return;
    await ImageUploadTracker.run(() async {
      AppLogger.i('Uploading reference photo: ${file.path}', tag: 'STUDIO_UPLOAD');
      final result = await ReferenceImageUploader.uploadReferenceImage(file);
      if (result.url != null) {
        AppLogger.s('Reference photo uploaded successfully: ${result.url}', tag: 'STUDIO_UPLOAD');
        addReferenceImage(result.url!);
      } else if (result.failure != null) {
        AppLogger.e('Reference photo upload failed: ${result.failure!.message}', tag: 'STUDIO_UPLOAD');
        Get.snackbar(
          'Upload Notice',
          result.failure!.message,
          borderColor: AppColors.border,
          borderWidth: 1,
          borderRadius: 12,
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          duration: const Duration(seconds: 3),
          icon: Icon(Icons.warning_amber_rounded, color: AppColors.accentWarning),
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surface,
          colorText: AppColors.accentWarning,
        );
      }
    });
  }

  /// Removes a reference photo at the specified index from the active set.
  void removeReferenceImage(int index) {
    if (isBusy) return;
    if (index >= 0 && index < referenceImages.length) {
      referenceImages.removeAt(index);
    }
  }

  /// Removes background of a reference photo at [index] using zero-token local CPU rembg.
  Future<void> removeBackgroundFromReference(int index) async {
    if (isBusy) return;
    if (index < 0 || index >= referenceImages.length) return;
    final target = referenceImages[index];

    isRemovingBackground.value = true;
    try {
      String remoteUrl = target;
      if (!target.startsWith('http')) {
        Get.snackbar(
          'Processing Photo',
          'Preparing reference image for background removal...',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surface,
          colorText: AppColors.textPrimary,
          duration: const Duration(seconds: 2),
        );
        final upRes = await ReferenceImageUploader.uploadReferenceImage(File(target));
        if (upRes.url == null) {
          throw Exception(upRes.failure?.message ?? 'Failed to upload photo');
        }
        remoteUrl = upRes.url!;
      }

      Get.snackbar(
        '✂️ Removing Background',
        'Removing background...',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.surface,
        colorText: AppColors.primary,
        duration: const Duration(seconds: 2),
      );

      final result = await _repository.removeBackground(imageUrl: remoteUrl);
      if (result.data != null && result.data!.isNotEmpty) {
        referenceImages[index] = result.data!;
        Get.snackbar(
          '✂️ Background Removed!',
          'Transparent PNG cutout ready and applied to reference.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surface,
          colorText: AppColors.accentSuccess,
          duration: const Duration(seconds: 3),
        );
      } else {
        throw Exception(result.failure?.message ?? 'Background removal failed');
      }
    } catch (e) {
      AppLogger.e('Error removing background from reference', tag: 'STUDIO_TOOL', error: e);
      final failure = _mapExceptionToFriendlyFailure(e);
      Get.snackbar(
        'Background Removal Notice'.tr,
        failure.message,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.surface,
        colorText: AppColors.accentWarning,
      );
    } finally {
      isRemovingBackground.value = false;
    }
  }

  /// "✨ Enhance" Magic Wand action:
  /// Dispatches the current user prompt to backend `/expand` using the
  /// selected AI engine (Groq Llama 3.3, Google Gemini, Claude, or GPT-4o).
  /// Enriches the prompt with 85mm lens, Rembrandt lighting, and 8K photoreal details.
  Future<void> enhancePrompt() async {
    if (isBusy) {
      AppLogger.w('Enhance prompt blocked: Studio is currently busy', tag: 'STUDIO_PROMPT');
      return;
    }
    final current = promptController.text.trim();
    if (current.isEmpty) {
      AppLogger.w('Enhance prompt blocked: Prompt field is empty', tag: 'STUDIO_PROMPT');
      if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        Get.snackbar(
          'Idea Required 💡',
          'Please type a word or idea before enhancing with AI, or tap 🎲 Surprise Me.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surface,
          colorText: AppColors.accentWarning,
          duration: const Duration(seconds: 3),
        );
      }
      return;
    }

    isEnhancing.value = true;

    try {
      userTypedPrompt.value = current; // Capture what user typed (Stage 1)

      String promptToSendToAi = current;
      String? editPrefix;

      // Option A for Image Edit Mode:
      // Recognize that image1 is being edited, preserve 'Edit image1 as follows: ',
      // and expand the user's modifications into rich diffusion descriptors (lighting, texture, lens specs).
      final lower = current.toLowerCase();
      if (lower.startsWith('edit image1 as follows:')) {
        editPrefix = current.substring(0, 'edit image1 as follows:'.length);
        final userEdits = current.substring(editPrefix.length).trim();
        promptToSendToAi = userEdits.isNotEmpty
            ? userEdits
            : 'enhance visual details, cinematic lighting, 85mm lens, photorealistic textures, 8k resolution';
      }

      AppLogger.i('Enhancing prompt via engine "${selectedPromptEngine.value}" | AI Query: "$promptToSendToAi"', tag: 'STUDIO_PROMPT');
      final result = await _repository.expandPrompt(
        promptToSendToAi,
        aspectRatio: selectedAspectRatio.value,
        aiEngine: selectedPromptEngine.value,
      );

      if (result.data != null) {
        if (editPrefix != null) {
          geminiRefinedPrompt.value = '$editPrefix ${result.data!.masterPrompt}';
        } else {
          geminiRefinedPrompt.value = result.data!.masterPrompt;
        }
        geminiNegativePrompt.value = result.data!.negativePrompt;
        geminiModelUsed.value = result.data!.modelUsed;
        activeStructuredMetadata.value = result.data!.structuredMetadata;

        // Option A: Clean UI Prompt Preservation
        // We preserve the user's clean prompt in the input field (do not overwrite with 700-char formula).
        // The master formula is armed in background for engine dispatch.
        AppLogger.s('Prompt enhanced successfully via ${result.data!.modelUsed}', tag: 'STUDIO_PROMPT');

        // Formatted 4-Stage Lifecycle Audit Log
        AppLogger.logPromptLifecycle(
          userTyped: userTypedPrompt.value,
          geminiRefined: geminiRefinedPrompt.value,
          negativePrompt: geminiNegativePrompt.value,
          userSees: promptController.text,
          engine: geminiModelUsed.value,
        );

        if (!Platform.environment.containsKey('FLUTTER_TEST')) {
          Get.snackbar(
            AppStrings.magicPromptEnhanced.tr,
            'AI Master Formula Armed! (${result.data!.modelUsed})',
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: AppColors.surface,
            colorText: AppColors.primary,
          );
        }
      } else if (result.failure != null) {
        AppLogger.e('Prompt enhancement failed: ${result.failure!.message}', tag: 'STUDIO_PROMPT');
        if (!Platform.environment.containsKey('FLUTTER_TEST')) {
          Get.snackbar(
            'Enhancement Notice',
            result.failure!.message,
        borderColor: AppColors.border,
        borderWidth: 1,
        borderRadius: 12,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        duration: const Duration(seconds: 3),
        icon: Icon(Icons.warning_amber_rounded, color: AppColors.accentWarning),
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: AppColors.surface,
            colorText: AppColors.accentWarning,
          );
        }
      }
    } catch (e, st) {
      AppLogger.e('Unexpected error in enhancePrompt', tag: 'STUDIO_PROMPT', error: e, stackTrace: st);
      if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        Get.snackbar(
          'Enhancement Notice',
          'Could not enhance prompt right now. Your current text is preserved.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surface,
          colorText: AppColors.accentWarning,
        );
      }
    } finally {
      isEnhancing.value = false;
    }
  }

  /// Copies the active prompt directly to the clipboard so the user can test
  /// or execute it across external AI tools (Gemini Web, Midjourney, ChatGPT).
  void copyPromptToClipboard() {
    final text = promptController.text.trim();
    if (text.isEmpty) {
      Get.snackbar(
        'Prompt is Empty',
        'Write or enhance a prompt first before copying.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.surface,
        colorText: AppColors.accentWarning,
      );
      return;
    }
    Clipboard.setData(ClipboardData(text: text));
    Get.snackbar(
      'Prompt Copied! 📋',
      'Refined prompt copied to clipboard! Ready to paste into Gemini, Midjourney, or Flux.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: AppColors.surface,
      colorText: AppColors.primary,
      duration: const Duration(seconds: 3),
    );
  }

  /// Restores the raw prompt originally typed by the user before AI enhancement
  void restoreUserTypedPrompt() {
    if (isBusy) return;
    if (userTypedPrompt.value.isNotEmpty) {
      promptController.text = userTypedPrompt.value;
      Get.snackbar(
        'Draft Restored ↩️',
        'Reverted back to your original unenhanced text draft.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.surface,
        colorText: AppColors.primary,
      );
    }
  }

  /// Whether Gemini prompt refinement is armed for the next generation.
  /// Strictly verifies that the prompt currently in [promptController] still matches
  /// the user draft that was enhanced, preventing stale prompt bleed.
  bool get isPromptEnhanced =>
      geminiRefinedPrompt.value.isNotEmpty &&
      userTypedPrompt.value.trim().isNotEmpty &&
      promptController.text.trim() == userTypedPrompt.value.trim();

  /// Disarms the Gemini enhancement so the user can generate using raw text
  void clearEnhancement() {
    if (isBusy) return;
    geminiRefinedPrompt.value = '';
    geminiNegativePrompt.value = '';
    geminiModelUsed.value = '';
    activeStructuredMetadata.value = null;
    Get.snackbar(
      'AI Formula Disarmed ↩️',
      'Generation will use your exact raw prompt text.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: AppColors.surface,
      colorText: AppColors.textSecondary,
      duration: const Duration(seconds: 2),
    );
  }

  /// Opens the 4-stage Prompt Lifecycle Inspector sheet
  void openPromptInspectorSheet(BuildContext context) {
    StudioPromptInspectorSheet.show(context, this);
  }

  /// Prepends strict Subject-Lock instructions to the prompt to preserve identity.
  void aiEditSubjectLock() {
    if (isBusy) return;
    final current = promptController.text.trim();
    if (current.isEmpty) {
      if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        Get.snackbar(
          'Idea Required 🔒',
          'Please type a prompt first before activating Subject Lock.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surface,
          colorText: AppColors.accentWarning,
        );
      }
      return;
    }
    promptController.text =
        'DO NOT CHANGE THE HUMAN SUBJECT. HUMAN SUBJECT — ABSOLUTE LOCK. $current';
    Get.snackbar(
      'Subject Lock Activated',
      'Subject preservation constraints prepended to prompt.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: AppColors.surface,
      colorText: AppColors.purpleAccent,
    );
  }

  /// Populates the prompt and provenance ID from an Explore community card remix.
  void loadPromptFromRemix(ExploreCardModel card) {
    if (isBusy) return;
    remixedFromPromptId.value = card.id;
    final cleanPrompt = card.fullPrompt.isNotEmpty && !card.fullPrompt.contains('[Secret Recipe Encrypted]')
        ? card.fullPrompt
        : card.maskedSummary.replaceAll(' • [Secret Recipe Encrypted]', '');
    promptController.text = cleanPrompt;
    Get.snackbar(
      AppStrings.remixLoaded.tr,
      'Created by ${card.authorName} (${(card.creatorRoyaltyCut / card.remixFee * 100).toInt()}% royalty to author)',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: AppColors.surface,
      colorText: AppColors.primary,
    );
  }

  /// "⚡ Remix on My Photo" flow:
  /// 1. Saves [card.id] to [remixedFromPromptId] for creator royalty attribution
  /// 2. Sets [userPhoto] as the reference photo
  /// 3. Injects Subject-Lock constraints combined with the card's artistic style
  void remixOnMyPhoto(ExploreCardModel card, File userPhoto) {
    if (isBusy) return;
    remixedFromPromptId.value = card.id;
    referenceImages.clear();
    referenceImages.add(userPhoto.path);
    final cleanPrompt = card.fullPrompt.isNotEmpty && !card.fullPrompt.contains('[Secret Recipe Encrypted]')
        ? card.fullPrompt
        : card.maskedSummary.replaceAll(' • [Secret Recipe Encrypted]', '');
    promptController.text =
        'DO NOT CHANGE THE HUMAN SUBJECT. HUMAN SUBJECT — ABSOLUTE LOCK. $cleanPrompt';
    Get.snackbar(
      'Style Remix Activated',
      'Original style by ${card.authorName} applied to your photo with Subject Lock!',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: AppColors.surface,
      colorText: AppColors.primary,
    );
  }

  /// Initiates instant ChatGPT-style photo remix generation using a template
  Future<void> startTemplateRemixGeneration({
    required ExploreCardModel template,
    required File userPhoto,
  }) async {
    if (isBusy) return;
    // 0. Clear previous result hero before starting new remix
    showResultHero.value = false;
    lastGeneratedImageUrl.value = null;

    // 1. Switch active tab to Studio (Index 1)
    if (Get.isRegistered<ShellController>()) {
      final shellCtrl = Get.find<ShellController>();
      shellCtrl.switchTab(1);
    }

    // 2. Record provenance for creator royalty attribution and disable LLM re-expansion on curated templates
    remixedFromPromptId.value = template.id;
    enhancePromptOnDispatch.value = false;

    // 3. Attach user photo into reference strip
    referenceImages.clear();
    referenceImages.add(userPhoto.path);

    // 4. Resolve unmasked prompt with Subject-Lock (Face-Lock) constraints
    final cleanPrompt = template.fullPrompt.isNotEmpty && !template.fullPrompt.contains('[Secret Recipe Encrypted]')
        ? template.fullPrompt
        : template.maskedSummary.replaceAll(' • [Secret Recipe Encrypted]', '');

    promptController.text =
        'DO NOT CHANGE THE HUMAN SUBJECT. HUMAN SUBJECT — ABSOLUTE LOCK. $cleanPrompt';

    // 5. Sync generation settings with the template
    if (template.aspectRatio.isNotEmpty) {
      selectedAspectRatio.value = template.aspectRatio;
    }
    final modelLower = template.modelUsed.toLowerCase();
    if (modelLower.contains('flux')) {
      final hasFaceLock = catalogModels.any(
        (m) => m.modelKey == 'flux_pulid_facelock' && m.isAvailable,
      );
      selectedModel.value = hasFaceLock ? 'flux_pulid_facelock' : 'auto';
    } else {
      final availableMatch = catalogModels.firstWhereOrNull(
        (m) =>
            m.isAvailable &&
            m.supportsTask('face_lock_remix') &&
            (m.modelKey.toLowerCase() == modelLower ||
                m.displayName.toLowerCase() == modelLower),
      );
      selectedModel.value = availableMatch?.modelKey ?? 'auto';
    }

    // 6. Provide instant feedback toast
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      Get.snackbar(
        'Generating Remix... ⚡',
        'Applying ${template.title} style to your photo with Subject Lock!',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.surface,
        colorText: AppColors.primary,
        duration: const Duration(seconds: 3),
        icon: const Icon(Icons.auto_awesome, color: AppColors.primary),
      );
    }

    // 7. Auto-start image generation
    await generateVisual();
  }

  /// Compatibility alias for [generateVisual]
  Future<void> generateImage() => generateVisual();

  /// "✨ Describe Edits" Flow (MeiGen Parity):
  /// 1. Attaches the image as `image1` in the reference strip
  /// 2. Pre-fills the prompt with `'Edit image1 as follows: '`
  /// 3. Positions cursor at the end ready for typing
  /// 4. Sets [isImageEditMode] to true and applies free edit discount if attempts remain
  void loadForImageEdit({required String imageUrl, String? initialPrompt}) {
    if (isBusy) return;
    referenceImages.assignAll([imageUrl]);
    isImageEditMode.value = true;
    final prefix = 'Edit image1 as follows: ';
    promptController.text = prefix;
    promptController.selection = TextSelection.fromPosition(
      TextPosition(offset: promptController.text.length),
    );
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      Get.snackbar(
        'Image Edit Mode Active ✏️',
        freeEditAttemptsRemaining.value > 0
            ? 'Describe changes to image1. Free edit attempt active (${freeEditAttemptsRemaining.value} left)!'
            : 'Describe your changes to image1.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.surface,
        colorText: AppColors.primary,
        duration: const Duration(seconds: 3),
      );
    }
  }

  /// "🔄 Use Prompt" Flow: Loads raw prompt directly into Studio without image reference
  void loadPromptText(String prompt) {
    if (isBusy) return;
    promptController.text = prompt;
    isImageEditMode.value = false;
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      Get.snackbar(
        'Prompt Loaded 🔄',
        'Prompt ready in Studio canvas.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.surface,
        colorText: AppColors.primary,
        duration: const Duration(seconds: 2),
      );
    }
  }

  /// Primary Visual Image Generation flow:
  /// 1. Verifies sufficient user wallet credits
  /// 2. Blocks conflicting concurrent operations
  /// 3. Optimistically deducts credits via [ShellController]
  /// 4. Dispatches generation job to FastAPI `/generation/dispatch`
  /// 5. Automatically purges references on backend post-generation
  /// 6. Saves finished creation to [LibraryController]
  /// 7. Automatically resets all loading states on success or error
  Future<void> generateVisual() async {
    if (isBusy) {
      AppLogger.w('Generation dispatch blocked: Studio is currently busy', tag: 'STUDIO_GEN');
      return;
    }

    final shellCtrl = Get.find<ShellController>();
    final cost = calculatedCreditCost.toDouble();
    if (shellCtrl.userCredits.value < cost) {
      if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        Get.snackbar(
          AppStrings.insufficientCredits.tr,
          AppStrings.insufficientCreditsMsg.tr,
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surface,
          colorText: AppColors.accentWarning,
        );
      }
      return;
    }

    final promptUsed = promptController.text.trim();
    if (promptUsed.isEmpty) {
      AppLogger.w('Generation dispatch blocked: Prompt field is empty', tag: 'STUDIO_GEN');
      if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        Get.snackbar(
          'Idea Required 🎨',
          'Please enter an idea or tap 🎲 Surprise Me before generating.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surface,
          colorText: AppColors.accentWarning,
          duration: const Duration(seconds: 3),
        );
      }
      return;
    }

    // Defensive check: If the user changed or entered a new prompt since the last AI enhancement,
    // disarm the stale enhanced prompt so the new prompt is dispatched to the backend.
    if (geminiRefinedPrompt.value.isNotEmpty && promptUsed != userTypedPrompt.value.trim()) {
      geminiRefinedPrompt.value = '';
      geminiNegativePrompt.value = '';
      geminiModelUsed.value = '';
      activeStructuredMetadata.value = null;
    }

    userTypedPrompt.value = promptUsed;

    // Blend selected visual style preset keywords if not already included
    final selectedStyle = visualStyles.firstWhere(
      (s) => s['name'] == selectedStylePreset.value,
      orElse: () => visualStyles.first,
    );
    final styleSuffix = selectedStyle['promptSuffix'] as String? ?? '';
    final styledPrompt = promptUsed.contains(styleSuffix) ? promptUsed : '$promptUsed$styleSuffix';

    // Option A: If enhanced and still matching active prompt, dispatch secret master recipe; otherwise styled prompt
    final rawPrompt = isPromptEnhanced ? geminiRefinedPrompt.value : styledPrompt;
    final promptToDispatch = rawPrompt.length > 4000 ? rawPrompt.substring(0, 4000) : rawPrompt;

    lastDispatchedPrompt.value = promptToDispatch; // Stage 3: sent for generation
    lastDispatchedModel.value = selectedModel.value;
    final (w, h) = resolveVisualDimensions(selectedAspectRatio.value);
    lastDispatchedDimensions.value = '${w}x$h (${selectedAspectRatio.value})';

    // Formatted 4-Stage Lifecycle Audit Log
    AppLogger.logPromptLifecycle(
      userTyped: userTypedPrompt.value,
      geminiRefined: geminiRefinedPrompt.value,
      negativePrompt: geminiNegativePrompt.value,
      sentForGeneration: lastDispatchedPrompt.value,
      userSees: promptController.text,
      model: selectedModel.value,
      engine: geminiModelUsed.value,
    );

    AppLogger.i('🚀 Dispatching Visual Generation | Model: ${selectedModel.value} | Aspect: ${selectedAspectRatio.value} | Cost: $cost Cr | Prompt: "$promptToDispatch"', tag: 'STUDIO_GEN');
    
    // Fast-fail if device is currently offline before deducting credits or locking UI
    if (Get.isRegistered<NetworkService>() && !NetworkService.to.isOnline) {
      AppLogger.w('Generation dispatch blocked pre-flight: Device is offline', tag: 'STUDIO_GEN');
      const offlineMsg =
          'You are currently offline. Please check your internet connection before generating images.';
      lastErrorMessage.value = offlineMsg;
      StudioErrorSheet.show(
        failure: const StudioNetworkFailure(offlineMsg),
        refundedCredits: 0.0,
        onRetry: () => generateVisual(),
      );
      return;
    }

    // Set initial loading state
    lastErrorMessage.value = null;
    isGenerating.value = true;
    generationProgress.value = 8;
    generationPhase.value = 'Preparing creative canvas...';
    _activeTaskCost = cost;

    bool creditsDeducted = false;
    shellCtrl.deductCredits(cost);
    creditsDeducted = true;

    final idempotencyKey = const Uuid().v4();
    final quality = switch (selectedResolution.value) {
      'HD' => 'economy',
      '4K' => 'premium',
      _ => 'standard',
    };
    final shouldEnhanceOnDispatch =
        remixedFromPromptId.value != null ? false : enhancePromptOnDispatch.value;

    final List<String> remoteReferenceUrls = [];
    try {
      // 1. Upload any local reference files to HTTPS cloud storage (SSRF-safe contract)
      if (referenceImages.isNotEmpty) {
        generationProgress.value = 18;
        generationPhase.value = 'Uploading reference photo...';
      } else {
        generationProgress.value = 12;
        generationPhase.value = AppStrings.queuedInWorker.tr;
      }

      for (final ref in referenceImages) {
        if (ref.startsWith('http://') || ref.startsWith('https://')) {
          if (!ReferenceImageUploader.isValidCloudHttpsUrl(ref)) {
            _progressSubscription?.cancel();
            _resetLoadingState();
            if (creditsDeducted) {
              shellCtrl.addCredits(cost);
              creditsDeducted = false;
            }
            StudioErrorSheet.show(
              failure: const StudioValidationFailure(
                'Reference photo URL must be a public HTTPS cloud URL (localhost and private IPs are blocked).',
              ),
              refundedCredits: cost,
              onRetry: () => generateVisual(),
            );
            return;
          }
          remoteReferenceUrls.add(ref);
        } else if (ref.startsWith('data:')) {
          _progressSubscription?.cancel();
          _resetLoadingState();
          if (creditsDeducted) {
            shellCtrl.addCredits(cost);
            creditsDeducted = false;
          }
          StudioErrorSheet.show(
            failure: const StudioValidationFailure(
              'Selfie photo must be uploaded to cloud storage before remixing.',
            ),
            refundedCredits: cost,
            onRetry: () => generateVisual(),
          );
          return;
        } else {
          AppLogger.i('Uploading confirmed reference photo before generation: $ref', tag: 'STUDIO_UPLOAD');
          final upRes = await ReferenceImageUploader.uploadReferenceImage(
            File(ref),
            allowDataUriFallback: false,
          );
          if (upRes.url == null || !ReferenceImageUploader.isValidCloudHttpsUrl(upRes.url!)) {
            _progressSubscription?.cancel();
            _resetLoadingState();
            if (creditsDeducted) {
              shellCtrl.addCredits(cost);
              creditsDeducted = false;
            }
            StudioErrorSheet.show(
              failure: upRes.failure ??
                  const StudioNetworkFailure(
                    'Could not upload reference selfie to cloud storage. Credits refunded.',
                  ),
              refundedCredits: cost,
              onRetry: () => generateVisual(),
            );
            return;
          }
          remoteReferenceUrls.add(upRes.url!);
        }
      }

      final Map<String, dynamic>? dispatchMetadata = isPromptEnhanced
          ? (activeStructuredMetadata.value?.toJson()?..remove('style_only'))
          : null;

      // 2. Dispatch generation job with complete payload contracts
      final dispatchRes = await _repository.dispatchGeneration(
        prompt: promptToDispatch,
        characterId: selectedCharacter.value?.id,
        faceReferenceUrls: remoteReferenceUrls.isNotEmpty ? remoteReferenceUrls : null,
        negativePrompt: isPromptEnhanced && geminiNegativePrompt.value.isNotEmpty
            ? geminiNegativePrompt.value
            : null,
        seed: isSeedLocked.value ? (seedValue.value.clamp(0, 2147483647).toInt()) : null,
        structuredMetadata: dispatchMetadata,
        width: w,
        height: h,
        model: selectedModel.value,
        remixedFromPromptId: remixedFromPromptId.value,
        quality: quality,
        enhancePrompt: shouldEnhanceOnDispatch,
        idempotencyKey: idempotencyKey,
      );

      // 3. Robust Error Handling (Rules.md §2 & §6 + HTTP 400 / 402):
      if (dispatchRes.failure != null || dispatchRes.data == null) {
        _progressSubscription?.cancel();
        _resetLoadingState();
        if (creditsDeducted) {
          shellCtrl.addCredits(cost); // Refund optimistically deducted credits
          creditsDeducted = false;
        }

        final failure = dispatchRes.failure ?? const StudioUnknownFailure('Generation failed. Credits refunded.');
        AppLogger.w('Generation dispatch failed: ${failure.message}', tag: 'STUDIO_GEN');

        _handleDispatchFailure(failure, cost);
        return;
      }

      final generatedTaskId = dispatchRes.data?.taskId ?? 'job_${DateTime.now().millisecondsSinceEpoch}';
      _activeTaskId = generatedTaskId;

      // 4. Attach progress listener + Supabase Realtime fallback for backgrounded jobs
      String? outputUrl = dispatchRes.data?.directImageUrl;
      if (outputUrl == null || outputUrl.trim().isEmpty || !outputUrl.startsWith('http')) {
        final completer = Completer<String?>();
        _subscribeToJobRealtime(
          generatedTaskId,
          onCompletedUrl: (url) {
            if (!completer.isCompleted) completer.complete(url);
          },
          onFailed: () {
            if (!completer.isCompleted) completer.complete(null);
          },
        );
        _progressSubscription?.cancel();
        _progressSubscription = _repository.listenToGenerationProgress(
          taskId: generatedTaskId,
          onProgress: (progress, status, message) {
            if (isGenerating.value) {
              generationProgress.value = progress;
              generationPhase.value = message.isNotEmpty ? message : 'Denoising latents...';
              AppLogger.d('[$generatedTaskId] Progress: $progress% ($message)', tag: 'STUDIO_GEN');
            }
            if (status.toLowerCase() == 'failed' || status.toLowerCase() == 'error') {
              if (!completer.isCompleted) completer.complete(null);
            }
          },
          onCompleted: (resultUrl) {
            if (!completer.isCompleted) completer.complete(resultUrl);
          },
        );

        outputUrl = await completer.future.timeout(
          const Duration(seconds: 90),
          onTimeout: () => null,
        );
      }

      if (outputUrl == null || outputUrl.trim().isEmpty || !outputUrl.startsWith('http')) {
        _progressSubscription?.cancel();
        _resetLoadingState();
        if (creditsDeducted) {
          shellCtrl.addCredits(cost); // Refund optimistically deducted credits
          creditsDeducted = false;
        }

        StudioErrorSheet.show(
          failure: const StudioServerFailure('Server did not return a valid rendered image URL. Credits refunded.'),
          refundedCredits: cost,
          onRetry: () => generateVisual(),
        );
        return;
      }

      final selectedStyle = visualStyles.firstWhere(
        (s) => s['name'] == selectedStylePreset.value,
        orElse: () => visualStyles.first,
      );
      final categoryToSave = selectedStyle['category'] as String? ?? 'General';

      final libCtrl = Get.find<LibraryController>();
      libCtrl.addNewCreation(
        jobId: generatedTaskId,
        prompt: promptUsed,
        credits: cost,
        previewUrl: outputUrl,
        category: categoryToSave,
      );

      // Persist to Supabase jobs table (use upsert to handle jobs created by backend)
      if (SupabaseService.instance.isInitialized) {
        try {
          final user = SupabaseService.client.auth.currentUser;
          if (user != null) {
            await SupabaseService.client.from('jobs').upsert({
              'job_id': generatedTaskId,
              'user_id': user.id,
              'type': 'IMAGE_GEN',
              'status': 'completed',
              'category': categoryToSave,
              'prompt': promptUsed,
              'prompt_text': promptUsed,
              'preview_url': outputUrl,
              'preview_image_url': outputUrl,
              'credits_deducted': cost,
              'is_download_unlocked': false,
            }, onConflict: 'job_id');
            AppLogger.s('Saved generation $generatedTaskId to Supabase jobs table', tag: 'STUDIO_GEN');
          }
        } catch (e) {
          AppLogger.d('Cloud job save skipped or table not yet created: $e', tag: 'STUDIO_GEN');
        }
      }

      AppLogger.s('✨ Generation complete! Saved to Library. Output URL: $outputUrl', tag: 'STUDIO_GEN');

      // Consume one free edit attempt if generated in image edit mode
      if (isImageEditMode.value && freeEditAttemptsRemaining.value > 0) {
        freeEditAttemptsRemaining.value--;
        AppLogger.i('Free edit attempt consumed. Remaining: ${freeEditAttemptsRemaining.value}', tag: 'STUDIO_GEN');
      }

      // 5. Smooth Loading Completion and Reveal Result in Studio Hero Card
      _progressSubscription?.cancel();
      generationProgress.value = 100;
      generationPhase.value = '✨ Complete!';
      lastGeneratedImageUrl.value = outputUrl;
      showResultHero.value = true;
      if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        await Future.delayed(const Duration(milliseconds: 300));
      }

      // Reset loading progress cleanly
      _resetLoadingState();

      if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        HapticFeedback.heavyImpact();
      }
    } catch (e, st) {
      AppLogger.e('Unexpected error in generateVisual', tag: 'STUDIO_GEN', error: e, stackTrace: st);
      _progressSubscription?.cancel();
      _resetLoadingState();

      if (creditsDeducted) {
        shellCtrl.addCredits(cost);
        creditsDeducted = false;
      }

      final failure = _mapExceptionToFriendlyFailure(e);
      lastErrorMessage.value = failure.message;
      StudioErrorSheet.show(
        failure: failure,
        refundedCredits: cost,
        onRetry: () => generateVisual(),
      );
    } finally {
      if (isGenerating.value) {
        _resetLoadingState();
      }
      // Zero-Retention Privacy Policy: Purge reference photos asynchronously
      for (final refUrl in remoteReferenceUrls) {
        unawaited(_repository.cleanupReferencePhoto(refUrl));
      }
    }
  }

  /// Vision Scan: Reverse-engineers aesthetic concepts, style tags, and camera optics from photo (API_INTEGRATION_SPEC.md §2.6)
  Future<void> scanPhotoToPrompt(String imageUrl) async {
    if (isBusy) return;
    isEnhancing.value = true;
    try {
      final res = await _repository.scanVisionImage(imageUrl: imageUrl);
      if (res.data != null) {
        final extracted = res.data!['extracted_prompt'] as String? ?? '';
        final detectedStyle = res.data!['detected_style'] as String? ?? '';
        if (extracted.isNotEmpty) {
          promptController.text = extracted;
        }
        if (detectedStyle.isNotEmpty) {
          final match = visualStyles.firstWhereOrNull((s) => s['name'] == detectedStyle);
          if (match != null) {
            selectedStylePreset.value = detectedStyle;
          }
        }
        if (!Platform.environment.containsKey('FLUTTER_TEST')) {
          Get.snackbar(
            'Vision Scan Complete 📷',
            'Prompt & style loaded into Creation Studio.',
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: AppColors.surface,
            colorText: AppColors.primary,
          );
        }
      } else if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        Get.snackbar(
          'Scan Unavailable',
          'Could not extract style details from this image right now.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surface,
          colorText: AppColors.accentWarning,
        );
      }
    } catch (e) {
      if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        Get.snackbar(
          'Vision Scan Failed',
          'Could not analyze the reference image. Please try again.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surface,
          colorText: AppColors.accentWarning,
        );
      }
    } finally {
      isEnhancing.value = false;
    }
  }

  /// Resets all generation loading states back to initial clean state.
  void _resetLoadingState() {
    _unsubscribeJobRealtime();
    isGenerating.value = false;
    generationProgress.value = 0;
    generationPhase.value = '';
    _activeTaskId = null;
    _activeTaskCost = 0.0;
  }

  /// Handles HTTP 402 (Insufficient Credits) and HTTP 400 (Model Unavailable) UX cleanly.
  void _handleDispatchFailure(StudioFailure failure, double refundedCost) {
    if (failure is StudioInsufficientCreditsFailure) {
      WalletTopUpSheet.show(message: failure.message);
      return;
    }

    if (failure is StudioValidationFailure && failure.code == 'BAD_REQUEST_400') {
      if (!Platform.environment.containsKey('FLUTTER_TEST') && Get.context != null) {
        Get.snackbar(
          'Model Unavailable',
          '${failure.message} Tap Switch to Auto to use an available engine.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surface,
          colorText: AppColors.accentWarning,
          duration: const Duration(seconds: 4),
          mainButton: TextButton(
            onPressed: () {
              selectedModel.value = 'auto';
              Get.closeCurrentSnackbar();
            },
            child: const Text('Switch to Auto'),
          ),
        );
      }
      StudioErrorSheet.show(
        failure: failure,
        refundedCredits: refundedCost,
        onSwitchToAuto: () {
          selectedModel.value = 'auto';
          generateVisual();
        },
        onRetry: () => generateVisual(),
      );
      return;
    }

    StudioErrorSheet.show(
      failure: failure,
      refundedCredits: refundedCost,
      onRetry: () => generateVisual(),
    );
  }

  /// Subscribes to Supabase Realtime changes on `public.jobs` for [taskId]
  /// so long-running HD / Face-Lock jobs sync immediately on resume or completion.
  void _subscribeToJobRealtime(
    String taskId, {
    required void Function(String url) onCompletedUrl,
    required VoidCallback onFailed,
  }) {
    _unsubscribeJobRealtime();
    if (!SupabaseService.instance.isInitialized) return;
    try {
      final channel = SupabaseService.client.channel('studio_job_$taskId');
      channel
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'jobs',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'job_id',
              value: taskId,
            ),
            callback: (payload) {
              final record = payload.newRecord;
              final status = (record['status'] as String? ?? '').toLowerCase();
              final url = (record['preview_image_url'] ?? record['preview_url'] ?? record['master_url']) as String?;
              if (status == 'completed' && url != null && url.isNotEmpty) {
                onCompletedUrl(url);
              } else if (status == 'failed' || status == 'error') {
                onFailed();
              }
            },
          )
          .subscribe();
      _jobRealtimeChannel = channel;
    } catch (e) {
      AppLogger.d('Supabase Realtime job subscription skipped: $e', tag: 'STUDIO_LIFECYCLE');
    }
  }

  void _unsubscribeJobRealtime() {
    final channel = _jobRealtimeChannel;
    _jobRealtimeChannel = null;
    if (channel != null && SupabaseService.instance.isInitialized) {
      try {
        SupabaseService.client.removeChannel(channel);
      } catch (_) {}
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && isGenerating.value && _activeTaskId != null) {
      _recoverActiveGenerationOnResume();
    }
  }

  /// Automatically synchronizes task state when user resumes app from background
  Future<void> _recoverActiveGenerationOnResume() async {
    final taskId = _activeTaskId;
    if (taskId == null || !isGenerating.value) return;

    AppLogger.i('App resumed with in-flight generation ($taskId). Verifying cloud completion...', tag: 'STUDIO_LIFECYCLE');
    try {
      // 1. Check Supabase jobs table first (persistent cloud ledger)
      if (SupabaseService.instance.isInitialized) {
        final user = SupabaseService.client.auth.currentUser;
        if (user != null) {
          final job = await SupabaseService.client
              .from('jobs')
              .select('preview_image_url, preview_url, status')
              .eq('job_id', taskId)
              .maybeSingle();

          final status = (job?['status'] as String? ?? '').toLowerCase();
          final url = (job?['preview_image_url'] ?? job?['preview_url']) as String?;

          if (status == 'completed' && url != null && url.isNotEmpty) {
            _handleGenerationSuccess(taskId, url);
            return;
          }
          if (status == 'failed' || status == 'error') {
            _handleBackgroundedFailure();
            return;
          }
        }
      }

      // 2. Fallback check on backend API endpoint
      try {
        final resp = await ApiClient.instance.get(
          '/prompt-engineering/status/$taskId',
          options: Options(receiveTimeout: const Duration(seconds: 4)),
        );
        final data = resp.data as Map<String, dynamic>;
        final status = (data['status'] as String? ?? '').toLowerCase();
        final url = data['output_url'] as String?;

        if (status == 'completed' && url != null && url.isNotEmpty) {
          _handleGenerationSuccess(taskId, url);
        } else if (status == 'failed' || status == 'error') {
          _handleBackgroundedFailure();
        }
      } catch (_) {}
    } catch (e) {
      AppLogger.d('Lifecycle recovery check notice: $e', tag: 'STUDIO_LIFECYCLE');
    }
  }

  void _handleBackgroundedFailure() {
    final refund = _activeTaskCost;
    _progressSubscription?.cancel();
    _resetLoadingState();
    if (refund > 0 && Get.isRegistered<ShellController>()) {
      Get.find<ShellController>().addCredits(refund);
    }
    StudioErrorSheet.show(
      failure: const StudioServerFailure('Generation failed while in background. Credits refunded.'),
      refundedCredits: refund,
      onRetry: () => generateVisual(),
    );
  }

  void _handleGenerationSuccess(String taskId, String url) {
    AppLogger.s('Task $taskId completed while backgrounded! Revealing artwork: $url', tag: 'STUDIO_LIFECYCLE');
    _progressSubscription?.cancel();
    _unsubscribeJobRealtime();
    _activeTaskId = null;
    _activeTaskCost = 0.0;
    lastGeneratedImageUrl.value = url;
    showResultHero.value = true;
    isGenerating.value = false;
    generationProgress.value = 100;
    generationPhase.value = '✨ Complete!';

    final cost = calculatedCreditCost.toDouble();
    final promptUsed = lastDispatchedPrompt.value.isNotEmpty
        ? lastDispatchedPrompt.value
        : promptController.text.trim();

    if (Get.isRegistered<LibraryController>()) {
      final selectedStyle = visualStyles.firstWhere(
        (s) => s['name'] == selectedStylePreset.value,
        orElse: () => visualStyles.first,
      );
      final categoryToSave = selectedStyle['category'] as String? ?? 'General';
      Get.find<LibraryController>().addNewCreation(
        jobId: taskId,
        prompt: promptUsed,
        credits: cost,
        previewUrl: url,
        category: categoryToSave,
      );
    }

    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      Get.snackbar(
        'Artwork Ready! ✦',
        'Your creation completed while you were away.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.surface,
        colorText: AppColors.primary,
        duration: const Duration(seconds: 4),
      );
    }
  }

  /// Maps unexpected Dart/Dio exceptions to user-friendly StudioFailure objects.
  StudioFailure _mapExceptionToFriendlyFailure(dynamic error) {
    if (error is StudioFailure) return error;
    final str = error.toString().toLowerCase();
    if (str.contains('socketexception') || str.contains('connection refused') || str.contains('network')) {
      return const StudioNetworkFailure('Unable to reach generation server. Please check your connection and retry.');
    }
    if (str.contains('timeout')) {
      return const StudioTimeoutFailure('The generation took too long to complete. Credits refunded, please retry.');
    }
    return StudioUnknownFailure(
      'An unexpected issue occurred while generating. Credits have been refunded: ${error.toString().replaceAll('Exception: ', '')}',
    );
  }

  /// Clears active creative canvas state and reference images on sign-out
  void clearSession() {
    _progressSubscription?.cancel();
    _progressSubscription = null;
    _unsubscribeJobRealtime();
    _activeTaskId = null;
    promptController.clear();
    referenceImages.clear();
    lastGeneratedImageUrl.value = null;
    showResultHero.value = false;
    userTypedPrompt.value = '';
    geminiRefinedPrompt.value = '';
    geminiNegativePrompt.value = '';
    lastDispatchedPrompt.value = '';
    remixedFromPromptId.value = null;
    selectedCharacter.value = null;
    isImageEditMode.value = false;
    freeEditAttemptsRemaining.value = 5;
    isGenerating.value = false;
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _progressSubscription?.cancel();
    _unsubscribeJobRealtime();
    promptController.dispose();
    super.onClose();
  }
}
