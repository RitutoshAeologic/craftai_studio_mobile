import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:get/get.dart' hide FormData, MultipartFile;
import 'package:path_provider/path_provider.dart';

import '../services/supabase_service.dart';
import '../../data/models/job_model.dart';
import '../network/api_client.dart';
import '../../features/library/controllers/library_controller.dart';
import '../../features/studio/presentation/controllers/studio_controller.dart';
import '../../features/tools/controllers/tools_controller.dart';
import 'designer_catalog.dart';

enum ModelKind { image, video }

class CloudModelSpec {
  const CloudModelSpec({
    this.aspect = '1:1',
    this.durations = const [5, 8],
    this.resolution = '720p',
    this.paid = false,
    this.pricePerSecondUsd = 0.0,
  });
  final String aspect;
  final List<int> durations;
  final String resolution;
  final bool paid;
  final double pricePerSecondUsd;
}

class ImageModelSpec {
  const ImageModelSpec({this.baseSize = 1024});
  final int baseSize;
}

class AiModel {
  const AiModel({
    required this.id,
    required this.kind,
    required this.name,
    required this.description,
    required this.license,
    this.backendKey,
    this.image = const ImageModelSpec(),
    this.cloud,
  });

  final String id;
  final ModelKind kind;
  final String name;
  final String description;
  final String license;
  final String? backendKey;
  final ImageModelSpec? image;
  final CloudModelSpec? cloud;

  bool get isCloud => true;
}

abstract final class ModelCatalog {
  static const auto = AiModel(
    id: 'auto',
    kind: ModelKind.image,
    name: 'Auto (Recommended)',
    description: 'Smart backend router via CraftAI Studio',
    license: 'Cloud',
    backendKey: 'auto',
    cloud: CloudModelSpec(),
  );

  static const flux = AiModel(
    id: 'flux',
    kind: ModelKind.image,
    name: 'FLUX.1 Schnell',
    description: 'Fast photorealistic & creative generation',
    license: 'Cloud',
    backendKey: 'flux',
    cloud: CloudModelSpec(),
  );

  static const zimage = AiModel(
    id: 'zimage',
    kind: ModelKind.image,
    name: 'Z-Image Turbo',
    description: 'High-detail crisp portrait & scene engine',
    license: 'Cloud',
    backendKey: 'zimage',
    cloud: CloudModelSpec(),
  );

  static const gemini = AiModel(
    id: 'gemini',
    kind: ModelKind.image,
    name: 'Gemini Image',
    description: 'Google Gemini multimodal image generation',
    license: 'Cloud',
    backendKey: 'gemini',
    cloud: CloudModelSpec(),
  );

  static const chatgpt = AiModel(
    id: 'chatgpt',
    kind: ModelKind.image,
    name: 'GPT Image',
    description: 'OpenAI flagship image generation',
    license: 'Cloud',
    backendKey: 'chatgpt',
    cloud: CloudModelSpec(),
  );

  static const videoWan = AiModel(
    id: 'wan',
    kind: ModelKind.video,
    name: 'Wan 2.2 Fast',
    description: 'Fast AI video generation',
    license: 'Cloud',
    backendKey: 'wan',
    image: null,
    cloud: CloudModelSpec(aspect: '16:9', durations: [5, 8], resolution: '720p'),
  );

  static const List<AiModel> cloudImageModels = [
    auto,
    zimage,
    flux,
    gemini,
    chatgpt,
  ];

  static List<AiModel> get imageModels {
    if (Get.isRegistered<StudioController>()) {
      final catalog = Get.find<StudioController>().catalogModels;
      if (catalog.isNotEmpty) {
        return catalog
            .where((m) => m.isAvailable && m.tasks.contains('text_to_image'))
            .map(
              (m) => AiModel(
                id: m.modelKey,
                kind: ModelKind.image,
                name: m.displayName,
                description: m.description ?? '',
                license: m.tier == 'paid' ? 'Pro' : 'Free',
                backendKey: m.modelKey,
                cloud: CloudModelSpec(paid: m.tier == 'paid'),
              ),
            )
            .toList();
      }
    }
    return cloudImageModels;
  }

