import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/utils/permission_helper.dart';
import '../controllers/studio_controller.dart';

import '../../../../core/design/designer_ai_facade.dart';
import '../../../../shared/widgets/designer/dropdown_menu.dart';
import '../../../../core/design/craft_theme.dart';
import '../../../../shared/widgets/designer/common.dart';
import '../../../../features/studio/presentation/views/result_screen.dart';
import '../../../../shared/widgets/designer/polish_border.dart';
import '../../../../shared/widgets/designer/polish_text.dart';
import '../../../../shared/widgets/designer/top_notification.dart';
import '../../../../shared/widgets/image_upload_overlay.dart';

enum CreateMode { image, video }

/// "Create Image" / "Create video" screen (fourth and fifth Figma frames).
class CreateScreen extends StatefulWidget {
  const CreateScreen({
    super.key,
    this.initialPrompt,
    this.initialReferenceAsset,
    this.initialReferenceFile,
    this.templateName,
  });

  /// Prompt to start from (e.g. "Generate" on a feed post).
  final String? initialPrompt;

  /// Bundled image to attach as the reference (a Trending Ideas template).
  final String? initialReferenceAsset;

  /// Local file path to attach as the reference (e.g. "Remix with My Photo").
  final String? initialReferenceFile;

  /// Template being used, named in the confirmation toast.
  final String? templateName;

  @override
  State<CreateScreen> createState() => _CreateScreenState();
}

class _CreateScreenState extends State<CreateScreen> {
  CreateMode _mode = CreateMode.image;
  final _prompt = TextEditingController();
  final _promptFocus = FocusNode();
  String _style = 'Realistic';
  // 1k is the cloud's native size; 2k / 4k enlarge it on the phone.
  String _resolution = '1k';
  String _aspect = 'Auto';
  String _engine = ModelCatalog.auto.name;

  // Create video settings.
  String _videoEngine = ModelCatalog.videoWan.name;
  String _videoAspect = '16:9';
  int _videoSeconds = 5;

  /// Title of the dropdown whose menu is showing, if any.
  String? _openPicker;

  /// Reference image picked from the gallery (img2img), if any.
  String? _referencePath;

  /// How much the edit may change the reference image.
  EditStrength _editStrength = EditStrength.balanced;

  /// The user picked a style themselves (only then is it applied to edits,
  /// so an edit doesn't silently restyle their photo).
  bool _styleChosen = false;

  bool _polishing = false;

  /// How the polish border leaves: retracts after a successful polish,
  /// fades after a failed or stopped one.
  PolishBorderExit _polishExit = PolishBorderExit.fade;

  /// The prompt text's Polish effect, and the text it was started on; any
  /// other change to the text (typing, Undo) ends it.
  /// The prompt field's text style (the Polish effect draws with it too).
  static final promptStyle = AppText.inter(
    size: 14,
    letterSpacing: AppText.track(14),
    height: 19.8 / 14,
  );

  PolishTextFx _textFx = PolishTextFx.none;
  String _textFxOn = '';

  void _setTextFx(PolishTextFx fx) {
    if (!mounted) return;
    setState(() {
      _textFx = fx;
      _textFxOn = _prompt.text;
    });
  }

  void _onPromptChanged() {
    if (_textFx != PolishTextFx.none && _prompt.text != _textFxOn) {
      _setTextFx(PolishTextFx.none);
    }
  }

  /// The prompt as Prompt Polish left it; while the text still matches,
  /// generation uses it as is (no style suffix).
  String? _polishedText;

  static const _cloudKey = 'Cloud API key…';

  static String _engineTag(AiModel m) => m.id == ModelCatalog.auto.id
      ? 'Best available'
      : m.cloud!.paid
      ? 'Paid Pollen'
      : 'Free Cloud';

  @override
  void initState() {
    super.initState();
    if (widget.initialPrompt != null) _prompt.text = widget.initialPrompt!;
    if (widget.initialReferenceAsset != null) {
      _attachAsset(widget.initialReferenceAsset!);
    } else if (widget.initialReferenceFile != null) {
      _referencePath = widget.initialReferenceFile;
    }
    CloudKeys.instance.load();
    _prompt.addListener(_onPromptChanged);
  }

