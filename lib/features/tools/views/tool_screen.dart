import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/utils/permission_helper.dart';
import '../../auth/presentation/widgets/guest_auth_gate.dart';
import '../../studio/presentation/controllers/studio_controller.dart';

import '../../../core/design/designer_ai_facade.dart';
import '../../../core/design/craft_theme.dart';
import '../../../shared/widgets/designer/common.dart';
import '../../../shared/widgets/designer/dropdown_menu.dart';
import '../../../shared/widgets/designer/top_notification.dart';
import '../../../shared/widgets/image_upload_overlay.dart';
import '../../../features/studio/presentation/views/result_screen.dart';

/// The Create menu's image tools. Each opens its own workflow screen.
enum AppTool {
  edit(
    'Edit Image',
    'Change anything in your photo by describing it.',
    'Apply Edit',
  ),
  removeBackground(
    'Remove Background',
    'Cut out the subject with clean edges on a transparent background.',
    'Erase Background',
  ),
  aiBackground(
    'AI Backgrounds',
    'Keep your subject and put it in a brand-new scene.',
    'Replace Background',
  ),
  poster(
    'Marketing Poster',
    'Design a ready-to-post promo with your headline and offer.',
    'Create Poster',
  ),
  upscale(
    'Upscale 4K',
    'Sharpen details and enlarge your image to 4K.',
    'Upscale to 4K',
  );

  const AppTool(this.title, this.subtitle, this.action);
  final String title;
  final String subtitle;
  final String action;

  /// Resolves credit cost dynamically from [StudioController.catalogModels]
  /// (synced from Supabase `ai_models`), with zero cost for local CPU tools.
  int resolveCreditCost() {
    if (this == AppTool.removeBackground) return 0;
    if (!Get.isRegistered<StudioController>()) return 0;
    final studio = Get.find<StudioController>();
    final base = studio.selectedModelItem.creditCost.round();
    if (this == AppTool.upscale) return base + 2;
    return base;
  }

  static AppTool? byLabel(String label) {
    for (final t in values) {
      if (t.title == label) return t;
    }
    return null;
  }
}

class ToolScreen extends StatefulWidget {
  const ToolScreen({super.key, required this.tool});

  final AppTool tool;

  @override
  State<ToolScreen> createState() => _ToolScreenState();
}

class _ToolScreenState extends State<ToolScreen> {
  AppTool get tool => widget.tool;

  String? _imagePath;
  final _prompt = TextEditingController();
  final _headline = TextEditingController();
  final _details = TextEditingController();
  final _cta = TextEditingController(text: 'Shop now');
  EditStrength _strength = EditStrength.balanced;
  PosterFormat _format = PosterFormat.portrait;
  PosterLayout _layout = PosterLayout.classic;
  String? _openPicker;

  static const _scenes = [
    'Clean white studio',
    'Sunset beach',
    'Marble kitchen counter',
    'Neon city street at night',
    'Soft pastel gradient',
    'Lush green garden',
  ];

  static const _posterThemes = [
    'Summer sale, bright and fresh',
    'Luxury, dark and elegant',
    'Food & café, warm and cosy',
    'Tech launch, futuristic glow',
  ];

  @override
  void initState() {
    super.initState();
    CloudKeys.instance.load();
  }

  @override
  void dispose() {
    _prompt.dispose();
    _headline.dispose();
    _details.dispose();
    _cta.dispose();
    super.dispose();
  }

  bool get _imageRequired => tool != AppTool.poster;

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

  Future<void> _pickImage() async {
    FocusScope.of(context).unfocus();
    await ImageUploadTracker.pick(() async {
      try {
        final max = tool == AppTool.upscale ? 4096.0 : 2048.0;
        final file = await AppPermissionHelper.pickImageSafely(
          source: ImageSource.gallery,
          context: context,
          maxWidth: max,
          maxHeight: max,
          imageQuality: 95,
        );
        if (file == null || !mounted) return;
        setState(() => _imagePath = file.path);
      } catch (_) {
        if (mounted) {
          _toast('Couldn’t open that image'.tr, kind: NotifyKind.error);
        }
      }
    });
  }