  static const List<AiModel> videoModels = [videoWan];

  static AiModel imageByName(String name) {
    for (final m in imageModels) {
      if (m.name == name || m.id == name) return m;
    }
    for (final m in cloudImageModels) {
      if (m.name == name || m.id == name) return m;
    }
    return auto;
  }

  static AiModel videoByName(String name) {
    for (final m in videoModels) {
      if (m.name == name || m.id == name) return m;
    }
    return videoWan;
  }
}

enum GenStage { queued, cloud, upscaling, saving, done }

class GenProgress {
  const GenProgress(this.stage, {this.note, this.fraction});
  final GenStage stage;
  final double? fraction;
  final String? note;
}

class GenRequest {
  const GenRequest({
    required this.model,
    required this.prompt,
    required this.width,
    required this.height,
    required this.seed,
    this.upscaleTo = 0,
    this.referencePng,
    this.aspect = '',
    this.durationSec = 0,
  });

  final AiModel model;
  final String prompt;
  final int width;
  final int height;
  final int seed;
  final int upscaleTo;
  final Uint8List? referencePng;
  final String aspect;
  final int durationSec;

  bool get isVideo => model.kind == ModelKind.video;
}

class GenSettings {
  const GenSettings({
    required this.resolution,
    required this.aspect,
    required this.style,
    required this.hasReference,
  });
  final String resolution;
  final String aspect;
  final String style;
  final bool hasReference;
}

enum JobStatus { running, succeeded, failed, cancelled }

class CloudCall {
  bool cancelled = false;
  void cancel() => cancelled = true;
}

class ToolTask {
  const ToolTask({
    required this.tool,
    required this.summary,
    required this.run,
    this.runVideo,
    this.label = '',
    this.repeatable = true,
    this.saveToLibrary = true,
    this.beforePath,
  });

  final String tool;
  final String summary;
  final String label;
  final bool repeatable;
  final bool saveToLibrary;
  final Future<ui.Image> Function(ToolContext ctx) run;
  final Future<String> Function(ToolContext ctx)? runVideo;
  final String? beforePath;
}

class GenJob {
  GenJob(this.id, this.request, this.settings) : startedAt = DateTime.now();

  final int id;
  final GenRequest request;
  final GenSettings settings;
  final DateTime startedAt;
  DateTime? finishedAt;

  JobStatus status = JobStatus.running;
  GenProgress progress = const GenProgress(GenStage.queued, note: 'Starting…');
  String? error;
  LibraryItem? item;
  bool cancelRequested = false;

  bool get active => status == JobStatus.running;
  bool get isVideo => request.isVideo;
  ToolTask? task;
  AiModel? usedModel;
  String get modelName => (usedModel ?? request.model).name;
  bool get canRegenerate => task?.repeatable ?? true;
  bool get savedToLibrary => task?.saveToLibrary ?? true;
  CloudCall? cloudCall;
  Duration get elapsed => (finishedAt ?? DateTime.now()).difference(startedAt);

  double? get fraction => switch (progress.stage) {
        GenStage.queued || GenStage.cloud => null,
        GenStage.upscaling => 0.85,
        GenStage.saving => 0.97,
        GenStage.done => 1,
      };

  String get statusText {
    switch (status) {
      case JobStatus.succeeded:
        return 'Saved to Library';
      case JobStatus.failed:
        return error ?? 'Generation failed';
      case JobStatus.cancelled:
        return 'Cancelled';
      case JobStatus.running:
        if (cancelRequested) return 'Stopping…';
        return progress.note ?? 'Generating on CraftAI Cloud…';
    }
  }
}

enum EditStrength {
  precise('Precise'),
  balanced('Balanced'),
  creative('Creative');

  const EditStrength(this.label);
  final String label;
}

enum PosterFormat {
  portrait('Portrait (4:5)', '4:5', 1024, 1280),
  square('Square (1:1)', '1:1', 1024, 1024),
  story('Story (9:16)', '9:16', 1080, 1920);