  @override
  void dispose() {
    _promptFocus.dispose();
    _prompt
      ..removeListener(_onPromptChanged)
      ..dispose();
    super.dispose();
  }

  void _dismissPromptFocus() {
    _promptFocus.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
  }

  void _toast(
    String text, {
    NotifyKind kind = NotifyKind.info,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    TopNotification.show(
      context,
      text,
      kind: kind,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  // ── Reference image ──

  Future<void> _onReference(BuildContext anchor) async {
    _dismissPromptFocus();
    if (_referencePath == null) return _pickReference();
    String edit(EditStrength e) => 'Edit: ${e.label}';
    await _pick(
      anchor,
      'Reference',
      [for (final e in EditStrength.values) edit(e), 'Replace image', 'Remove'],
      edit(_editStrength),
      (v) {
        if (v == 'Remove') {
          _referencePath = null;
        } else if (v == 'Replace image') {
          WidgetsBinding.instance.addPostFrameCallback((_) => _pickReference());
        } else {
          _editStrength = EditStrength.values.firstWhere((e) => edit(e) == v);
          final hint = switch (_editStrength) {
            EditStrength.precise => 'Only what you describe will change',
            EditStrength.balanced => 'Keeps the composition and main subject',
            EditStrength.creative =>
              'Uses your image as a loose starting point',
          };
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _toast('${_editStrength.label} edit · $hint'),
          );
        }
      },
    );
  }

  /// Copies a bundled image to a file and attaches it as the reference
  /// (generation reads references from files, like picked photos).
  Future<void> _attachAsset(String asset) async {
    try {
      final data = await rootBundle.load(asset);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/template_${asset.split('/').last}');
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      if (!mounted) return;
      setState(() => _referencePath = file.path);
      final name = widget.templateName;
      _toast(
        name == null
            ? 'Image added'
            : '$name ready · tap Reference to use your own photo',
        kind: NotifyKind.success,
      );
    } catch (_) {
      if (mounted) {
        _toast('Couldn’t attach the template image', kind: NotifyKind.error);
      }
    }
  }

  Future<void> _pickReference() async {
    _dismissPromptFocus();
    await ImageUploadTracker.run(() async {
      try {
        final file = await AppPermissionHelper.pickImageSafely(
          source: ImageSource.gallery,
          context: context,
          maxWidth: 2048,
          maxHeight: 2048,
          imageQuality: 95,
        );
        if (!mounted) return;
        _dismissPromptFocus();
        if (file == null) return;
        setState(() => _referencePath = file.path);
        _toast(
          'Image added · describe what to add, change, remove or restyle',
          kind: NotifyKind.success,
        );
      } catch (_) {
        if (mounted) _toast('Couldn’t open that image', kind: NotifyKind.error);
      }
    });
  }

  // ── Prompt Polish ──

  /// Running Prompt Polish request, so a second tap can stop it.
  CloudCall? _polishCall;

  Future<void> _polish() async {
    if (_polishing) {
      _polishCall?.cancel();
      return;
    }
    _dismissPromptFocus();
    final idea = _prompt.text.trim();
    if (idea.isEmpty) {
      _toast('Write a short idea first, then Polish it');
      return;
    }
    await CloudKeys.instance.load();
    if (!mounted) return;
    setState(() {
      _polishing = true;
      _polishExit = PolishBorderExit.fade;
    });
    _setTextFx(PolishTextFx.shimmer);
    void show(String text) {
      if (!mounted || text.isEmpty) return;
      _prompt.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }

    final call = _polishCall = CloudCall();
    try {
      final polished = await PromptPolish.polish(idea);
      if (call.cancelled) {
        throw const CloudException('Cancelled', cancelled: true);
      }
      if (!mounted) return;
      if (polished.length < idea.length ~/ 2 || polished.length < 12) {
        _toast(
          'Couldn’t improve that prompt — try adding a little more detail',
        );
        return;
      }
      show(polished);
      _polishedText = polished;
      _polishExit = PolishBorderExit.draw;
      _setTextFx(PolishTextFx.reveal);
      _toast(
        'Prompt polished',
        kind: NotifyKind.success,
        actionLabel: 'Undo',
        onAction: () {
          show(idea);
          _polishedText = null;
        },
      );
    } on CloudException catch (e) {
      if (!e.cancelled && mounted) _toast(e.message, kind: NotifyKind.error);
    } finally {
      _polishCall = null;
      // Anything but a reveal (failed, stopped): back to plain text.
      if (_textFx == PolishTextFx.shimmer) _setTextFx(PolishTextFx.none);
      if (mounted) setState(() => _polishing = false);
    }
  }

  /// Opens [options] as a menu attached to the tapped field ([anchor]):
  /// directly below it, or above when there is not enough room below.
  Future<void> _pick(
    BuildContext anchor,
    String title,
    List<String> options,
    String current,
    ValueChanged<String> onPicked,
  ) async {
    _dismissPromptFocus();
    setState(() => _openPicker = title);
    final box = anchor.findRenderObject()! as RenderBox;
    // Relative to the navigator the menu is shown in (the app is scaled to
    // the design width, so raw screen coordinates would be off).
    final navBox = Navigator.of(context).context.findRenderObject();
    final rect = box.localToGlobal(Offset.zero, ancestor: navBox) & box.size;
    final picked = await Navigator.of(context).push(
      DropdownMenuRoute<String>(
        anchor: rect,
        title: title,
        options: options,
        current: current,
        label: (o) => o,
        // Only the model picker names itself: "All Models".
        showTitle: title == 'All Models',
      ),
    );
    // Completes as the menu starts closing, so the chevron turns back with it.
    if (!mounted) return;
    _dismissPromptFocus();
    setState(() {
      _openPicker = null;
      if (picked != null) onPicked(picked);
    });
  }

  Future<void> _generate() async {
    _dismissPromptFocus();
    final text = _prompt.text.trim();
    if (text.isEmpty) {
      _toast('Describe what you want to create first');
      return;
    }
    final service = GenerationService.instance;
    if (service.busy) {
      // One generation at a time: show the running one instead of queuing
      // a duplicate.
      _openJob(service.current!);
      return;
    }
    if (_polishing) {
      _toast('Wait for Prompt Polish to finish, or tap it to stop');
      return;
    }
    if (_mode == CreateMode.video) {
      _toast('Video generation is coming soon!');
      return;
    }
    final model = ModelCatalog.imageByName(_engine);
    if (!await _cloudReady(model)) return;
    if (!mounted) return;
    final spec = model.image!;
    ui.Image? reference;
    if (_referencePath != null) {
      try {
        reference = await ImageUtils.decodeFile(_referencePath!, maxSide: 2048);
      } catch (_) {
        if (mounted) {
          _toast(
            'The reference image couldn’t be read',
            kind: NotifyKind.error,
          );
        }
        return;
      }
    }
    final (w, h) = ImageUtils.sizeFor(
      _aspect,
      spec.baseSize,
      autoRatio: reference == null ? null : reference.width / reference.height,
    );
    Uint8List? referencePng;
    if (reference != null) {
      final rgb = await ImageUtils.toRgbCover(reference, w, h);
      reference.dispose();
      final img = await ImageUtils.fromRgb(rgb, w, h);
      referencePng = await ImageUtils.png(img);
      img.dispose();
    }
    final style = StylePreset.byName(_style);
    final editing = referencePng != null;
    final prompt = !editing
        ? PromptPolish.withStyle(text, style, polished: text == _polishedText)
        : EditPrompt.cloud(
            text,
            _editStrength,
            style: _styleChosen ? style : null,
          );
    if (!mounted || service.busy) return;
    final job = service.submit(
      GenRequest(
        model: model,
        prompt: prompt,
        width: w,
        height: h,
        seed: math.Random().nextInt(1 << 31),
        upscaleTo: switch (_resolution) {
          '2k' => 2048,
          '4k' => 4096,
          _ => 0,
        },
        referencePng: referencePng,
      ),
      GenSettings(
        resolution: _resolution,
        aspect: _aspect,
        style: _style,
        hasReference: editing,
      ),
    );
    if (job != null) _openJob(job);
  }

  /// Checks what a cloud engine needs before starting; offers the key sheet
  /// when a key is missing.
  Future<bool> _cloudReady(AiModel model) async {
    await CloudKeys.instance.load();
    final hasKey = CloudKeys.instance.hasPollinations;
    // Images without a reference always run: with no key the model router
    // falls back to the free keyless engine.
    final needsKey =
        model.kind == ModelKind.video ||
        (_referencePath != null && _mode == CreateMode.image);
    if (!needsKey || hasKey) return true;
    if (!mounted) return false;
    final why = model.kind == ModelKind.video
        ? 'Video needs your Pollinations key'
        : 'Editing your image in the cloud needs your free key';
    _toast(
      why,
      kind: NotifyKind.error,
      actionLabel: 'Add key',
      onAction: () => showCloudKeySheet(context),
    );
    return false;
  }

  // ignore: unused_element
  Future<void> _generateVideo(String text) async {
    final service = GenerationService.instance;
    final model = ModelCatalog.videoByName(_videoEngine);
    if (!await _cloudReady(model) || !mounted || service.busy) return;
    final prompt = PromptPolish.withStyle(
      text,
      StylePreset.byName(_style),
      polished: text == _polishedText,
    );
    final (w, h) = switch (_videoAspect) {
      '9:16' => (720, 1280),
      '1:1' => (960, 960),
      _ => (1280, 720),
    };
    final job = service.submit(
      GenRequest(
        model: model,
        prompt: prompt,
        width: w,
        height: h,
        seed: math.Random().nextInt(1 << 31),
        aspect: _videoAspect,
        durationSec: _videoSeconds,
      ),
      GenSettings(
        resolution: model.cloud!.resolution,
        aspect: _videoAspect,
        style: _style,
        hasReference: false,
      ),
    );
    if (job != null) _openJob(job);
  }

  void _openJob(GenJob job) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => ResultScreen(job: job)));
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final headerTop = padding.top + 8;

