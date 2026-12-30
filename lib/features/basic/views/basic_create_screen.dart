import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';

import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../data/template_remote_datasource.dart';
import '../services/basic_compose.dart';
import 'basic_text_layers.dart';

import '../../../core/design/designer_ai_facade.dart' hide ImageUtils;
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../auth/presentation/widgets/guest_auth_gate.dart';
import '../../../core/design/template_photos.dart';
import '../../../core/utils/permission_helper.dart';
import '../../../core/design/craft_theme.dart';
import '../../../shared/widgets/designer/common.dart';
import '../../../shared/widgets/designer/top_notification.dart';
import '../../../shared/widgets/image_upload_overlay.dart';
import '../../studio/presentation/views/result_screen.dart';
import 'basic_home_screen.dart' show BasicSuggestion;

/// Basic Mode's create page (Figma "AeoCraftAI Basic Mode" → "3rd"), opened
/// from a suggestion's Create button with that suggestion's picture.
///
/// Laid out in the 440-wide design's coordinates, the header under the
/// status bar like every other screen (design header top: 49). The Image /
/// Video switch and removing the photo work; the preset, resolution, aspect
/// ratio, add-photo and Generate controls are shown as designed and do
/// nothing yet.
class BasicCreateScreen extends StatefulWidget {
  const BasicCreateScreen({super.key, required this.card});

  final BasicSuggestion card;

  /// Tests: returns a photo path instead of opening the gallery.
  @visibleForTesting
  static Future<String?> Function(String slot)? pickForTest;

  @override
  State<BasicCreateScreen> createState() => _BasicCreateScreenState();
}

enum _Slot {
  male('Male'),
  female('Female');

  const _Slot(this.label);
  final String label;
}

class _BasicCreateScreenState extends State<BasicCreateScreen> {
  /// 0: Create Image, 1: Create video.
  int _tab = 0;
  final _photos = <_Slot, String>{};

  /// "3rd b": the captions on the template (starting with the template's
  /// own), and the one being edited.
  late final List<TextLayer> _layers = [
    if ((widget.card.overlay ?? '').isNotEmpty)
      TextLayer(text: widget.card.overlay!, centre: BasicCompose.captionCentre),
  ];
  int? _selected;

  /// The picture, for turning finger positions into design units.
  final _pictureKey = GlobalKey();

  /// Create video's template clip, playing (with its sound, looping) in
  /// place of the picture once it's ready.
  VideoPlayerController? _video;
  bool _videoReady = false;

  /// The edit area: the 388×514 picture, or on Create video with a clip,
  /// the clip's own shape (as tall, narrower) so none of it is cropped.
  Size get _stage {
    if (_tab != 1 || widget.card.videoPath == null) return BasicCompose.size;
    final v = _video?.value;
    final clip = v != null && v.isInitialized ? v.size : const Size(9, 16);
    return BasicCompose.stageFor(clip);
  }

  /// Keeps each text at the same place across the width when the edit
  /// area changes size.
  void _restage(Size from, Size to) {
    if (from == to) return;
    for (final l in _layers) {
      l.centre = Offset(
        (l.centre.dx * to.width / from.width).clamp(0, to.width),
        (l.centre.dy * to.height / from.height).clamp(0, to.height),
      );
    }
  }

  void _startVideo() {
    final path = widget.card.videoPath;
    if (path == null || _video != null) return;
    final isRemote = path.startsWith('http://') || path.startsWith('https://');
    final v = _video = isRemote
        ? VideoPlayerController.networkUrl(Uri.parse(path))
        : VideoPlayerController.asset(path);
    v.initialize().then(
      (_) async {
        if (!mounted || _video != v) return;
        await v.setLooping(true);
        await v.setVolume(1);
        if (_tab == 1 && _visible) await v.play();
        if (!mounted) return;
        final before = _stage;
        setState(() {
          _videoReady = true;
          _restage(before, _stage);
        });
      },
      onError: (Object _) {
        // No preview (the picture stays); the export reads the file itself.
      },
    );
  }

  @override
  void dispose() {
    _video?.dispose();
    super.dispose();
  }

  bool get _compose => widget.card.compose;

  TextLayer? get _current => _selected == null ? null : _layers[_selected!];

  Offset? _toPicture(Offset global) {
    final box = _pictureKey.currentContext?.findRenderObject();
    if (box is! RenderBox) return null;
    return box.globalToLocal(global);
  }

