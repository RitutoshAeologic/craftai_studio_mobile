import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/utils/permission_helper.dart';
import '../../auth/presentation/widgets/guest_auth_gate.dart';
import '../../studio/presentation/controllers/studio_controller.dart';

import '../../../core/design/designer_ai_facade.dart';
import '../../../core/design/designer_catalog.dart';
import '../../../core/design/template_photos.dart';
import '../../../core/design/craft_theme.dart';
import '../../../shared/widgets/designer/common.dart';
import '../../../shared/widgets/designer/dropdown_menu.dart';
import '../../../shared/widgets/designer/retro_print.dart';
import '../../../shared/widgets/designer/top_notification.dart';
import '../../../shared/widgets/image_upload_overlay.dart';
import '../../../features/studio/presentation/views/result_screen.dart';
import '../../../features/tools/views/tool_screen.dart' show CheckerboardPainter, OptionCard, ToolButton;

/// A Trending Ideas template whose prompt stays hidden: the user adds their
/// photo(s), picks a variation where the template has them (an age, a
/// scene, a sticker style, a look), and it is made in the cloud. Each
/// [TemplateLayout] gets a screen suited to what it does.
class TemplateScreen extends StatefulWidget {
  const TemplateScreen({super.key, required this.idea});

  final TrendingIdea idea;

  /// Stands in for the gallery (and the app's photo copies) in tests:
  /// returns paths for up to `room` photos.
  @visibleForTesting
  static Future<List<String>> Function(int room)? pickForTest;

  @override
  State<TemplateScreen> createState() => _TemplateScreenState();
}

class _TemplateScreenState extends State<TemplateScreen> {
  static const _aspects = ['Auto', '1:1', '3:4', '4:3', '9:16', '16:9'];

  /// Stores the active job's inputs by [TrendingIdea.label] so re-entering
  /// a template while its background generation is still running restores
  /// the exact photos and options that started it.
  static final Map<String, ({List<String> photos, int choice, String aspect, String customText})>
      _activeJobDrafts = {};

  /// Added photos, one per person, in the order added.
  final List<String> _photos = [];
  late int _choice = widget.idea.initialChoice;
  final _custom = TextEditingController();
  String _aspect = 'Auto';
  bool _aspectOpen = false;

  TrendingIdea get idea => widget.idea;
  TemplateLayout get _layout => idea.layout;
  TemplateChoice? get _picked =>
      idea.choices.isEmpty ? null : idea.choices[_choice];
  bool get _customEdit =>
      _layout == TemplateLayout.edit && _custom.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    CloudKeys.instance.load();
    final service = GenerationService.instance;
    final activeJob = service.current;
    final isSameRunning = service.busy &&
        activeJob != null &&
        (activeJob.settings.style == idea.label ||
            activeJob.task?.tool == idea.label);
    if (isSameRunning) {
      final draft = _activeJobDrafts[idea.label];
      if (draft != null) {
        _photos.addAll(draft.photos);
        if (draft.choice >= 0 && draft.choice < idea.choices.length) {
          _choice = draft.choice;
        }
        if (_aspects.contains(draft.aspect)) {
          _aspect = draft.aspect;
        }
        if (draft.customText.isNotEmpty) {
          _custom.text = draft.customText;
        }
      }
    } else {
      _activeJobDrafts.remove(idea.label);
    }
    _custom.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  void _toast(
    String text, {
    NotifyKind kind = NotifyKind.info,
    String? actionLabel,
    VoidCallback? onAction,
  }) => TopNotification.show(
    context,
    text,
    kind: kind,
    actionLabel: actionLabel,
    onAction: onAction,
  );