  const PosterFormat(this.label, this.aspect, this.width, this.height);
  final String label;
  final String aspect;
  final int width;
  final int height;
}

enum PosterLayout {
  classic('Classic'),
  minimal('Minimal'),
  bold('Bold');

  const PosterLayout(this.label);
  final String label;
}

class PosterSpec {
  const PosterSpec({
    required this.headline,
    required this.details,
    required this.cta,
    required this.theme,
    required this.format,
    required this.layout,
    this.productPath,
  });

  final String headline;
  final String details;
  final String cta;
  final String theme;
  final PosterFormat format;
  final PosterLayout layout;
  final String? productPath;
}

abstract final class EditPrompt {
  static String cloud(
    String instruction,
    EditStrength strength, {
    StylePreset? style,
  }) =>
      instruction.trim();
}

class CloudException implements Exception {
  const CloudException(this.message, {this.cancelled = false});
  final String message;
  final bool cancelled;
  @override
  String toString() => message;
}

class CloudKeys {
  CloudKeys._();
  static final instance = CloudKeys._();
  String? get pollinations => null;
  bool get hasPollinations => true;
  Future<void> load() async {}
}

Future<void> showCloudKeySheet(BuildContext context) async {}

class StylePreset {
  const StylePreset(this.name, this.guidance, this.suffix);
  final String name;
  final String guidance;
  final String suffix;

  static const all = [
    StylePreset('Realistic', 'photorealistic photography', 'photorealistic, natural lighting'),
    StylePreset('Cinematic', 'cinematic film still', 'cinematic lighting, shallow depth of field'),
    StylePreset('Anime', 'anime illustration', 'anime style, vibrant colors, crisp linework'),
    StylePreset('3D Render', '3d octane render', '3d render, studio lighting, high detail'),
    StylePreset('Digital Art', 'digital concept art', 'digital painting, rich composition'),
  ];

  static StylePreset byName(String name) =>
      all.firstWhere((s) => s.name == name, orElse: () => all.first);
}