    return Scaffold(
      backgroundColor: AppColors.background,
      resizeToAvoidBottomInset: true,
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _dismissPromptFocus,
        child: Stack(
        children: [
          GlowBackground(dy: headerTop - 49),
          Positioned(
            left: 0,
            right: 0,
            top: headerTop,
            child: const AppHeader(),
          ),
          Positioned.fill(
            top: headerTop + 49,
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Everything except the panel and the gap above Generate:
                // 37 + 55 + 13 | 13 + 52 + 13 + 52 | 66 + 32 + bottom inset.
                final others = 333 + padding.bottom;
                // Design height is 481; shrink it on shorter phones so the
                // Generate button stays on screen, down to a usable minimum.
                final panelHeight = (constraints.maxHeight - others - 44).clamp(
                  300.0,
                  481.0,
                );
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 37),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              children: [
                                if (Navigator.of(context).canPop()) ...[
                                  Semantics(
                                    button: true,
                                    label: 'Back',
                                    child: GestureDetector(
                                      onTap: () {
                                        _dismissPromptFocus();
                                        Navigator.of(context).maybePop();
                                      },
                                      child: GlassBox(
                                        width: 44,
                                        height: 44,
                                        radius: 22,
                                        gradient: AppGradients.glass(
                                          from: 0.16,
                                          to: 0.06,
                                        ),
                                        child: const Icon(
                                          Icons.arrow_back_ios_new_rounded,
                                          size: 18,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                ],
                                Expanded(
                                  child: _ModeSwitch(
                                    mode: _mode,
                                    onChanged: (m) {
                                      _dismissPromptFocus();
                                      setState(() => _mode = m);
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 13),
                          if (_mode == CreateMode.video) ...[
                            Expanded(
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 28,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.all(24),
                                    decoration: BoxDecoration(
                                      color: AppColors.surface,
                                      borderRadius: BorderRadius.circular(24),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.08,
                                        ),
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(
                                              alpha: 0.1,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                          ),
                                          child: Text(
                                            'Coming Soon'.tr,
                                            style: AppText.inter(
                                              size: 12,
                                              weight: FontWeight.w600,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                        Text(
                                          'AI Video Creation',
                                          style: AppText.inter(
                                            size: 20,
                                            weight: FontWeight.w600,
                                            color: Colors.white,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          'Pro video generation is coming soon. Switch to Create Image to generate visuals right now.',
                                          textAlign: TextAlign.center,
                                          style: AppText.inter(
                                            size: 13,
                                            color: AppColors.textMuted,
                                            height: 1.4,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(height: 32 + padding.bottom),
                          ] else ...[
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: _imagePanel(panelHeight),
                            ),
                            const SizedBox(height: 13),
                            _settings(),
                            const Spacer(),
                            const SizedBox(height: 24),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 26,
                              ),
                              child: _GenerateButton(onTap: _generate),
                            ),
                            SizedBox(height: 32 + padding.bottom),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
        ),
      ),
    );
  }

  Widget _imagePanel(double height, {bool video = false}) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(32),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 17),
          Padding(
            padding: const EdgeInsets.only(left: 30, right: 21),
            child: Row(
              children: [
                Text(
                  'Select Style Preset',
                  maxLines: 1,
                  style: AppText.inter(size: 16),
                ),
                const SizedBox(width: 10),
                // Design width is 181; it gives way on narrower phones so the
                // label never truncates.
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 181),
                      child: _StylePresetButton(
                        label: _style,
                        open: _openPicker == 'Style preset',
                        onTap: (anchor) => _pick(
                          anchor,
                          'Style preset',
                          [for (final p in StylePreset.all) p.name],
                          _style,
                          (v) {
                            _style = v;
                            _styleChosen = true;
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 11),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: PolishBorder(
                active: _polishing,
                exit: _polishExit,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(26, 25, 26, 16),
                  decoration: BoxDecoration(
                    color: AppColors.promptBox,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Prompt', style: AppText.inter(size: 16)),
                      Expanded(
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: TextField(
                                controller: _prompt,
                                focusNode: _promptFocus,
                                maxLines: null,
                                expands: true,
                                cursorColor: Colors.white,
                                textAlignVertical: TextAlignVertical.top,
                                // Hidden while the Polish effect draws it.
                                style: promptStyle.copyWith(
                                  color: _textFx == PolishTextFx.none
                                      ? Colors.white
                                      : Colors.transparent,
                                ),
                                decoration: InputDecoration(
                                  isCollapsed: true,
                                  border: InputBorder.none,
                                  hintText: video
                                      ? 'Describe the scene and the motion...'
                                      : _referencePath != null
                                      ? 'Describe the edit: add, change, remove, replace, restyle...'
                                      : 'Describe anything you want to create...',
                                  hintStyle: AppText.inter(
                                    size: 14,
                                    color: AppColors.textHint,
                                    letterSpacing: AppText.track(14),
                                    height: 19.8 / 14,
                                  ),
                                ),
                              ),
                            ),
                            if (_textFx != PolishTextFx.none)
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: ClipRect(
                                    // The field keeps cursorWidth (2) + 1 px
                                    // on the right for the caret; match it so
                                    // lines wrap at the same words.
                                    child: Padding(
                                      padding: const EdgeInsets.only(right: 3),
                                      child: Align(
                                        alignment: Alignment.topLeft,
                                        child: PolishText(
                                          text: _prompt.text,
                                          style: promptStyle,
                                          fx: _textFx,
                                          onDone: () =>
                                              _setTextFx(PolishTextFx.none),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 21),
          Padding(
            padding: const EdgeInsets.only(left: 15),
            child: Row(
              children: [
                if (!video) ...[
                  _SmallChip(
                    width: 135,
                    // Plus icon: 10px glyph whose SVG adds a 1px bleed; once
                    // an image is picked, its thumbnail takes the icon's place.
                    icon: _referencePath == null
                        ? const AppSvg('plus', width: 12, height: 12)
                        : _ReferenceThumb(path: _referencePath!),
                    iconLeft: _referencePath == null ? 24 : 9,
                    labelLeft: 41,
                    label: 'Reference',
                    semanticsValue: _referencePath == null
                        ? null
                        : 'Image added',
                    onTap: _onReference,
                  ),
                  const SizedBox(width: 5),
                ],
                _SmallChip(
                  width: 115,
                  // 22px frame with the sparkle inset 6.25% / 13.64%.
                  icon: const AppSvg(
                    'sparkle_white',
                    width: 15.9997,
                    height: 19.2505,
                  ),
                  busyIcon: const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                  busy: _polishing,
                  iconLeft: 13 + 3,
                  labelLeft: 46,
                  label: 'Polish',
                  semanticsValue: _polishing ? 'Polishing, tap to stop' : null,
                  onTap: (_) => _polish(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
        ],
      ),
    );
  }

  // ignore: unused_element
  Widget _videoSettings() {
    final model = ModelCatalog.videoByName(_videoEngine);
    final durations = model.cloud!.durations;
    if (!durations.contains(_videoSeconds)) _videoSeconds = durations.first;
    final cost = model.cloud!.pricePerSecondUsd * _videoSeconds;
    return Padding(
      padding: const EdgeInsets.only(left: 20, right: 21),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _SettingCard(
                  icon: const Icon(
                    Icons.timer_outlined,
                    color: Colors.white,
                    size: 22,
                  ),
                  iconLeft: 21,
                  textLeft: 11,
                  chevronRight: 20.65,
                  open: _openPicker == 'Duration',
                  onTap: (anchor) => _pick(
                    anchor,
                    'Duration',
                    [for (final d in durations) '$d s'],
                    '$_videoSeconds s',
                    (v) => _videoSeconds = int.parse(v.split(' ').first),
                  ),
                  child: _TwoLine(label: 'Duration', value: '$_videoSeconds s'),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _SettingCard(
                  icon: const AppSvg('scanning', width: 24, height: 24),
                  iconLeft: 19,
                  textLeft: 12,
                  chevronRight: 22.65,
                  open: _openPicker == 'Aspect ratio',
                  onTap: (anchor) => _pick(
                    anchor,
                    'Aspect ratio',
                    const ['16:9', '9:16', '1:1'],
                    _videoAspect,
                    (v) => _videoAspect = v,
                  ),
                  child: _TwoLine(label: 'Aspect ratio', value: _videoAspect),
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          _SettingCard(
            iconLeft: 38,
            chevronRight: 22.65,
            open: _openPicker == 'Video engine',
            onTap: (anchor) => _pick(
              anchor,
              'Video engine',
              [for (final m in ModelCatalog.videoModels) m.name, _cloudKey],
              _videoEngine,
              (v) {
                if (v == _cloudKey) {
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => showCloudKeySheet(context),
                  );
                } else {
                  _videoEngine = v;
                }
              },
            ),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '$_videoEngine '),
                  TextSpan(
                    text:
                        '${model.cloud!.resolution} · ≈\$${cost.toStringAsFixed(2)}',
                    style: const TextStyle(color: AppColors.textLabel),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.inter(
                size: 15,
                letterSpacing: AppText.track(15),
                height: 18 / 15,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _settings() {
    return Padding(
      padding: const EdgeInsets.only(left: 20, right: 21),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _SettingCard(
                  icon: const AppSvg('gallery', width: 24, height: 24),
                  iconLeft: 21,
                  textLeft: 11,
                  chevronRight: 20.65, // visible edge 21.5 (Figma)
                  open: _openPicker == 'Resolution',
                  onTap: (anchor) => _pick(
                    anchor,
                    'Resolution',
                    const ['1k', '2k', '4k'],
                    _resolution,
                    (v) => _resolution = v,
                  ),
                  child: _TwoLine(label: 'Resolution', value: _resolution),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _SettingCard(
                  icon: const AppSvg('scanning', width: 24, height: 24),
                  iconLeft: 19,
                  textLeft: 12,
                  chevronRight: 22.65, // visible edge 23.5 (Figma)
                  open: _openPicker == 'Aspect ratio',
                  onTap: (anchor) => _pick(
                    anchor,
                    'Aspect ratio',
                    const ['Auto', '1:1', '3:4', '4:3', '9:16', '16:9'],
                    _aspect,
                    (v) => _aspect = v,
                  ),
                  child: _TwoLine(label: 'Aspect ratio', value: _aspect),
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          _SettingCard(
            iconLeft: 38,
            chevronRight: 22.65, // visible edge 23.5 (Figma)
            open: _openPicker == 'All Models',
            onTap: (anchor) => _pick(
              anchor,
              'All Models',
              [for (final m in ModelCatalog.imageModels) m.name, _cloudKey],
              _engine,
              (v) {
                if (v == _cloudKey) {
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => showCloudKeySheet(context),
                  );
                } else {
                  _engine = v;
                }
              },
            ),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '$_engine '),
                  TextSpan(
                    text: _engineTag(ModelCatalog.imageByName(_engine)),
                    style: const TextStyle(color: AppColors.textLabel),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.inter(
                size: 15,
                letterSpacing: AppText.track(15),
                height: 18 / 15,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.mode, required this.onChanged});

  final CreateMode mode;
  final ValueChanged<CreateMode> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget label(String text, CreateMode m) {
      final selected = mode == m;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(m),
            child: Center(
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: AppText.inter(
                  size: 16,
                  weight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? Colors.black : Colors.white,
                ),
                child: Text(text),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      height: 55,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(32),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: mode == CreateMode.image
                ? Alignment.centerLeft
                : Alignment.centerRight,
            child: const FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: BrandPill(),
            ),
          ),
          Row(
            children: [
              label('Create Image'.tr, CreateMode.image),
              label('Create video · Soon'.tr, CreateMode.video),
            ],
          ),
        ],
      ),
    );
  }
}

class _StylePresetButton extends StatelessWidget {
  const _StylePresetButton({
    required this.label,
    required this.onTap,
    this.open = false,
  });

  final String label;

  /// Its menu is showing: the chevron turns to point up.
  final bool open;

  /// Called with this field's context, so the menu can attach to it.
  final ValueChanged<BuildContext> onTap;

  // Exported SVG (181×42, rx 21): white 30% → 10% from (21.6553, −45.7275)
  // to (33.9546, 49.3173), over a 25px backdrop blur.
  static const _fill = LinearGradient(
    begin: Alignment(21.6553 / 181 * 2 - 1, -45.7275 / 42 * 2 - 1),
    end: Alignment(33.9546 / 181 * 2 - 1, 49.3173 / 42 * 2 - 1),
    colors: [Color(0x4DFFFFFF), Color(0x1AFFFFFF)],
  );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Style preset: $label',
      child: GestureDetector(
        onTap: () => onTap(context),
        child: GlassBox(
          height: 42,
          radius: 21,
          blur: 25,
          gradient: _fill,
          child: Row(
            children: [
              const SizedBox(width: 6),
              Image.asset(
                'assets/images/style_realistic.png',
                width: 32,
                height: 32,
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.inter(
                    size: 15,
                    letterSpacing: AppText.track(15),
                    height: 18 / 15,
                  ),
                ),
              ),
              ChevronDown(open: open),
              // Visible edge 16.5 from the field edge (Figma), less the 0.85 bleed.
              const SizedBox(width: 15.65),
            ],
          ),
        ),
      ),
    );
  }
}

class _SmallChip extends StatelessWidget {
  const _SmallChip({
    required this.width,
    required this.icon,
    required this.iconLeft,
    required this.labelLeft,
    required this.label,
    required this.onTap,
    this.busy = false,
    this.busyIcon,
    this.semanticsValue,
  });

  final double width;
  final Widget icon;
  final double iconLeft;
  final double labelLeft;
  final String label;

  /// Called with this chip's context, so a menu can attach to it.
  final ValueChanged<BuildContext> onTap;

  /// Working: [busyIcon] replaces [icon].
  final bool busy;
  final Widget? busyIcon;
  final String? semanticsValue;

  @override
  Widget build(BuildContext context) {
    final shown = busy && busyIcon != null ? busyIcon! : icon;
    return Semantics(
      button: true,
      label: label,
      value: semanticsValue,
      child: GestureDetector(
        onTap: () => onTap(context),
        child: GlassBox(
          width: width,
          height: 37,
          radius: 70,
          fillOpacity: 0.2,
          gradient: AppGradients.glass(angleDeg: 171.3),
          child: Stack(
            children: [
              Positioned(
                left: iconLeft,
                top: 0,
                bottom: 0,
                child: Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: KeyedSubtree(
                      key: ValueKey(shown.runtimeType),
                      child: shown,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: labelLeft,
                top: 0,
                bottom: 0,
                child: Center(
                  child: Text(
                    label,
                    style: AppText.inter(
                      size: 15,
                      letterSpacing: AppText.track(15),
                      height: 18 / 15,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 24px round thumbnail of the picked reference image.
class _ReferenceThumb extends StatelessWidget {
  const _ReferenceThumb({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    final px = (24 * MediaQuery.devicePixelRatioOf(context)).round();
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.7)),
      ),
      child: ClipOval(
        child: Image.file(
          File(path),
          fit: BoxFit.cover,
          cacheWidth: px,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}

class _SettingCard extends StatelessWidget {
  const _SettingCard({
    required this.child,
    required this.onTap,
    required this.iconLeft,
    required this.chevronRight,
    this.icon,
    this.textLeft = 0,
    this.open = false,
  });

  /// Its menu is showing: the chevron turns to point up.
  final bool open;

  final Widget child;
  final Widget? icon;
  final double iconLeft;
  final double textLeft;
  final double chevronRight;

  /// Called with this field's context, so the menu can attach to it.
  final ValueChanged<BuildContext> onTap;

  // Exported SVG (196×52, rx 26): white 30% → 10% from (23.45, −56.615) to
  // (40.7728, 60.467), over a 25px backdrop blur. Relative to the box, as in
  // Figma, so the full-width model row scales it the same way.
  static const _fill = LinearGradient(
    begin: Alignment(23.45 / 196 * 2 - 1, -56.615 / 52 * 2 - 1),
    end: Alignment(40.7728 / 196 * 2 - 1, 60.467 / 52 * 2 - 1),
    colors: [Color(0x4DFFFFFF), Color(0x1AFFFFFF)],
  );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: () => onTap(context),
        child: GlassBox(
          height: 52,
          radius: 26,
          blur: 25,
          gradient: _fill,
          child: Row(
            children: [
              SizedBox(width: iconLeft),
              if (icon != null) ...[icon!, SizedBox(width: textLeft)],
              Expanded(child: child),
              ChevronDown(open: open),
              SizedBox(width: chevronRight),
            ],
          ),
        ),
      ),
    );
  }
}

class _TwoLine extends StatelessWidget {
  const _TwoLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final style = AppText.inter(
      size: 14,
      letterSpacing: AppText.track(14),
      height: 18 / 14,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style.copyWith(color: AppColors.textLabel),
        ),
        Text(value, maxLines: 1, style: style),
      ],
    );
  }
}

class _GenerateButton extends StatelessWidget {
  const _GenerateButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: GenerationService.instance,
      builder: (context, _) {
        final job = GenerationService.instance.current;
        final running = job != null && job.active;
        final f = running ? job.fraction : null;
        final cost = Get.isRegistered<StudioController>()
            ? Get.find<StudioController>().calculatedCreditCost
            : 0;
        final baseLabel = cost > 0 ? 'Generate · $cost Cr' : 'Generate · Free';
        final label = running
            ? (f == null
                  ? 'Generating… · view'
                  : 'Generating ${(f * 100).round()}% · view')
            : baseLabel;
        return Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          child: GestureDetector(
            onTap: onTap,
            child: SizedBox(
              height: 66,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(100),
                child: BrandPill(
                  child: Stack(
                    children: [
                      if (running && f != null)
                        Positioned.fill(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: f.clamp(0.0, 1.0),
                              child: ColoredBox(
                                color: Colors.white.withValues(alpha: 0.28),
                              ),
                            ),
                          ),
                        ),
                      Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (running) ...[
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.black,
                                ),
                              ),
                              const SizedBox(width: 10),
                            ],
                            Text(
                              label,
                              style: AppText.inter(
                                size: 16,
                                weight: FontWeight.w600,
                                color: Colors.black,
                                letterSpacing: AppText.track(16),
                                height: 19.8 / 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