  /// Adds photos from the gallery, never more than [TrendingIdea.maxPhotos]
  /// in all. With one photo allowed, a new one replaces it.
  Future<void> _upload({bool replace = false}) async {
    final max = idea.maxPhotos;
    final room = replace ? 1 : max - _photos.length;
    if (room <= 0) {
      _toast('You can add up to $max photos. Remove one to add another.');
      return;
    }
    await ImageUploadTracker.pick(() async {
      try {
        final picker = ImagePicker();
        final List<XFile> files;
        final fake = TemplateScreen.pickForTest;
        if (fake != null) {
          files = [for (final p in await fake(room)) XFile(p)];
        } else if (room == 1) {
          final f = await AppPermissionHelper.pickImageSafely(
            source: ImageSource.gallery,
            context: context,
            maxWidth: 2048,
            maxHeight: 2048,
            imageQuality: 95,
          );
          files = [?f];
        } else {
          List<XFile> pickedMulti = const <XFile>[];
          try {
            pickedMulti = await picker.pickMultiImage(
              maxWidth: 2048,
              maxHeight: 2048,
              imageQuality: 95,
              limit: room,
            );
          } on PlatformException catch (e) {
            final code = e.code.toLowerCase();
            if ((code.contains('photo') || code.contains('access_denied')) &&
                mounted) {
              AppPermissionHelper.showPermissionBlockedDialog(
                context: context,
                title: 'Photo Library Permission Blocked',
                message:
                    'Photo library access is disabled for CraftAI Studio. Please enable Photos access in Settings.',
                icon: Icons.photo_library_outlined,
              );
              return;
            }
            // iOS fallback: if pickMultiImage with limit fails, fall back to single safe picker
            if (!mounted) return;
            final fallbackFile = await AppPermissionHelper.pickImageSafely(
              source: ImageSource.gallery,
              context: context,
              maxWidth: 2048,
              maxHeight: 2048,
              imageQuality: 95,
            );
            pickedMulti = [?fallbackFile];
          }
          files = pickedMulti;
        }
        if (files.isEmpty || !mounted) return;
        final kept = await ImageUploadTracker.run<List<String>>(
              () async => [
                for (final f in files.take(room))
                  fake != null ? f.path : await TemplatePhotos.instance.add(f.path),
              ],
              label: 'Preparing photo...',
            ) ??
            const <String>[];
        if (!mounted) return;
        setState(() {
          if (replace) _photos.clear();
          _photos.addAll(kept);
        });
        if (files.length > room) {
          _toast('Only $room more could be added — up to $max photos in all.');
        }
      } catch (_) {
        if (mounted) _toast('Couldn’t open that image', kind: NotifyKind.error);
      }
    });
  }

  void _remove(int i) => setState(() => _photos.removeAt(i));

  Future<void> _pickAspect(BuildContext anchor) async {
    setState(() => _aspectOpen = true);
    final box = anchor.findRenderObject()! as RenderBox;
    final navBox = Navigator.of(context).context.findRenderObject();
    final rect = box.localToGlobal(Offset.zero, ancestor: navBox) & box.size;
    final picked = await Navigator.of(context).push(
      DropdownMenuRoute<String>(
        anchor: rect,
        title: 'Aspect ratio',
        options: _aspects,
        current: _aspect,
        label: (a) => a,
      ),
    );
    if (!mounted) return;
    setState(() {
      _aspectOpen = false;
      if (picked != null) _aspect = picked;
    });
  }

  /// The hidden prompt for what's chosen; for AI Edit, the user's own words
  /// when they wrote any.
  String get _prompt => _customEdit
      ? 'Edit this image: ${_custom.text.trim()}. Keep the subject, its '
            'shape and the composition unchanged unless asked otherwise.'
      : idea.promptFor(_choice);

  Future<void> _start() async {
    if (!await GuestAuthGate.ensureSignedIn(context)) return;
    final service = GenerationService.instance;
    if (service.busy) {
      final activeJob = service.current;
      final isSameTemplate = activeJob != null &&
          (activeJob.settings.style == idea.label ||
              activeJob.task?.tool == idea.label);
      if (isSameTemplate) {
        _open(activeJob);
      } else {
        _toast('Another generation is in progress. Please wait.');
      }
      return;
    }
    final paths = List<String>.of(_photos);
    if (paths.isEmpty) {
      _toast(
        idea.job == ImageJob.identity
            ? 'Add a photo of yourself first'
            : 'Add a photo first',
      );
      await _upload();
      return;
    }
    await CloudKeys.instance.load();
    if (!mounted) return;
    if (!ToolEngine.canEdit) {
      _toast(
        'This look is made in the cloud with your free key. It takes a '
        'minute to get one.',
        kind: NotifyKind.error,
        actionLabel: 'Add key',
        onAction: () => showCloudKeySheet(context),
      );
      return;
    }
    final aspect = _layout == TemplateLayout.sticker ? '1:1' : _aspect;
    final people = paths.length == 1 ? '' : ' · ${paths.length} people';
    final variant = _customEdit
        ? ' · Your edit'
        : (_picked == null ? '' : ' · ${_picked!.label}');
    final prompt = _prompt;
    final job = service.submitTool(
      ToolTask(
        tool: idea.label,
        summary: '${idea.label}$variant$people',
        label: aspect == 'Auto'
            ? '${idea.label}$variant$people'
            : '${idea.label}$variant · $aspect$people',
        // The template's prompt goes to the model as it is; it is never
        // shown or stored with the result.
        run: (ctx) => ToolEngine.template(
          ctx,
          paths: paths,
          prompt: prompt,
          aspect: aspect,
          working: idea.working,
          job: idea.job,
          faceLock: idea.faceLock,
        ),
      ),
    );
    if (job != null) {
      _activeJobDrafts[idea.label] = (
        photos: List<String>.of(paths),
        choice: _choice,
        aspect: _aspect,
        customText: _custom.text,
      );
      _open(job);
    }
  }