abstract final class ImageUtils {
  static Future<ui.Image> decodeFile(String path, {int maxSide = 2048}) async {
    final bytes = await File(path).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  static Future<ui.Image> decodeBytes(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  static Future<Uint8List> png(ui.Image image) async {
    final bd = await image.toByteData(format: ui.ImageByteFormat.png);
    return bd!.buffer.asUint8List();
  }

  static Future<ui.Image> toRgbCover(ui.Image src, int w, int h) async => src;

  static Future<ui.Image> fromRgb(ui.Image rgb, int w, int h) async => rgb;

  static (int, int) sizeFor(
    String aspect,
    int base, {
    double? autoRatio,
  }) {
    final ratio = autoRatio ?? 1.0;
    switch (aspect) {
      case '16:9':
        return (base, (base * 9 / 16).round());
      case '9:16':
        return ((base * 9 / 16).round(), base);
      case '4:5':
        return ((base * 4 / 5).round(), base);
      case '3:4':
        return ((base * 3 / 4).round(), base);
      case '1:1':
        return (base, base);
      default:
        if (ratio >= 1) {
          return (base, (base / ratio).round().clamp(512, base));
        }
        return ((base * ratio).round().clamp(512, base), base);
    }
  }
}

abstract final class PromptPolish {
  static String withStyle(
    String prompt,
    StylePreset preset, {
    bool polished = false,
  }) {
    final p = prompt.trim();
    if (p.isEmpty || polished) return p;
    return '$p, ${preset.suffix}';
  }

  static Future<String> polish(String raw) async {
    final studio = Get.isRegistered<StudioController>()
        ? Get.find<StudioController>()
        : Get.put(StudioController());
    studio.promptController.text = raw.trim();
    studio.userTypedPrompt.value = raw.trim();
    studio.geminiRefinedPrompt.value = '';
    await studio.enhancePrompt();
    final refined = studio.geminiRefinedPrompt.value.trim();
    if (refined.isNotEmpty) return refined;
    throw const CloudException(
      'This prompt could not be processed. Please revise your wording and try again.',
    );
  }
}

class ToolContext {
  ToolContext(this._job);
  final GenJob _job;
  void note(String text) {
    _job.progress = GenProgress(GenStage.cloud, note: text);
    GenerationService.instance._notify();
  }

  void check() {
    if (_job.cancelRequested) {
      throw const CloudException('Cancelled', cancelled: true);
    }
  }
}

abstract final class ToolEngine {
  static bool get hasCloudKey => true;
  static bool get canEdit => true;

  static Future<Uint8List> _downloadBytes(String url) async {
    final res = await Dio().get<List<int>>(
      url,
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = res.data;
    if (bytes == null || bytes.isEmpty) {
      throw const CloudException('Failed to download generated output.');
    }
    return Uint8List.fromList(bytes);
  }

  static Future<String> downloadToTemp(String url, {String ext = 'png'}) async {
    final bytes = await _downloadBytes(url);
    final dir = await getTemporaryDirectory();
    final f = File(
      '${dir.path}/craftai_${DateTime.now().millisecondsSinceEpoch}.$ext',
    );
    await f.writeAsBytes(bytes);
    return f.path;
  }

  /// Resolves an asset, remote URL, or file path into a local `.mp4` file
  /// so video playback and [Gal.putVideo] always receive a real file path.
  static Future<String> resolveLocalVideo(String source) async {
    if (source.startsWith('http://') || source.startsWith('https://')) {
      return downloadToTemp(source, ext: 'mp4');
    }
    if (source.startsWith('assets/')) {
      final data = await rootBundle.load(source);
      final dir = await getTemporaryDirectory();
      final f = File(
        '${dir.path}/craftai_${DateTime.now().millisecondsSinceEpoch}.mp4',
      );
      await f.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      return f.path;
    }
    return source;
  }

  /// Composites a transparent PNG [overlayPng] (user photo circle + text layers)
  /// onto [videoSource] via the backend `/tools/compose-video` ffmpeg endpoint.
  /// Falls back to the raw local video if the backend is offline/unreachable.
  static Future<String> composeVideoOverlay({
    required String videoSource,
    required Uint8List overlayPng,
  }) async {
    final localVideo = await resolveLocalVideo(videoSource);
    try {
      final form = FormData.fromMap({
        'video': await MultipartFile.fromFile(localVideo, filename: 'input.mp4'),
        'overlay': MultipartFile.fromBytes(overlayPng, filename: 'overlay.png'),
      });
      final res = await ApiClient.instance.post(
        '/tools/compose-video',
        data: form,
        options: Options(
          responseType: ResponseType.bytes,
          sendTimeout: const Duration(seconds: 45),
          receiveTimeout: const Duration(seconds: 90),
        ),
      );
      final data = res.data;
      if (data is List<int> && data.isNotEmpty) {
        final dir = await getTemporaryDirectory();
        final outFile = File(
          '${dir.path}/craftai_vid_${DateTime.now().millisecondsSinceEpoch}.mp4',
        );
        await outFile.writeAsBytes(data);
        return outFile.path;
      }
    } catch (_) {
      // Fall back to raw local video if offline or backend unavailable.
    }
    return localVideo;
  }

  static Future<ui.Image> _bytesToUiImage(Uint8List bytes) =>
      ImageUtils.decodeBytes(bytes);

  static ToolsController _tools() => Get.isRegistered<ToolsController>()
      ? Get.find<ToolsController>()
      : Get.put(ToolsController());

  static Future<ui.Image> editImage(
    ToolContext ctx, {
    required String path,
    required String instruction,
    required EditStrength strength,
    String aspect = 'Auto',
    String working = 'Applying your edit…',
    ImageJob job = ImageJob.edit,
  }) async {
    ctx.note(working);
    final url = await _tools().runAiBackground(
      path: path,
      mode: 'custom_scene',
      customBackdrop: instruction,
      aspectRatio: aspect,
    );
    if (url == null || url.isEmpty) {
      throw const CloudException('Edit did not return an image.');
    }
    return _bytesToUiImage(await _downloadBytes(url));
  }

  static Future<ui.Image> removeBackground(
    ToolContext ctx, {
    required String path,
  }) async {
    ctx.note('Removing background…');
    final tools = _tools();
    tools.inputImagePath.value = path;
    await tools.runBackgroundRemoval(directPath: path);
    final url = tools.resultImageUrl.value;
    if (url == null || url.isEmpty) {
      throw const CloudException('Background removal failed.');
    }
    return _bytesToUiImage(await _downloadBytes(url));
  }

  static Future<ui.Image> aiBackground(
    ToolContext ctx, {
    required String path,
    required String scene,
  }) async {
    ctx.note('Generating new background…');
    final url = await _tools().runAiBackground(
      path: path,
      mode: 'custom_scene',
      customBackdrop: scene,
    );
    if (url == null || url.isEmpty) {
      throw const CloudException('AI Background generation failed.');
    }
    return _bytesToUiImage(await _downloadBytes(url));
  }

  static Future<ui.Image> poster(ToolContext ctx, PosterSpec spec) async {
    ctx.note('Designing marketing poster…');
    final url = await _tools().runMarketingPoster(
      topic: spec.headline,
      path: spec.productPath,
      headline: spec.headline,
      subtext: spec.details,
      discountBadge: spec.cta,
      theme: spec.theme,
      aspectRatio: spec.format.aspect,
    );
    if (url == null || url.isEmpty) {
      throw const CloudException('Poster generation failed.');
    }
    return _bytesToUiImage(await _downloadBytes(url));
  }

  static Future<ui.Image> upscale4k(
    ToolContext ctx, {
    required String path,
  }) async {
    ctx.note('Upscaling to 4K…');
    final url = await _tools().runUpscale(path: path, scaleFactor: 4);
    if (url == null || url.isEmpty) {
      throw const CloudException('4K upscale failed.');
    }
    return _bytesToUiImage(await _downloadBytes(url));
  }

  static Future<ui.Image> template(
    ToolContext ctx, {
    required List<String> paths,
    required String prompt,
    String aspect = 'Auto',
    String working = 'Creating your look…',
    bool faceLock = false,
    ImageJob job = ImageJob.identity,
  }) async {
    ctx.note(working);
    final studio = Get.isRegistered<StudioController>()
        ? Get.find<StudioController>()
        : Get.put(StudioController());
    studio.promptController.text = prompt;
    studio.userTypedPrompt.value = prompt;
    if (paths.isNotEmpty) {
      studio.referenceImages.assignAll(paths);
      studio.isImageEditMode.value = true;
    } else {
      studio.referenceImages.clear();
      studio.isImageEditMode.value = false;
    }
    studio.lastGeneratedImageUrl.value = null;
    await studio.generateVisual();
    var waited = 0;
    while (studio.isGenerating.value && waited < 300000) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      waited += 250;
    }
    if (studio.isGenerating.value) {
      studio.isGenerating.value = false;
      studio.generationProgress.value = 0;
      studio.generationPhase.value = '';
      throw const CloudException('Generation timed out. Please try again.');
    }
    final url = studio.lastGeneratedImageUrl.value;
    if (url == null || url.isEmpty) {
      throw const CloudException('Generation failed. Please try again.');
    }
    return _bytesToUiImage(await _downloadBytes(url));
  }
}

class GenerationService extends ChangeNotifier {
  GenerationService._();
  static final instance = GenerationService._();

  int _nextId = 1;
  GenJob? current;
  void Function(GenJob job)? onFinished;

  bool get busy => current?.active == true;

  void _notify() => notifyListeners();

  GenJob? submit(GenRequest req, GenSettings settings) {
    if (busy) return null;
    final job = GenJob(_nextId++, req, settings);
    current = job;
    notifyListeners();
    _runGeneration(job, req, settings);
    return job;
  }

  GenJob? submitTool(ToolTask task) {
    if (busy) return null;
    final req = GenRequest(
      model: ModelCatalog.auto,
      prompt: task.summary,
      width: 1024,
      height: 1024,
      seed: 0,
    );
    final settings = GenSettings(
      resolution: task.label.isEmpty ? '1k' : task.label,
      aspect: 'Auto',
      style: task.tool,
      hasReference: task.beforePath != null,
    );
    final job = GenJob(_nextId++, req, settings)..task = task;
    current = job;
    notifyListeners();
    _runToolTask(job, task);
    return job;
  }

  GenJob? regenerate(GenJob old) {
    if (old.task != null) return submitTool(old.task!);
    final req = GenRequest(
      model: old.request.model,
      prompt: old.request.prompt,
      width: old.request.width,
      height: old.request.height,
      seed: DateTime.now().millisecondsSinceEpoch % 1000000,
      upscaleTo: old.request.upscaleTo,
      referencePng: old.request.referencePng,
      aspect: old.request.aspect,
      durationSec: old.request.durationSec,
    );
    return submit(req, old.settings);
  }

  void cancel(GenJob job) {
    if (!job.active) return;
    job.cancelRequested = true;
    job.cloudCall?.cancel();
    job.status = JobStatus.cancelled;
    job.finishedAt = DateTime.now();
    if (Get.isRegistered<StudioController>()) {
      final studio = Get.find<StudioController>();
      if (studio.isGenerating.value) {
        studio.isGenerating.value = false;
        studio.generationProgress.value = 0;
        studio.generationPhase.value = '';
      }
    }
    notifyListeners();
  }

  Future<void> _runGeneration(
    GenJob job,
    GenRequest req,
    GenSettings settings,
  ) async {
    try {
      final studio = Get.isRegistered<StudioController>()
          ? Get.find<StudioController>()
          : Get.put(StudioController());
      studio.promptController.text = req.prompt;
      studio.userTypedPrompt.value = req.prompt;
      studio.selectedModel.value = req.model.backendKey ?? 'auto';
      if (settings.aspect.isNotEmpty && settings.aspect != 'Auto') {
        studio.selectedAspectRatio.value = settings.aspect;
      }
      if (settings.resolution.isNotEmpty) {
        studio.selectedResolution.value = settings.resolution.toUpperCase();
      }
      if (req.referencePng != null && req.referencePng!.isNotEmpty) {
        final dir = await getTemporaryDirectory();
        final refFile = File(
          '${dir.path}/craftai_ref_${DateTime.now().millisecondsSinceEpoch}.png',
        );
        await refFile.writeAsBytes(req.referencePng!);
        studio.referenceImages.assignAll([refFile.path]);
        studio.isImageEditMode.value = true;
      } else {
        studio.referenceImages.clear();
        studio.isImageEditMode.value = false;
      }
      studio.lastGeneratedImageUrl.value = null;
      job.progress = const GenProgress(
        GenStage.cloud,
        note: 'Generating on CraftAI Cloud…',
      );
      notifyListeners();

      await studio.generateVisual();
      // Wait for async WebSocket/polling completion if still generating.
      var waited = 0;
      while (studio.isGenerating.value && waited < 300000 && !job.cancelRequested) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        waited += 250;
      }
      if (job.cancelRequested) return;
      final url = studio.lastGeneratedImageUrl.value;
      if (url != null && url.isNotEmpty) {
        String resolvedPath = url;
        try {
          resolvedPath = await ToolEngine.downloadToTemp(url);
        } catch (_) {
          // Fall back to remote URL so Library still renders the generated image.
          resolvedPath = url;
        }
        final item = LibraryItem(
          id: job.id.toString(),
          imagePath: resolvedPath,
          thumbPath: resolvedPath,
          prompt: req.prompt,
          model: req.model.name,
          width: req.width,
          height: req.height,
          resolution: settings.resolution,
          aspect: settings.aspect,
          style: settings.style,
          seed: req.seed,
          steps: 24,
          cfg: 7.0,
          sampler: 'euler',
          scheduler: 'normal',
          hasReference: settings.hasReference,
          createdAt: DateTime.now(),
          durationMs: job.elapsed.inMilliseconds,
          mediaType: req.isVideo ? 'video' : 'image',
        );
        job.item = item;
        job.status = JobStatus.succeeded;
        job.finishedAt = DateTime.now();
        job.progress = const GenProgress(GenStage.done, fraction: 1.0);
        LibraryStore.instance.add(item);
        if (Get.isRegistered<LibraryController>()) {
          Get.find<LibraryController>().fetchUserCreations(isRefresh: true);
        }
      } else {
        job.status = JobStatus.failed;
        job.error =
            studio.lastErrorMessage.value ??
            'Generation did not return an image.';
        job.finishedAt = DateTime.now();
      }
    } catch (e) {
      job.status = JobStatus.failed;
      job.error = friendlyError(e);
      job.finishedAt = DateTime.now();
    } finally {
      notifyListeners();
      onFinished?.call(job);
    }
  }

  Future<void> _runToolTask(GenJob job, ToolTask task) async {
    try {
      final ctx = ToolContext(job);
      if (task.runVideo != null) {
        final videoPath = await task.runVideo!(ctx);
        if (job.cancelRequested) return;
        final item = LibraryItem(
          id: job.id.toString(),
          imagePath: videoPath,
          thumbPath: videoPath,
          prompt: task.summary,
          model: 'CraftAI Studio',
          width: 720,
          height: 1280,
          resolution: task.label,
          aspect: '9:16',
          style: task.tool,
          seed: 0,
          steps: 0,
          cfg: 0,
          sampler: 'tool',
          scheduler: 'none',
          hasReference: task.beforePath != null,
          createdAt: DateTime.now(),
          durationMs: job.elapsed.inMilliseconds,
          mediaType: 'video',
          tool: task.tool,
          beforePath: task.beforePath,
        );
        job.item = item;
        job.status = JobStatus.succeeded;
        job.finishedAt = DateTime.now();
        job.progress = const GenProgress(GenStage.done, fraction: 1.0);
        if (task.saveToLibrary) {
          LibraryStore.instance.add(item);
        }
        return;
      }
      final img = await task.run(ctx);
      if (job.cancelRequested) return;
      final png = await ImageUtils.png(img);
      final dir = task.saveToLibrary
          ? await getApplicationDocumentsDirectory()
          : await getTemporaryDirectory();
      final f = File(
        '${dir.path}/craftai_tool_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await f.writeAsBytes(png);
      final item = LibraryItem(
        id: job.id.toString(),
        imagePath: f.path,
        thumbPath: f.path,
        prompt: task.summary,
        model: 'CraftAI Studio',
        width: img.width,
        height: img.height,
        resolution: task.label,
        aspect: 'Auto',
        style: task.tool,
        seed: 0,
        steps: 0,
        cfg: 0,
        sampler: 'tool',
        scheduler: 'none',
        hasReference: task.beforePath != null,
        createdAt: DateTime.now(),
        durationMs: job.elapsed.inMilliseconds,
        tool: task.tool,
        beforePath: task.beforePath,
      );
      job.item = item;
      job.status = JobStatus.succeeded;
      job.finishedAt = DateTime.now();
      job.progress = const GenProgress(GenStage.done, fraction: 1.0);
      if (task.saveToLibrary) {
        LibraryStore.instance.add(item);
      }
    } catch (e) {
      job.status =
          job.cancelRequested ? JobStatus.cancelled : JobStatus.failed;
      job.error = friendlyError(e);
      job.finishedAt = DateTime.now();
    } finally {
      notifyListeners();
      onFinished?.call(job);
    }
  }

  /// Maps raw exceptions into clean user-facing error copy.
  static String friendlyError(Object e) {
    if (e is CloudException) return e.message;
    if (e is DioException) {
      final code = e.response?.statusCode;
      final detail = e.response?.data is Map
          ? (e.response?.data['detail'] ?? e.response?.data['message'])?.toString()
          : null;
      if (detail != null && detail.trim().isNotEmpty && !detail.contains('DioException')) {
        return detail.trim();
      }
      if (code == 402) return 'Insufficient credits. Please top up and try again.';
      if (code == 429) return 'Too many requests. Please wait a moment and try again.';
      if (code != null && code >= 500) {
        return 'Generation service is temporarily unavailable. Please try again.';
      }
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        return 'Connection timed out. Please try again.';
      }
      return 'Network error. Please check your internet connection and try again.';
    }
    if (e is SocketException) {
      return 'No internet connection. Please check your network and try again.';
    }
    final raw = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '').trim();
    if (raw.isEmpty || raw.contains('DioException') || raw.contains('SocketException')) {
      return 'Something went wrong. Please try again.';
    }
    return raw;
  }
}