  // Dragging and pinching a caption.
  Offset _grab = Offset.zero;
  double _startScale = 1;

  void _moveStart(int i, ScaleStartDetails d) {
    final p = _toPicture(d.focalPoint);
    setState(() => _selected = i);
    _grab = p == null ? Offset.zero : _layers[i].centre - p;
    _startScale = _layers[i].scale;
  }

  void _moveUpdate(int i, ScaleUpdateDetails d) {
    final p = _toPicture(d.focalPoint);
    if (p == null) return;
    final c = p + _grab;
    setState(() {
      _layers[i]
        ..centre = Offset(
          c.dx.clamp(0, _stage.width),
          c.dy.clamp(0, _stage.height),
        )
        ..scale = (_startScale * d.scale).clamp(0.4, 3.0);
    });
  }

  void _removeLayer(int i) {
    HapticFeedback.lightImpact();
    setState(() {
      _layers.removeAt(i);
      _selected = null;
    });
  }

  /// The layer the colour and animation tools change: the selected one,
  /// else the newest.
  TextLayer? _target() {
    if (_layers.isEmpty) {
      _toast('Add text first with the first Aa');
      return null;
    }
    _selected ??= _layers.length - 1;
    return _layers[_selected!];
  }

  /// First Aa: write text (a new caption, or the selected one) and pick
  /// its font style.
  Future<void> _textTool({bool add = false}) async {
    final editing = add ? null : _current;
    final field = TextEditingController(text: editing?.text ?? '');
    var font = editing?.font ?? TextFont.boldItalic;
    final done = await showTextToolSheet<bool>(
      context,
      title: editing == null ? 'Add text' : 'Edit text',
      builder: (context, set) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: field,
            autofocus: true,
            maxLength: 40,
            textCapitalization: TextCapitalization.sentences,
            style: AppText.inter(size: 16),
            cursorColor: Colors.white,
            onChanged: (_) => set(() {}),
            decoration: InputDecoration(
              hintText: 'Type any text'.tr,
              hintStyle: AppText.inter(size: 16, color: AppColors.textMuted),
              counterStyle: AppText.inter(size: 11, color: AppColors.textMuted),
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Font style',
            style: AppText.inter(size: 13, color: AppColors.textMuted),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: TextFont.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                final f = TextFont.values[i];
                final on = f == font;
                return Semantics(
                  button: true,
                  selected: on,
                  label: 'Font ${f.label}',
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      set(() => font = f);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 86,
                      decoration: BoxDecoration(
                        color: on ? Colors.white : AppColors.surface,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            f.shown('Aa'),
                            style: f
                                .style(24)
                                .copyWith(
                                  color: on ? Colors.black : Colors.white,
                                  shadows: f == TextFont.shadow && !on
                                      ? null
                                      : const [],
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            f.label,
                            style: AppText.inter(
                              size: 11,
                              color: on ? Colors.black : AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          _SheetButton(
            label: editing == null ? 'Add to picture' : 'Done',
            onTap: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (done != true || !mounted) return;
    final text = field.text.trim();
    setState(() {
      if (editing != null) {
        if (text.isEmpty) {
          _layers.remove(editing);
          _selected = null;
        } else {
          editing
            ..text = text
            ..font = font;
        }
      } else if (text.isNotEmpty) {
        // New captions start in the middle, a little lower each time.
        final n = _layers.length;
        _layers.add(
          TextLayer(
            text: text,
            font: font,
            centre: Offset(
              _stage.width / 2,
              (150.0 + 60 * n) % (_stage.height - 80) + 40,
            ),
          ),
        );
        _selected = _layers.length - 1;
      }
    });
  }

  /// Second Aa: the text's colour (theme colours or a custom one).
  Future<void> _colorTool() async {
    final layer = _target();
    if (layer == null) return;
    var custom = HSVColor.fromColor(layer.paint.color ?? AppColors.brandPink);
    await showTextToolSheet<void>(
      context,
      title: 'Text colour',
      builder: (context, set) {
        void pick(TextPaint p) {
          HapticFeedback.selectionClick();
          setState(() => layer.paint = p);
          set(() {});
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Theme colours',
              style: AppText.inter(size: 13, color: AppColors.textMuted),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final (i, p) in TextPaint.themes.indexed)
                  Semantics(
                    button: true,
                    selected: layer.paint.same(p),
                    label: 'Colour ${i + 1}',
                    child: GestureDetector(
                      onTap: () => pick(p),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: p.color,
                          gradient: p.gradient,
                          border: Border.all(
                            color: layer.paint.same(p)
                                ? Colors.white
                                : Colors.white24,
                            width: layer.paint.same(p) ? 3 : 1,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Text(
                  'Custom colour',
                  style: AppText.inter(size: 13, color: AppColors.textMuted),
                ),
                const Spacer(),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: custom.toColor(),
                    border: Border.all(color: Colors.white54),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ColorPick(
              hsv: custom,
              onChanged: (c) {
                custom = c;
                setState(() => layer.paint = TextPaint.solid(c.toColor()));
                set(() {});
              },
            ),
            const SizedBox(height: 16),
            _SheetButton(
              label: 'Done',
              onTap: () => Navigator.of(context).pop(),
            ),
          ],
        );
      },
    );
  }

  /// Third Aa: how the text animates.
  Future<void> _animTool() async {
    final layer = _target();
    if (layer == null) return;
    await showTextToolSheet<void>(
      context,
      title: 'Text animation',
      builder: (context, set) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.9,
            children: [
              for (final a in TextAnim.values)
                Semantics(
                  button: true,
                  selected: layer.anim == a,
                  label: 'Animation ${a.label}',
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => layer.anim = a);
                      set(() {});
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: layer.anim == a
                              ? AppColors.brandPink
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            height: 40,
                            child: Center(
                              child: AnimLoop(
                                builder: (context, t) => LayerText(
                                  text: 'Aa',
                                  font: layer.font,
                                  paint: layer.paint,
                                  anim: a,
                                  size: 24,
                                  t: t,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            a.label,
                            style: AppText.inter(
                              size: 11,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _SheetButton(label: 'Done', onTap: () => Navigator.of(context).pop()),
        ],
      ),
    );
  }

  void _toast(String text, {NotifyKind kind = NotifyKind.info}) =>
      TopNotification.show(context, text, kind: kind);

  Future<void> _pick(_Slot slot) async {
    await ImageUploadTracker.pick(() async {
      try {
        final fake = BasicCreateScreen.pickForTest;
        final String? picked;
        if (fake != null) {
          picked = await fake(slot.label);
        } else {
          final f = await AppPermissionHelper.pickImageSafely(
            source: ImageSource.gallery,
            context: context,
            maxWidth: 2048,
            maxHeight: 2048,
            imageQuality: 95,
          );
          picked = f == null ? null : await TemplatePhotos.instance.add(f.path);
        }
        if (picked == null || !mounted) return;
        HapticFeedback.lightImpact();
        setState(() => _photos[slot] = picked!);
      } catch (_) {
        if (mounted) _toast('Couldn’t open that image', kind: NotifyKind.error);
      }
    });
  }

  /// The photos in the template's left-to-right order (male, then female).
  List<String> get _faces => [for (final s in _Slot.values) ?_photos[s]];

  Future<void> _start() async {
    if (!await GuestAuthGate.ensureSignedIn(context)) return;
    if (Get.isRegistered<AuthController>()) {
      final valid = await Get.find<AuthController>().verifyActiveSession();
      if (!valid || !mounted) return;
    }
    final card = widget.card;
    if (_compose) return _startCompose();
    final faces = _faces;
    if (faces.isEmpty) {
      _toast(
        card.couple
            ? 'Add the Male and Female photos first'.tr
            : 'Add your photo first'.tr,
      );
      return;
    }
    if (card.couple && faces.length < 2) {
      _toast(
        'This template has two people: add the '
        '${_photos.containsKey(_Slot.male) ? 'Female' : 'Male'} photo too',
      );
      return;
    }
    final service = GenerationService.instance;
    if (service.busy) {
      _toast('A generation is already in progress. Please wait for it to finish.');
      return;
    }
    HapticFeedback.mediumImpact();
    // Basic mode Video runs locally without any AI model and is not saved to Library.
    if (_tab != 0) {
      final localLayers = [
        for (final l in _layers)
          TextLayer(
            text: l.text,
            centre: l.centre,
            font: l.font,
            paint: l.paint,
            anim: l.anim,
            scale: l.scale,
          ),
      ];
      final job = service.submitTool(
        ToolTask(
          tool: card.title,
          summary: card.title,
          label: card.title,
          saveToLibrary: false,
          runVideo: (card.videoPath != null && card.videoPath!.isNotEmpty)
              ? (ctx) {
                  ctx.note('Preparing local video…');
                  return ToolEngine.resolveLocalVideo(card.videoPath!);
                }
              : null,
          run: (ctx) async {
            ctx.note('Preparing local video…');
            final localTemplate = await TemplateRemoteDataSource()
                .resolveCachedMediaFile(card.imagePath);
            return BasicCompose.render(
              templateAsset: localTemplate,
              photoPath: faces.first,
              layers: localLayers,
            );
          },
        ),
      );
      if (job != null && mounted) _open(job);
      return;
    }
    final scene = card.scene.isEmpty ? card.title : card.scene;
    final refBytes = File(faces.first).readAsBytesSync();
    final job = service.submit(
      GenRequest(
        model: ModelCatalog.auto,
        prompt:
            '$scene. Place the reference subject cleanly into the scene with natural lighting.',
        width: 720,
        height: 960,
        seed: math.Random().nextInt(1 << 31),
        aspect: '3:4',
        durationSec: 0,
        referencePng: refBytes,
      ),
      GenSettings(
        resolution: 'Standard',
        aspect: '3:4',
        style: card.title,
        hasReference: true,
      ),
    );
    if (job == null && !service.busy) {
      _toast('Could not start generation'.tr, kind: NotifyKind.error);
      return;
    }
    if (job != null && mounted) _open(job);
  }

  /// "3rd b": the photo and caption on the template, drawn on the phone.
  Future<void> _startCompose() async {
    final card = widget.card;
    final photo = _photos[_Slot.male];
    if (photo == null) {
      _toast('Add your photo first'.tr);
      return;
    }
    final service = GenerationService.instance;
    if (service.busy) {
      _toast('A generation is already in progress. Please wait for it to finish.');
      return;
    }
    HapticFeedback.mediumImpact();
    // A copy, so later edits don't change a picture being made.
    final layers = [
      for (final l in _layers)
        TextLayer(
          text: l.text,
          centre: l.centre,
          font: l.font,
          paint: l.paint,
          anim: l.anim,
          scale: l.scale,
        ),
    ];
    final isVideoTab = _tab != 0;
    final hasVideoAsset =
        card.videoPath != null && card.videoPath!.isNotEmpty;
    final job = service.submitTool(
      ToolTask(
        tool: card.title,
        summary: card.title,
        label: card.title,
        saveToLibrary: !isVideoTab,
        runVideo: (isVideoTab && hasVideoAsset)
            ? (ctx) async {
                ctx.note('Preparing local video…');
                final vSize = _video?.value.size;
                final outSize = (vSize != null && vSize.width > 0 && vSize.height > 0)
                    ? vSize
                    : const Size(1080, 1920);
                final overlayImg = await BasicCompose.render(
                  templateAsset: null,
                  photoPath: photo,
                  layers: layers,
                  out: outSize,
                );
                final bd = await overlayImg.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                overlayImg.dispose();
                if (bd == null) {
                  return ToolEngine.resolveLocalVideo(card.videoPath!);
                }
                final overlayBytes = bd.buffer.asUint8List();
                ctx.note('Rendering video with your photo & text…');
                return ToolEngine.composeVideoOverlay(
                  videoSource: card.videoPath!,
                  overlayPng: overlayBytes,
                );
              }
            : null,
        run: (ctx) async {
          ctx.note('Placing your photo…');
          final localTemplate = await TemplateRemoteDataSource()
              .resolveCachedMediaFile(card.imagePath);
          return BasicCompose.render(
            templateAsset: localTemplate,
            photoPath: photo,
            layers: layers,
          );
        },
      ),
    );
    if (job != null && mounted) _open(job);
  }

  /// Whether this page is on screen (the clip's sound stops while the
  /// result is open).
  bool _visible = true;

  Future<void> _open(GenJob job) async {
    _visible = false;
    await _video?.pause();
    if (!mounted) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => ResultScreen(job: job)));
    _visible = true;
    if (mounted && _tab == 1) await _video?.play();
  }

  static const _frameH = 956.0;

  /// The design's frosted fills (from its SVG exports), for the 181×42
  /// preset pill and the 196×52 option pills.
  static const _presetFill = LinearGradient(
    begin: Alignment(21.6553 / 181 * 2 - 1, -45.7275 / 42 * 2 - 1),
    end: Alignment(33.9546 / 181 * 2 - 1, 49.3173 / 42 * 2 - 1),
    colors: [Color(0x4DFFFFFF), Color(0x1AFFFFFF)],
  );
  static const _optionFill = LinearGradient(
    begin: Alignment(23.45 / 196 * 2 - 1, -56.615 / 52 * 2 - 1),
    end: Alignment(40.7728 / 196 * 2 - 1, 60.467 / 52 * 2 - 1),
    colors: [Color(0x4DFFFFFF), Color(0x1AFFFFFF)],
  );

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final headerTop = pad.top + 8;
    final o = headerTop - 49;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: SizedBox(
            height: math.max(box.maxHeight, _frameH + o + pad.bottom),
            child: Stack(
              children: [
                GlowBackground(dy: o),
                Positioned(
                  left: 0,
                  right: 0,
                  top: headerTop,
                  child: const AppHeader(leading: AppBackButton()),
                ),
                ..._tabs(o),
                if (_compose)
                  ..._composePanel(o)
                else ...[
                  ..._panel(o),
                  ..._options(o),
                ],
                _generate(o),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _at(
    double left,
    double top,
    double o,
    Widget child, {
    double? w,
    double? h,
  }) => Positioned(left: left, top: top + o, width: w, height: h, child: child);

  List<Widget> _tabs(double o) {
    Widget label(String text, int i) => Text(
      text,
      style: AppText.inter(
        size: 16,
        weight: _tab == i ? FontWeight.w600 : FontWeight.w400,
        color: _tab == i ? Colors.black : Colors.white,
      ),
    );
    void pick(int i) {
      if (i == _tab) return;
      HapticFeedback.selectionClick();
      final before = _stage;
      setState(() {
        _tab = i;
        _restage(before, _stage);
      });
      if (i == 1) {
        _startVideo();
        _video?.play();
      } else {
        _video?.pause();
      }
    }

    return [
      _at(
        16,
        135,
        o,
        const DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.all(Radius.circular(32)),
          ),
        ),
        w: 408,
        h: 55,
      ),
      // The selected half's brand pill, sliding between the two.
      AnimatedPositioned(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        left: _tab == 0 ? 20 : 217,
        top: 139 + o,
        width: 203,
        height: 47,
        child: const BrandPill(),
      ),
      // Labels where the design has them; "Create video" centres on its
      // pill only while selected.
      for (final (i, text) in [(0, 'Create Image'), (1, 'Create video')])
        AnimatedPositioned(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          left: i == 0 ? 20 : (_tab == 1 ? 217 : 203),
          top: 139 + o,
          width: 203,
          height: 47,
          child: Semantics(
            button: true,
            selected: _tab == i,
            label: text,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => pick(i),
              child: Center(child: ExcludeSemantics(child: label(text, i))),
            ),
          ),
        ),
    ];
  }

  List<Widget> _panel(double o) {
    return [
      _at(
        16,
        203,
        o,
        const DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.all(Radius.circular(32)),
          ),
        ),
        w: 408,
        h: 544,
      ),
      _at(
        46,
        233,
        o,
        Text('Select Style Preset', style: AppText.inter(size: 16)),
      ),
      // Style preset.
      _at(
        222,
        220,
        o,
        GlassBox(
          radius: 70,
          gradient: _presetFill,
          child: Stack(
            children: [
              Positioned(
                left: 6,
                top: 5,
                child: ClipOval(
                  child: Image.asset(
                    'assets/images/basic/preset_realistic.png',
                    width: 32,
                    height: 32,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              Positioned(
                left: 51,
                top: 12,
                child: Text(
                  'Realistic',
                  style: AppText.inter(
                    size: 15,
                    letterSpacing: AppText.track(15),
                    height: 18 / 15,
                  ),
                ),
              ),
              const Positioned(left: 161, top: 15, child: ChevronDown()),
            ],
          ),
        ),
        w: 181,
        h: 42,
      ),
      _at(
        26,
        273,
        o,
        ClipRRect(
          borderRadius: BorderRadius.circular(25),
          child: FeedPostImage(widget.card.imagePath, fit: BoxFit.cover),
        ),
        w: 388,
        h: 373,
      ),
      // The user's own photos: a Male and a Female slot, both empty until
      // they add one (nothing is pre-filled).
      for (final (i, slot) in _Slot.values.indexed)
        ..._photoSlot(slot, 32 + i * 82.94, o),
    ];
  }

  /// One photo slot at design x [left]: the add button, or the photo with
  /// its remove button, and the slot's label underneath.
  List<Widget> _photoSlot(_Slot slot, double left, double o) {
    final path = _photos[slot];
    return [
      _at(
        left,
        660.37,
        o,
        Semantics(
          button: true,
          label: path == null
              ? 'Add ${slot.label} photo'
              : '${slot.label} photo, tap to change',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _pick(slot),
            child: path == null
                ? const Stack(
                    alignment: Alignment.center,
                    children: [
                      _BasicSvg('add_circle', 72.061, 72.061),
                      _BasicSvg('add_plus', 16.3158, 16.3158),
                    ],
                  )
                : ClipOval(
                    child: Image.file(
                      File(path),
                      fit: BoxFit.cover,
                      cacheWidth: 216,
                    ),
                  ),
          ),
        ),
        w: 72.061,
        h: 72.061,
      ),
      if (path != null)
        _at(
          left + 46.23,
          653.57,
          o,
          Semantics(
            button: true,
            label: 'Remove ${slot.label} photo',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.lightImpact();
                setState(() => _photos.remove(slot));
              },
              child: Transform.rotate(
                angle: math.pi / 4,
                child: const Stack(
                  alignment: Alignment.center,
                  children: [
                    _BasicSvg('remove_circle', 25.958, 25.958),
                    _BasicSvg('remove_plus', 10.7414, 10.7413),
                  ],
                ),
              ),
            ),
          ),
          w: 36.711,
          h: 36.711,
        ),
      _at(
        left,
        733.5,
        o,
        ExcludeSemantics(
          child: Text(
            slot.label,
            textAlign: TextAlign.center,
            style: AppText.inter(
              size: 11,
              color: AppColors.textMuted,
              height: 1,
            ),
          ),
        ),
        w: 72.061,
      ),
    ];
  }

  /// Figma "3rd b": the template large with the photo and caption on it,
  /// and the photo slot under it.
  List<Widget> _composePanel(double o) {
    final photo = _photos[_Slot.male];
    const pic = BasicCompose.circle;
    return [
      _at(
        16,
        203,
        o,
        const DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.all(Radius.circular(32)),
          ),
        ),
        w: 408,
        h: 624,
      ),
      _at(
        26 + (BasicCompose.size.width - _stage.width) / 2,
        213,
        o,
        ClipRRect(
          key: _pictureKey,
          borderRadius: BorderRadius.circular(25),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Tapping the picture (not a caption) deselects.
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _selected = null),
                child: _tab == 1 && _videoReady
                    ? FittedBox(
                        // Same shape as the edit area: nothing is cut off.
                        fit: BoxFit.cover,
                        clipBehavior: Clip.hardEdge,
                        child: SizedBox.fromSize(
                          size: _video!.value.size,
                          child: VideoPlayer(_video!),
                        ),
                      )
                    : FeedPostImage(widget.card.imagePath, fit: BoxFit.cover),
              ),
              if (photo != null)
                Positioned.fromRect(
                  rect: pic,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(BasicCompose.ring),
                      child: ClipOval(
                        child: Image.file(
                          File(photo),
                          fit: BoxFit.cover,
                          alignment: const Alignment(0, -0.3),
                          cacheWidth: 372,
                        ),
                      ),
                    ),
                  ),
                ),
              for (final (i, l) in _layers.indexed) _layerWidget(i, l),
            ],
          ),
        ),
        w: _stage.width,
        h: _stage.height,
      ),
      // The photo slot (design: photo 72 at 32, 740.8; remove at 78.23, 734).
      if (photo == null)
        _at(
          32,
          740.8,
          o,
          Semantics(
            button: true,
            label: 'Add photo',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _pick(_Slot.male),
              child: const Stack(
                alignment: Alignment.center,
                children: [
                  _BasicSvg('add_circle', 72.061, 72.061),
                  _BasicSvg('add_plus', 16.3158, 16.3158),
                ],
              ),
            ),
          ),
          w: 72.061,
          h: 72.061,
        )
      else ...[
        _at(
          32,
          740.8,
          o,
          Semantics(
            button: true,
            label: 'Your photo, tap to change',
            child: GestureDetector(
              onTap: () => _pick(_Slot.male),
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(1),
                  child: ClipOval(
                    child: Image.file(
                      File(photo),
                      fit: BoxFit.cover,
                      cacheWidth: 216,
                    ),
                  ),
                ),
              ),
            ),
          ),
          w: 72.061,
          h: 72.061,
        ),
        _at(
          78.23,
          734,
          o,
          Semantics(
            button: true,
            label: 'Remove photo',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.lightImpact();
                setState(() => _photos.remove(_Slot.male));
              },
              child: Transform.rotate(
                angle: math.pi / 4,
                child: const Stack(
                  alignment: Alignment.center,
                  children: [
                    _BasicSvg('remove_circle', 25.958, 25.958),
                    _BasicSvg('remove_plus', 10.7414, 10.7413),
                  ],
                ),
              ),
            ),
          ),
          w: 36.711,
          h: 36.711,
        ),
      ],
      // The text tools (design: 66px circles at 208, 278, 348). Animation
      // is for videos only, so Create Image has the first two, kept to the
      // right.
      for (final (i, tool) in [
        ('Text and font style', _textTool),
        ('Text colour', _colorTool),
        if (_tab == 1) ('Text animation', _animTool),
      ].indexed)
        _at(
          (_tab == 1 ? 208 : 278) + 70.0 * i,
          744,
          o,
          Semantics(
            button: true,
            label: tool.$1,
            excludeSemantics: true,
            child: _PressGenerate(
              onTap: () => tool.$2(),
              child: _AaButton(kind: i, layer: _current ?? _layers.lastOrNull),
            ),
          ),
          w: 66,
          h: 66,
        ),
    ];
  }

  /// Whether [l] plays its animation here (videos only: a picture is
  /// still).
  bool _animates(TextLayer l) => _tab == 1 && l.anim != TextAnim.none;

  /// One caption on the picture: drag to move it anywhere, pinch to size
  /// it, tap to select (tap again to edit); the selected one shows a red
  /// remove button at its top right.
  Widget _layerWidget(int i, TextLayer l) {
    final on = _selected == i;
    // Padded so the remove button (outside the text) can still be tapped;
    // symmetric, so the text stays centred on its point.
    const padX = 30.0, padY = 14.0;
    return Positioned(
      left: l.centre.dx,
      top: l.centre.dy,
      child: FractionalTranslation(
        translation: const Offset(-0.5, -0.5),
        child: Semantics(
          container: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (on) {
                _textTool();
              } else {
                HapticFeedback.selectionClick();
                setState(() => _selected = i);
              }
            },
            onScaleStart: (d) => _moveStart(i, d),
            onScaleUpdate: (d) => _moveUpdate(i, d),
            // The remove button sits in the padding (a Stack can't be tapped
            // outside its own box), over the text's top-right corner as in
            // the design.
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: padX,
                    vertical: padY,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: _stage.width - 24),
                    child: Semantics(
                      button: true,
                      selected: on,
                      label: 'Text: ${l.text}',
                      hint: on ? 'Tap to edit, drag to move' : 'Tap to select',
                      excludeSemantics: true,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: on ? Colors.white70 : Colors.transparent,
                            width: 1,
                          ),
                        ),
                        child: AnimLoop(
                          enabled: _animates(l),
                          builder: (context, t) => LayerText(
                            text: l.text,
                            font: l.font,
                            paint: l.paint,
                            anim: _tab == 1 ? l.anim : TextAnim.none,
                            size: TextLayer.baseSize * l.scale,
                            maxWidth: _stage.width - 24,
                            t: t,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (on)
                  Positioned(
                    right: padX - 22,
                    top: 0,
                    child: Semantics(
                      button: true,
                      label: 'Remove text',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _removeLayer(i),
                        child: SizedBox(
                          width: 28,
                          height: 28,
                          child: Center(
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: const Color(0xCC141720),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.28),
                                ),
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _options(double o) {
    Widget option(
      String icon,
      String label,
      String value,
      double iconTop,
      double textTop,
    ) {
      return GlassBox(
        radius: 100,
        gradient: _optionFill,
        child: Stack(
          children: [
            Positioned(
              left: icon == 'gallery' ? 21 : 19,
              top: iconTop,
              child: AppSvg(icon, width: 24, height: 24),
            ),
            Positioned(
              left: icon == 'gallery' ? 56 : 55,
              top: textTop,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$label\n',
                      style: const TextStyle(color: AppColors.textLabel),
                    ),
                    TextSpan(text: value),
                  ],
                ),
                style: AppText.inter(
                  size: 14,
                  letterSpacing: AppText.track(14),
                  height: 18 / 14,
                ),
              ),
            ),
            Positioned(
              left: icon == 'gallery' ? 174.5 : 172.5,
              top: 23,
              child: const ChevronDown(),
            ),
          ],
        ),
      );
    }

    return [
      _at(
        20,
        759,
        o,
        option('gallery', 'Resolution', '2k', 15, 8),
        w: 196,
        h: 52,
      ),
      _at(
        223,
        759,
        o,
        option('scanning', 'Aspect ratio', 'Auto', 13, 7),
        w: 196,
        h: 52,
      ),
    ];
  }

  Widget _generate(double o) {
    return _at(
      26,
      858,
      o,
      Semantics(
        button: true,
        label: _compose ? 'Create' : 'Generate',
        excludeSemantics: true,
        child: _PressGenerate(
          onTap: _start,
          child: BrandPill(
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AppSvg(
                    'fab_sparkle',
                    width: 22,
                    height: 26,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _compose || _tab != 0
                        ? (_tab != 0
                              ? 'Create Video'.tr
                              : 'Create | ${widget.card.cost}')
                        : 'Generate | ${widget.card.cost}',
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
          ),
        ),
      ),
      w: 388,
      h: 56,
    );
  }
}

class _BasicSvg extends StatelessWidget {
  const _BasicSvg(this.name, this.width, this.height);

  final String name;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/images/basic/$name.svg',
    width: width,
    height: height,
  );
}