  void _open(GenJob job) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => ResultScreen(job: job)));

  // ── UI ──

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final headerTop = padding.top + 8;
    final width = MediaQuery.sizeOf(context).width;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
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
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 24),
                        _title(),
                        const SizedBox(height: 18),
                        _preview(width),
                        const SizedBox(height: 22),
                        _photoRow(),
                        if (idea.choices.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          _choices(),
                        ],
                        if (_layout == TemplateLayout.edit) ...[
                          const SizedBox(height: 14),
                          _customField(),
                        ],
                        if (_layout != TemplateLayout.sticker) ...[
                          const SizedBox(height: 16),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: OptionCard(
                              label: 'Aspect ratio',
                              value: _aspect,
                              open: _aspectOpen,
                              onTap: _pickAspect,
                            ),
                          ),
                        ],
                        const Spacer(),
                        const SizedBox(height: 20),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Builder(
                            builder: (_) {
                              final cost = Get.isRegistered<StudioController>()
                                  ? Get.find<StudioController>()
                                        .calculatedCreditCost
                                  : 2;
                              final suffix = cost > 0 ? '$cost Cr' : 'Free';
                              return ToolButton(
                                label: '${idea.action} · $suffix',
                                jobOwner: idea.label,
                                onTap: _start,
                              );
                            },
                          ),
                        ),
                        SizedBox(height: 16 + padding.bottom),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _title() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 22),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppBackButton(),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                idea.label,
                style: AppText.inter(size: 22, weight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                idea.tagline,
                style: AppText.inter(
                  size: 13,
                  color: AppColors.textMuted,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  double get _ratio => switch (_aspect) {
    '1:1' => 1,
    '3:4' => 3 / 4,
    '4:3' => 4 / 3,
    '9:16' => 9 / 16,
    '16:9' => 16 / 9,
    _ => 4 / 5,
  };

  /// Preview height; shorter where the screen has more controls, so the
  /// button stays in view.
  double get _maxH => switch (_layout) {
    TemplateLayout.swap => 260,
    TemplateLayout.edit => 240,
    _ => 330,
  };

  /// The preview card, in the chosen shape, laid out for the feature.
  Widget _preview(double width) {
    final maxW = width - 32;
    final ratio = switch (_layout) {
      TemplateLayout.sticker => 1.0,
      _ when _photos.length > 1 && _aspect == 'Auto' =>
        _photos.length == 2 ? 4 / 3 : 3 / 2,
      _ => _ratio,
    };
    var w = maxW, h = maxW / ratio;
    if (h > _maxH) {
      h = _maxH;
      w = _maxH * ratio;
    }
    final (content, tag) = switch (_layout) {
      TemplateLayout.retro => (_panels(retro: true), _peopleTag()),
      TemplateLayout.age => (_agePreview(), _peopleTag()),
      TemplateLayout.swap => (_swapPreview(), _picked!.label),
      TemplateLayout.sticker => (_stickerPreview(), _picked!.label),
      TemplateLayout.edit => (
        _editPreview(),
        _customEdit ? 'Your edit' : _picked!.label,
      ),
    };
    return SizedBox(
      height: _maxH,
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 360),
          curve: Curves.easeInOutCubic,
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              content,
              Positioned(left: 12, top: 12, child: _Tag(tag)),
            ],
          ),
        ),
      ),
    );
  }

  String _peopleTag() => switch (_photos.length) {
    0 => 'Example',
    1 => 'Your photo',
    final n => '$n people',
  };

  /// The added photos side by side (or the example), as 80s prints when
  /// [retro].
  Widget _panels({bool retro = false}) {
    Widget one(ImageProvider image, Alignment a, String? stamp) => retro
        ? RetroPrint(image: image, alignment: a, stamp: stamp)
        : _Photo(image, alignment: a);
    if (_photos.isEmpty) {
      return one(
        AssetImage(idea.reference),
        const Alignment(0.05, -0.2),
        '’85  6 15',
      );
    }
    return Row(
      children: [
        for (var i = 0; i < _photos.length; i++) ...[
          if (i > 0) const SizedBox(width: 2),
          Expanded(
            child: KeyedSubtree(
              key: ValueKey(_photos[i]),
              child: one(
                FileImage(File(_photos[i])),
                const Alignment(0, -0.3),
                i == _photos.length - 1 ? '’85  6 15' : null,
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// AI Age: the photo(s) with a "Now → target age" bar.
  Widget _agePreview() {
    final c = _picked!;
    return Stack(
      fit: StackFit.expand,
      children: [
        _panels(),
        const Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 110,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00000000), Color(0xB3000000)],
              ),
            ),
          ),
        ),
        Positioned(
          left: 14,
          right: 14,
          bottom: 14,
          child: Row(
            children: [
              const _Tag('Now'),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 3,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(2),
                    gradient: LinearGradient(
                      colors: [Colors.white24, c.colors.first],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: _GradientChip(
                  key: ValueKey(c.label),
                  icon: c.icon,
                  label: c.label,
                  colors: c.colors,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Face Swap: the chosen scene, with the user's face set into it.
  Widget _swapPreview() {
    final c = _picked!;
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: KeyedSubtree(
            key: ValueKey(c.label),
            child: _SceneArt(choice: c, iconSize: 120),
          ),
        ),
        Positioned(
          left: 14,
          bottom: 14,
          child: Row(
            children: [
              _FaceDisc(path: _photos.isEmpty ? null : _photos.first),
              const SizedBox(width: 8),
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black.withValues(alpha: 0.55),
                  border: Border.all(color: Colors.white24),
                ),
                child: const Icon(
                  Icons.swap_horiz_rounded,
                  size: 18,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// AI Stickers: the photo as a die-cut sticker on a transparent sheet.
  Widget _stickerPreview() {
    final c = _picked!;
    final image = _photos.isEmpty
        ? AssetImage(idea.reference) as ImageProvider
        : FileImage(File(_photos.first));
    return Stack(
      fit: StackFit.expand,
      children: [
        const CustomPaint(painter: CheckerboardPainter(cell: 14)),
        Center(
          child: FractionallySizedBox(
            widthFactor: 0.64,
            heightFactor: 0.64,
            child: Transform.rotate(
              angle: -0.07,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(34),
                  boxShadow: [
                    BoxShadow(
                      color: c.colors.last.withValues(alpha: 0.55),
                      blurRadius: 28,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(27),
                  child: _Photo(image, alignment: const Alignment(0, -0.3)),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          right: 14,
          bottom: 14,
          child: _GradientChip(
            icon: c.icon,
            label: 'Die-cut',
            colors: c.colors,
          ),
        ),
      ],
    );
  }

  /// AI Edit: the photo with a light hint of the chosen look.
  Widget _editPreview() {
    final c = _picked!;
    return Stack(
      fit: StackFit.expand,
      children: [
        _panels(),
        IgnorePointer(
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 300),
            opacity: _customEdit ? 0 : 1,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    c.colors.first.withValues(alpha: 0.30),
                    c.colors.last.withValues(alpha: 0.22),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Photos ──

  String get _photoLabel => switch (_layout) {
    TemplateLayout.swap => 'Your face',
    _ when idea.maxPhotos > 1 => 'Add up to ${idea.maxPhotos} people',
    _ => 'Your photo',
  };

  Widget _sectionLabel(String text, {String? trailing}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 22),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: AppText.inter(
              size: 14,
              color: AppColors.textLabel,
              letterSpacing: AppText.track(14),
            ),
          ),
        ),
        if (trailing != null)
          Text(
            trailing,
            style: AppText.inter(size: 14, color: AppColors.textMuted),
          ),
      ],
    ),
  );

  Widget _photoRow() {
    final max = idea.maxPhotos;
    final full = _photos.length >= max;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionLabel(
          _photoLabel,
          trailing: max > 1 ? '${_photos.length}/$max' : null,
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 80,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (var i = 0; i < _photos.length; i++) ...[
                _PhotoTile(
                  key: ValueKey(_photos[i]),
                  path: _photos[i],
                  number: max > 1 ? i + 1 : null,
                  onRemove: () => _remove(i),
                  onTap: max == 1 ? () => _upload(replace: true) : null,
                ),
                const SizedBox(width: 10),
              ],
              if (!full)
                Semantics(
                  button: true,
                  label: 'Upload photo',
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: _upload,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: GlassBox(
                        width: 72,
                        height: 72,
                        radius: 20,
                        gradient: OptionCard.fill,
                        child: const Icon(
                          Icons.add_rounded,
                          size: 28,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (full && max > 1) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Text(
              'That’s the most for one photo. Remove one to add another.',
              style: AppText.inter(size: 12, color: AppColors.textMuted),
            ),
          ),
        ],
      ],
    );
  }

  // ── Choices ──

  Widget _choices() {
    final items = idea.choices;
    final (
      double height,
      Widget Function(TemplateChoice, bool) card,
    ) = switch (_layout) {
      TemplateLayout.age => (40, (c, on) => _AgePill(choice: c, on: on)),
      TemplateLayout.swap => (128, (c, on) => _SceneCard(choice: c, on: on)),
      TemplateLayout.sticker || TemplateLayout.retro => (
        100,
        (c, on) => _StyleTile(choice: c, on: on, round: false),
      ),
      TemplateLayout.edit => (
        92,
        (c, on) => _StyleTile(choice: c, on: on && !_customEdit, round: true),
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionLabel(idea.choiceTitle),
        const SizedBox(height: 10),
        SizedBox(
          height: height,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) => Semantics(
              button: true,
              selected: i == _choice,
              label: items[i].label,
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () {
                  FocusScope.of(context).unfocus();
                  setState(() {
                    _choice = i;
                    if (_layout == TemplateLayout.edit) _custom.clear();
                  });
                },
                child: card(items[i], i == _choice),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _customField() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Container(
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: AppColors.promptBox,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _customEdit
              ? Colors.white.withValues(alpha: 0.5)
              : Colors.transparent,
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.edit_rounded, size: 18, color: AppColors.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _custom,
              cursorColor: Colors.white,
              textCapitalization: TextCapitalization.sentences,
              style: AppText.inter(size: 14.5),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: 'Or describe your own edit…'.tr,
                hintStyle: AppText.inter(size: 14.5, color: AppColors.textHint),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Photo extends StatelessWidget {
  const _Photo(this.image, {this.alignment = Alignment.center});
  final ImageProvider image;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Image(
    image: image,
    fit: BoxFit.cover,
    alignment: alignment,
    gaplessPlayback: true,
    errorBuilder: (_, _, _) => const ColoredBox(color: AppColors.surface),
  );
}

/// An added photo, with a remove button (and its person number).
class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    super.key,
    required this.path,
    required this.onRemove,
    this.number,
    this.onTap,
  });

  final String path;
  final int? number;
  final VoidCallback onRemove;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 80,
    height: 80,
    child: Stack(
      children: [
        Positioned(
          left: 0,
          bottom: 0,
          child: Semantics(
            container: true,
            button: onTap != null,
            label: number == null ? 'Your photo' : 'Person $number',
            excludeSemantics: true,
            child: GestureDetector(
              onTap: onTap,
              child: Container(
                width: 72,
                height: 72,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(width: 2, color: Colors.white),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.file(
                    File(path),
                    fit: BoxFit.cover,
                    cacheWidth: (68 * MediaQuery.devicePixelRatioOf(context))
                        .round(),
                    errorBuilder: (_, _, _) =>
                        const ColoredBox(color: AppColors.surface),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (number != null)
          Positioned(
            left: 6,
            bottom: 6,
            child: Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
              ),
              child: Text(
                '$number',
                style: AppText.inter(
                  size: 11,
                  weight: FontWeight.w600,
                  color: Colors.black,
                  height: 1,
                ),
              ),
            ),
          ),
        Positioned(
          right: 0,
          top: 0,
          child: Semantics(
            container: true,
            button: true,
            label: number == null ? 'Remove photo' : 'Remove person $number',
            excludeSemantics: true,
            child: GestureDetector(
              onTap: onRemove,
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF1C1C1E),
                  border: Border.all(color: Colors.white38),
                ),
                child: const Icon(
                  Icons.close_rounded,
                  size: 15,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// The user's face, round, set into the Face Swap scene.
class _FaceDisc extends StatelessWidget {
  const _FaceDisc({this.path});
  final String? path;

  @override
  Widget build(BuildContext context) => Container(
    width: 64,
    height: 64,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: const Color(0xFF2A2A2E),
      border: Border.all(color: Colors.white, width: 2.5),
      boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 14)],
    ),
    clipBehavior: Clip.antiAlias,
    child: path == null
        ? const Icon(Icons.face_rounded, size: 32, color: Colors.white70)
        : Image.file(
            File(path!),
            fit: BoxFit.cover,
            cacheWidth: (64 * MediaQuery.devicePixelRatioOf(context)).round(),
            errorBuilder: (_, _, _) => const SizedBox(),
          ),
  );
}

/// A scene's picture, or its gradient and icon when it has none.
class _SceneArt extends StatelessWidget {
  const _SceneArt({required this.choice, required this.iconSize});
  final TemplateChoice choice;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    if (choice.image != null) {
      return _Photo(AssetImage(choice.image!));
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: choice.colors,
        ),
      ),
      child: Center(
        child: Icon(
          choice.icon,
          size: iconSize,
          color: Colors.white.withValues(alpha: 0.85),
        ),
      ),
    );
  }
}

/// Face Swap scene card.
class _SceneCard extends StatelessWidget {
  const _SceneCard({required this.choice, required this.on});
  final TemplateChoice choice;
  final bool on;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 200),
    width: 96,
    padding: const EdgeInsets.all(2),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        width: 2,
        color: on ? Colors.white : Colors.white.withValues(alpha: 0.12),
      ),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _SceneArt(choice: choice, iconSize: 38),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 44,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0xA6000000)],
                ),
              ),
            ),
          ),
          Positioned(
            left: 8,
            right: 8,
            bottom: 8,
            child: Text(
              choice.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.inter(size: 12, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );
}

/// AI Age target-age pill.
class _AgePill extends StatelessWidget {
  const _AgePill({required this.choice, required this.on});
  final TemplateChoice choice;
  final bool on;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 200),
    padding: const EdgeInsets.symmetric(horizontal: 16),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      gradient: on ? LinearGradient(colors: choice.colors) : null,
      color: on ? null : Colors.white.withValues(alpha: 0.08),
      border: Border.all(
        color: on ? Colors.transparent : Colors.white.withValues(alpha: 0.16),
      ),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(choice.icon, size: 17, color: Colors.white),
        const SizedBox(width: 6),
        Text(
          choice.label,
          style: AppText.inter(
            size: 13.5,
            weight: on ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ],
    ),
  );
}

/// Sticker style tile (square) or AI Edit look swatch (round).
class _StyleTile extends StatelessWidget {
  const _StyleTile({
    required this.choice,
    required this.on,
    required this.round,
  });
  final TemplateChoice choice;
  final bool on;
  final bool round;

  @override
  Widget build(BuildContext context) {
    final size = round ? 62.0 : 70.0;
    final radius = round ? size / 2 : 20.0;
    return SizedBox(
      width: round ? 70 : 74,
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: size + 4,
            height: size + 4,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius + 2),
              border: Border.all(
                width: 2,
                color: on ? Colors.white : Colors.transparent,
              ),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: choice.colors,
                ),
              ),
              child: Icon(
                choice.icon,
                size: round ? 24 : 28,
                color: choice.colors.first.computeLuminance() > 0.8
                    ? Colors.black87
                    : Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            choice.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.inter(
              size: 12,
              color: on ? Colors.white : AppColors.textMuted,
              weight: on ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

/// Small gradient label on a preview.
class _GradientChip extends StatelessWidget {
  const _GradientChip({
    super.key,
    required this.icon,
    required this.label,
    required this.colors,
  });
  final IconData icon;
  final String label;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) => Container(
    height: 28,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      gradient: LinearGradient(colors: colors),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.white),
        const SizedBox(width: 5),
        Text(
          label,
          style: AppText.inter(size: 12, weight: FontWeight.w600, height: 1),
        ),
      ],
    ),
  );
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => GlassBox(
    height: 28,
    radius: 14,
    gradient: OptionCard.fill,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Center(
        child: Text(text, style: AppText.inter(size: 12, height: 1)),
      ),
    ),
  );
}