class LibraryItem {
  const LibraryItem({
    required this.id,
    required this.imagePath,
    required this.thumbPath,
    required this.prompt,
    required this.model,
    required this.width,
    required this.height,
    required this.resolution,
    required this.aspect,
    required this.style,
    required this.seed,
    required this.steps,
    required this.cfg,
    required this.sampler,
    required this.scheduler,
    required this.hasReference,
    required this.createdAt,
    required this.durationMs,
    this.strength,
    this.mediaType = 'image',
    this.videoMs = 0,
    this.tool,
    this.beforePath,
  });

  final String id;
  final String imagePath;
  final String thumbPath;
  final String prompt;
  final String model;
  final int width;
  final int height;
  final String resolution;
  final String aspect;
  final String style;
  final int seed;
  final int steps;
  final double cfg;
  final String sampler;
  final String scheduler;
  final bool hasReference;
  final double? strength;
  final DateTime createdAt;
  final int durationMs;
  final String mediaType;
  final int videoMs;
  final String? tool;
  final String? beforePath;

  bool get isVideo => mediaType == 'video';
}

class LibraryStore extends ChangeNotifier {
  LibraryStore._();
  static final instance = LibraryStore._();

  final List<LibraryItem> items = [];
  bool loaded = false;

  Future<void> load() async {
    if (!Get.isRegistered<LibraryController>() &&
        SupabaseService.instance.isInitialized) {
      Get.put(LibraryController());
    }
    if (Get.isRegistered<LibraryController>()) {
      final lib = Get.find<LibraryController>();
      await lib.fetchUserCreations(isRefresh: true);
      final synced = lib.myCreations
          .where((JobModel j) => j.previewUrl.isNotEmpty)
          .map(
            (JobModel j) => LibraryItem(
              id: j.jobId,
              imagePath: j.masterUrl?.isNotEmpty == true
                  ? j.masterUrl!
                  : j.previewUrl,
              thumbPath: j.previewUrl,
              prompt: j.prompt,
              model: j.toolApplied,
              width: 1024,
              height: 1024,
              resolution: '1k',
              aspect: j.aspectRatio,
              style: 'Realistic',
              seed: j.seed,
              steps: 24,
              cfg: 7.0,
              sampler: 'euler',
              scheduler: 'normal',
              hasReference: false,
              createdAt: j.createdAt,
              durationMs: 0,
            ),
          )
          .toList();
      if (synced.isNotEmpty) {
        final syncedIds = synced.map((e) => e.id).toSet();
        final syncedUrls = synced.map((e) => e.imagePath).toSet();
        final localOnly = items.where(
          (e) =>
              !e.imagePath.startsWith('http') &&
              !syncedIds.contains(e.id) &&
              !syncedUrls.contains(e.imagePath),
        ).toList();
        items
          ..clear()
          ..addAll(localOnly)
          ..addAll(synced);
      }
    }
    loaded = true;
    notifyListeners();
  }

  void add(LibraryItem item) {
    items.insert(0, item);
    notifyListeners();
  }

  void clear() {
    items.clear();
    loaded = false;
    notifyListeners();
  }

  Future<void> delete(LibraryItem item) async {
    items.removeWhere((e) => e.id == item.id);
    if (Get.isRegistered<LibraryController>()) {
      final lib = Get.find<LibraryController>();
      final match = lib.myCreations.firstWhereOrNull(
        (j) => j.jobId == item.id,
      );
      if (match != null) {
        await lib.deleteCreation(match, showSnackbar: false);
      }
    }
    notifyListeners();
  }
}