  Future<void> _pick<T>(
    BuildContext anchor,
    String title,
    List<T> options,
    T current,
    String Function(T) label,
    ValueChanged<T> onPicked,
  ) async {
    FocusScope.of(context).unfocus();
    setState(() => _openPicker = title);
    final box = anchor.findRenderObject()! as RenderBox;
    final navBox = Navigator.of(context).context.findRenderObject();
    final rect = box.localToGlobal(Offset.zero, ancestor: navBox) & box.size;
    final picked = await Navigator.of(context).push(
      DropdownMenuRoute<T>(
        anchor: rect,
        title: title,
        options: options,
        current: current,
        label: label,
      ),
    );
    if (!mounted) return;
    setState(() {
      _openPicker = null;
      if (picked != null) onPicked(picked);
    });
  }

  void _needKey(String why) => _toast(
    why,
    kind: NotifyKind.error,
    actionLabel: 'Add key',
    onAction: () => showCloudKeySheet(context),
  );

  // ── Run ──

  Future<void> _start() async {
    FocusScope.of(context).unfocus();
    if (!await GuestAuthGate.ensureSignedIn(context)) return;
    final service = GenerationService.instance;
    if (service.busy) {
      final activeJob = service.current;
      final isSameTool = activeJob != null &&
          (activeJob.settings.style == tool.title ||
              activeJob.task?.tool == tool.title);
      if (isSameTool) {
        _open(activeJob);
      } else {
        _toast('Another generation is in progress. Please wait.'.tr);
      }
      return;
    }
    final path = _imagePath;
    if (_imageRequired && path == null) {
      _toast('Add an image from gallery'.tr);
      return;
    }
    ToolTask? task;
    switch (tool) {
      case AppTool.edit:
        final text = _prompt.text.trim();
        if (text.isEmpty) {
          _toast('Describe the change you want first'.tr);
          return;
        }
        await CloudKeys.instance.load();
        if (!mounted) return;
        if (!ToolEngine.canEdit) {
          _needKey(
            'Editing photos needs your free cloud key. It takes a minute to '
            'get one.',
          );
          return;
        }
        final s = _strength;
        task = ToolTask(
          tool: tool.title,
          summary: text,
          label: s.label,
          run: (ctx) => ToolEngine.editImage(
            ctx,
            path: path!,
            instruction: text,
            strength: s,
          ),
        );
      case AppTool.removeBackground:
        task = ToolTask(
          tool: tool.title,
          summary: 'Background removed',
          label: 'Transparent PNG',
          repeatable: false,
          run: (ctx) => ToolEngine.removeBackground(ctx, path: path!),
        );
      case AppTool.aiBackground:
        final scene = _prompt.text.trim();
        if (scene.isEmpty) {
          _toast('Describe the new background, or tap a suggestion'.tr);
          return;
        }
        task = ToolTask(
          tool: tool.title,
          summary: scene,
          label: 'New background',
          run: (ctx) => ToolEngine.aiBackground(ctx, path: path!, scene: scene),
        );
      case AppTool.poster:
        final headline = _headline.text.trim();
        if (headline.isEmpty) {
          _toast('Add a headline for your poster'.tr);
          return;
        }
        final theme = _prompt.text.trim().isEmpty
            ? _posterThemes.first
            : _prompt.text.trim();
        final spec = PosterSpec(
          headline: headline,
          details: _details.text,
          cta: _cta.text,
          theme: theme,
          format: _format,
          layout: _layout,
          productPath: path,
        );
        task = ToolTask(
          tool: tool.title,
          summary: headline,
          label: '${_format.width}×${_format.height}',
          run: (ctx) => ToolEngine.poster(ctx, spec),
        );
      case AppTool.upscale:
        task = ToolTask(
          tool: tool.title,
          summary: 'Upscaled to 4K',
          label: '4K',
          repeatable: false,
          beforePath: path,
          run: (ctx) => ToolEngine.upscale4k(ctx, path: path!),
        );
    }
    final job = service.submitTool(task);
    if (job != null) _open(job);
  }