/// Generate's tap: a light press-in, then [onTap].
class _PressGenerate extends StatefulWidget {
  const _PressGenerate({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  State<_PressGenerate> createState() => _PressGenerateState();
}

class _PressGenerateState extends State<_PressGenerate> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => setState(() => _down = true),
    onTapCancel: () => setState(() => _down = false),
    onTapUp: (_) => setState(() => _down = false),
    onTap: widget.onTap,
    child: AnimatedScale(
      scale: _down ? 0.97 : 1,
      duration: const Duration(milliseconds: 120),
      child: widget.child,
    ),
  );
}

/// One of the three 66px "Aa" text tools (Figma "3rd b"): white, then two
/// in the brand gradient; the third plays the text animation.
class _AaButton extends StatelessWidget {
  const _AaButton({required this.kind, this.layer});

  /// 0 text, 1 colour, 2 animation.
  final int kind;
  final TextLayer? layer;

  static const _fill = LinearGradient(
    begin: Alignment(7.89642 / 33 - 1, -71.8575 / 33 - 1),
    end: Alignment(72.4936 / 33 - 1, 43.9754 / 33 - 1),
    colors: [Color(0x4DFFFFFF), Color(0x1AFFFFFF)],
  );

  @override
  Widget build(BuildContext context) {
    final font = TextFont.boldItalic;
    // Colour shows the chosen colour; animation plays the chosen one (Pop
    // until one is picked).
    final paint = switch (kind) {
      0 => TextPaint.white,
      1 =>
        layer == null || layer!.paint.same(TextPaint.white)
            ? const TextPaint.gradient(AppGradients.brand)
            : layer!.paint,
      _ => const TextPaint.gradient(AppGradients.brand),
    };
    final anim = kind == 2
        ? (layer == null || layer!.anim == TextAnim.none
              ? TextAnim.pop
              : layer!.anim)
        : TextAnim.none;
    return GlassBox(
      width: 66,
      height: 66,
      radius: 33,
      blur: 34,
      gradient: _fill,
      child: Center(
        child: AnimLoop(
          enabled: kind == 2,
          builder: (context, t) => LayerText(
            text: 'Aa',
            font: font,
            paint: paint,
            anim: anim,
            size: 23.467,
            t: t,
          ),
        ),
      ),
    );
  }
}

/// The tool sheets' full-width brand button.
class _SheetButton extends StatelessWidget {
  const _SheetButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      child: SizedBox(
        height: 56,
        child: BrandPill(
          child: Center(
            child: Text(
              label,
              style: AppText.inter(
                size: 15.sp,
                weight: FontWeight.w600,
                color: Colors.black,
                letterSpacing: AppText.track(15),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