  void _open(GenJob job) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => ResultScreen(job: job)));

  // ── UI ──

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final headerTop = padding.top + 8;
    return Scaffold(
      backgroundColor: AppColors.background,
      resizeToAvoidBottomInset: true,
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
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 24),
                        _title(),
                        const SizedBox(height: 18),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: _imagePanel(),
                        ),
                        ..._options(),
                        const Spacer(),
                        const SizedBox(height: 20),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Builder(
                            builder: (_) {
                              final cost = tool.resolveCreditCost();
                              final suffix =
                                  cost > 0 ? '$cost ${'Cr'.tr}' : 'Free'.tr;
                              return ToolButton(
                                label: '${tool.action.tr} · $suffix',
                                jobOwner: tool.title,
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
                tool.title.tr,
                style: AppText.inter(size: 22, weight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                tool.subtitle.tr,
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

  Widget _imagePanel() {
    final path = _imagePath;
    final optional = !_imageRequired;
    final height = tool == AppTool.poster ? 170.0 : 300.0;
    return Semantics(
      button: true,
      label: path == null
          ? 'Upload image from gallery'.tr
          : 'Replace image'.tr,
      child: GestureDetector(
        onTap: _pickImage,
        child: Container(
          height: height,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(32),
          ),
          clipBehavior: Clip.antiAlias,
          child: path == null
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.08),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: const Icon(
                        Icons.add_photo_alternate_outlined,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      optional
                          ? 'Add a product photo (optional)'.tr
                          : 'Upload from gallery'.tr,
                      style: AppText.inter(size: 16),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      optional
                          ? 'We’ll cut it out and place it on the poster'.tr
                          : 'JPG, PNG or HEIC from your photos'.tr,
                      style: AppText.inter(
                        size: 13,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                )
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    const _Checkerboard(),
                    Image.file(
                      File(path),
                      fit: BoxFit.contain,
                      cacheHeight:
                          (height * MediaQuery.devicePixelRatioOf(context))
                              .round(),
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => Center(
                        child: Text(
                          'Can’t preview this image'.tr,
                          style: AppText.inter(
                            size: 14,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 14,
                      bottom: 14,
                      child: Row(
                        children: [
                          if (optional) ...[
                            _RoundIcon(
                              icon: Icons.close_rounded,
                              label: 'Remove photo'.tr,
                              onTap: () => setState(() => _imagePath = null),
                            ),
                            const SizedBox(width: 8),
                          ],
                          _RoundIcon(
                            icon: Icons.photo_library_outlined,
                            label: 'Replace image'.tr,
                            onTap: _pickImage,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  List<Widget> _options() {
    const gap = SizedBox(height: 13);
    Widget pad(Widget w) =>
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: w);
    switch (tool) {
      case AppTool.edit:
        return [
          gap,
          pad(
            _PromptBox(
              controller: _prompt,
              hint:
                  'e.g. make the sky a dramatic sunset, remove the person on the left, turn the jacket red'.tr,
            ),
          ),
          gap,
          pad(
            OptionCard(
              label: 'How much to change'.tr,
              value: _strength.label.tr,
              open: _openPicker == 'Change',
              onTap: (a) => _pick<EditStrength>(
                a,
                'Change'.tr,
                EditStrength.values,
                _strength,
                (e) => e.label.tr,
                (e) => _strength = e,
              ),
            ),
          ),
        ];
      case AppTool.removeBackground:
        return [
          gap,
          pad(
            _hint(
              'Works best with a clear person, pet or product. Cut out on your phone — your photo isn’t uploaded.'.tr,
            ),
          ),
        ];
      case AppTool.aiBackground:
        return [
          gap,
          pad(
            _PromptBox(
              controller: _prompt,
              hint:
                  'Describe the new background, e.g. a cosy café with warm morning light'.tr,
            ),
          ),
          const SizedBox(height: 10),
          _Suggestions(
            items: _scenes,
            onTap: (s) => setState(() => _prompt.text = s),
          ),
        ];
      case AppTool.poster:
        return [
          gap,
          pad(
            _Field(
              controller: _headline,
              hint: 'Headline · e.g. Summer Sale 50% Off'.tr,
            ),
          ),
          const SizedBox(height: 7),
          pad(
            _Field(
              controller: _details,
              hint: 'Details · e.g. This weekend only, all stores'.tr,
              maxLines: 2,
            ),
          ),
          const SizedBox(height: 7),
          pad(_Field(controller: _cta, hint: 'Button text · e.g. Shop now'.tr)),
          gap,
          pad(
            _PromptBox(
              controller: _prompt,
              height: 96,
              hint:
                  'Artwork style, e.g. bright tropical fruits, fresh and colourful'.tr,
            ),
          ),
          const SizedBox(height: 10),
          _Suggestions(
            items: _posterThemes,
            onTap: (s) => setState(() => _prompt.text = s),
          ),
          gap,
          pad(
            Row(
              children: [
                Expanded(
                  child: OptionCard(
                    label: 'Format'.tr,
                    value: _format.label.tr,
                    open: _openPicker == 'Format',
                    onTap: (a) => _pick<PosterFormat>(
                      a,
                      'Format'.tr,
                      PosterFormat.values,
                      _format,
                      (f) => f.label.tr,
                      (f) => _format = f,
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: OptionCard(
                    label: 'Layout'.tr,
                    value: _layout.label.tr,
                    open: _openPicker == 'Layout',
                    onTap: (a) => _pick<PosterLayout>(
                      a,
                      'Layout'.tr,
                      PosterLayout.values,
                      _layout,
                      (l) => l.label.tr,
                      (l) => _layout = l,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ];
      case AppTool.upscale:
        return [
          gap,
          pad(
            _hint(
              'Enlarges to 4096 px on the long side. Small photos get AI detail enhancement in the cloud first (with your free key).'.tr,
            ),
          ),
        ];
    }
  }

  Widget _hint(String text) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10),
    child: Text(
      text,
      style: AppText.inter(size: 13, color: AppColors.textMuted, height: 1.45),
    ),
  );
}

// ── Pieces (same look as Create Image) ──

class _PromptBox extends StatefulWidget {
  const _PromptBox({
    required this.controller,
    required this.hint,
    this.height = 120,
  });

  final TextEditingController controller;
  final String hint;
  final double height;

  @override
  State<_PromptBox> createState() => _PromptBoxState();
}

class _PromptBoxState extends State<_PromptBox> {
  final _focusNode = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (mounted && _focused != _focusNode.hasFocus) {
      setState(() => _focused = _focusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    _focusNode
      ..removeListener(_onFocusChange)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 160),
    height: widget.height,
    padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
    decoration: BoxDecoration(
      color: AppColors.surfaceSubtle,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: _focused
            ? AppColors.brandPurple
            : Colors.white.withValues(alpha: 0.16),
        width: _focused ? 1.4 : 1.0,
      ),
    ),
    child: TextField(
      controller: widget.controller,
      focusNode: _focusNode,
      maxLines: null,
      expands: true,
      cursorColor: Colors.white,
      textCapitalization: TextCapitalization.sentences,
      style: AppText.inter(size: 15, height: 1.4),
      decoration: InputDecoration(
        border: InputBorder.none,
        hintText: widget.hint,
        hintMaxLines: 4,
        hintStyle: AppText.inter(
          size: 15,
          color: AppColors.textHint,
          height: 1.4,
        ),
      ),
    ),
  );
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.hint,
    this.maxLines = 1,
  });

  final TextEditingController controller;
  final String hint;
  final int maxLines;

  @override
  Widget build(BuildContext context) => GlassBox(
    height: maxLines == 1 ? 52 : 72,
    radius: 26,
    gradient: OptionCard.fill,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Center(
        child: TextField(
          controller: controller,
          maxLines: maxLines,
          minLines: 1,
          cursorColor: Colors.white,
          textCapitalization: TextCapitalization.sentences,
          style: AppText.inter(size: 14.5),
          decoration: InputDecoration(
            isDense: true,
            border: InputBorder.none,
            hintText: hint,
            hintStyle: AppText.inter(size: 14.5, color: AppColors.textHint),
          ),
        ),
      ),
    ),
  );
}

class OptionCard extends StatelessWidget {
  const OptionCard({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.open = false,
  });

  final String label;
  final String value;
  final bool open;
  final ValueChanged<BuildContext> onTap;

  static const fill = LinearGradient(
    begin: Alignment(23.45 / 196 * 2 - 1, -56.615 / 52 * 2 - 1),
    end: Alignment(40.7728 / 196 * 2 - 1, 60.467 / 52 * 2 - 1),
    colors: [Color(0x4DFFFFFF), Color(0x1AFFFFFF)],
  );

  @override
  Widget build(BuildContext context) {
    final style = AppText.inter(
      size: 14,
      letterSpacing: AppText.track(14),
      height: 18 / 14,
    );
    return Semantics(
      button: true,
      label: '$label: $value',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => onTap(context),
        child: GlassBox(
          height: 52,
          radius: 26,
          blur: 25,
          gradient: fill,
          child: Row(
            children: [
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style.copyWith(color: AppColors.textLabel),
                    ),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ],
                ),
              ),
              ChevronDown(open: open),
              const SizedBox(width: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.items, required this.onTap});

  final List<String> items;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 36,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (_, i) => GestureDetector(
        onTap: () => onTap(items[i]),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: Colors.white.withValues(alpha: 0.08),
            border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
          ),
          child: Text(items[i].tr, style: AppText.inter(size: 13)),
        ),
      ),
    ),
  );
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.black.withValues(alpha: 0.55),
          border: Border.all(color: Colors.white24),
        ),
        child: Icon(icon, size: 19, color: Colors.white),
      ),
    ),
  );
}

/// Subtle checkerboard, so transparent areas read as transparent.
class _Checkerboard extends StatelessWidget {
  const _Checkerboard();

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(painter: CheckerboardPainter());
}

class CheckerboardPainter extends CustomPainter {
  const CheckerboardPainter({this.cell = 12});

  final double cell;

  @override
  void paint(Canvas canvas, Size size) {
    final a = Paint()..color = const Color(0xFF1E1E1E);
    final b = Paint()..color = const Color(0xFF2A2A2A);
    canvas.drawRect(Offset.zero & size, a);
    for (var y = 0; y * cell < size.height; y++) {
      for (var x = (y.isEven ? 0 : 1); x * cell < size.width; x += 2) {
        canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), b);
      }
    }
  }

  @override
  bool shouldRepaint(CheckerboardPainter old) => old.cell != cell;
}

/// The primary button, styled like Create Image's Generate: shows the
/// running job's progress (tap to view it).
class ToolButton extends StatelessWidget {
  const ToolButton({
    super.key,
    required this.label,
    required this.onTap,
    this.jobOwner,
  });

  final String label;
  final VoidCallback onTap;
  final String? jobOwner;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: GenerationService.instance,
      builder: (context, _) {
        final job = GenerationService.instance.current;
        final isOwner = jobOwner == null ||
            (job != null &&
                (job.settings.style == jobOwner || job.task?.tool == jobOwner));
        final running = job != null && job.active && isOwner;
        final f = running ? job.fraction : null;
        final text = running
            ? (f == null
                  ? '${'Working…'.tr} · ${'view'.tr}'
                  : '${'Working'.tr} ${(f * 100).round()}% · ${'view'.tr}')
            : label;
        return Semantics(
          button: true,
          label: text,
          excludeSemantics: true,
          child: GestureDetector(
            onTap: onTap,
            child: SizedBox(
              height: 56,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(100),
                child: BrandPill(
                  child: Stack(
                    children: [
                      if (f != null)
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
                              text,
                              style: AppText.inter(
                                size: 15.sp,
                                weight: FontWeight.w600,
                                color: Colors.black,
                                letterSpacing: AppText.track(15),
                                height: 1.2,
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
