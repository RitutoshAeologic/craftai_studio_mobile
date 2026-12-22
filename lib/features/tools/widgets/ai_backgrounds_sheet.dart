import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:craftai_studio_mobile/core/constants/app_colors.dart';
import 'package:craftai_studio_mobile/core/constants/app_dimens.dart';
import 'package:craftai_studio_mobile/core/constants/app_icons.dart';
import 'package:craftai_studio_mobile/core/constants/app_text_styles.dart';
import 'package:craftai_studio_mobile/shared/widgets/interactions/bouncy_tap.dart';
import 'package:craftai_studio_mobile/shared/widgets/glass/modern_ai_button.dart';
import 'package:craftai_studio_mobile/features/tools/controllers/tools_controller.dart';
import 'tool_result_preview_sheet.dart';
import 'package:craftai_studio_mobile/features/library/controllers/library_controller.dart';

class AiBackgroundsSheet extends StatefulWidget {
  const AiBackgroundsSheet({super.key});

  static void show(BuildContext context) {
    if (Get.isRegistered<ToolsController>()) {
      Get.find<ToolsController>().clearActiveSession();
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AiBackgroundsSheet(),
    );
  }

  @override
  State<AiBackgroundsSheet> createState() => _AiBackgroundsSheetState();
}

class _AiBackgroundsSheetState extends State<AiBackgroundsSheet> {
  final ToolsController controller = Get.find<ToolsController>();
  String? _selectedImagePath;
  String _selectedMode = 'smart'; // 'pure_white', 'smart', 'marble', 'wood', 'neon', 'custom'
  String _selectedTemplateId = 'smart';
  String _selectedRatio = 'Auto';
  String _selectedQuality = '1k'; // '1k', '2k'
  bool _harmonizeLighting = true;
  final TextEditingController _customBackdropCtrl = TextEditingController();

  final List<String> _ratios = ['Auto', '1:1', '4:5', '9:16', '16:9'];

  final List<Map<String, dynamic>> _backdropTemplates = const [
    {
      'id': 'pure_white',
      'title': 'Pure white',
      'subtitle': 'Commercial Cyclo',
      'iconData': AppIcons.backdropPureWhite,
      'mode': 'pure_white',
      'backdrop': '',
      'isFree': true,
      'accent': Color(0xFF94A3B8),
    },
    {
      'id': 'smart',
      'title': 'Smart',
      'subtitle': 'Product Keylight',
      'iconData': AppIcons.backdropSmart,
      'mode': 'smart',
      'backdrop': 'commercial photorealistic studio keylight',
      'isFree': false,
      'accent': Color(0xFF6366F1),
    },
    {
      'id': 'marble',
      'title': 'Luxury Marble',
      'subtitle': 'Studio Pedestal',
      'iconData': AppIcons.backdropMarble,
      'mode': 'marble',
      'backdrop': 'luxury marble pedestal overhead soft spotlight',
      'isFree': false,
      'accent': Color(0xFFF59E0B),
    },
    {
      'id': 'wood',
      'title': 'Warm Wood',
      'subtitle': 'Cozy Cafe Table',
      'iconData': AppIcons.backdropWood,
      'mode': 'wood',
      'backdrop': 'warm wooden tabletop cafe ambient lighting',
      'isFree': false,
      'accent': Color(0xFFD97706),
    },
    {
      'id': 'neon',
      'title': 'Cyber Neon',
      'subtitle': 'Futuristic Glow',
      'iconData': AppIcons.backdropNeon,
      'mode': 'neon',
      'backdrop': 'cyberpunk neon city illumination reflections',
      'isFree': false,
      'accent': Color(0xFF06B6D4),
    },
    {
      'id': 'custom',
      'title': 'Custom Backdrop',
      'subtitle': 'Write Any Prompt',
      'iconData': AppIcons.backdropCustom,
      'mode': 'custom',
      'backdrop': '',
      'isFree': false,
      'accent': Color(0xFF10B981),
    },
  ];

  @override
  void initState() {
    super.initState();
    controller.clearActiveSession();
  }

  @override
  void dispose() {
    _customBackdropCtrl.dispose();
    controller.clearActiveSession();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final file = await controller.pickImage(source);
    if (file != null && mounted) {
      setState(() {
        _selectedImagePath = file.path;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPureWhite = _selectedMode == 'pure_white';
    final creditCost = isPureWhite ? 0 : (_selectedQuality == '1k' ? 10 : 14);

    return ClipRRect(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          height: MediaQuery.of(context).size.height * 0.88,
          decoration: BoxDecoration(
            color: AppColors.glassDarkSurface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
            border: Border(
              top: BorderSide(color: AppColors.glassBorder, width: 1.2.w),
            ),
          ),
          child: Column(
            children: [
              // Drag handle
              SizedBox(height: 10.h),
              Container(
                width: 36.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(2.r),
                ),
              ),
              // Header
              Padding(
                padding: EdgeInsets.fromLTRB(20.w, 8.h, 16.w, 12.h),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'AI Backgrounds',
                      style: AppTextStyles.h2.copyWith(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    BouncyTap(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        padding: EdgeInsets.all(6.r),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLight.withValues(alpha: 0.60),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.close, size: 18.sp, color: AppColors.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1.h, color: AppColors.glassBorderSubtle),

              // Scrollable Options
              Expanded(
                child: ListView(
                  padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                  children: [
                    // 1. Upload Section
                    _buildUploadSection(),
                    SizedBox(height: 16.h),

                    // 2. Choose a Background (Segmented Control)
                    _buildModeSelector(),
                    SizedBox(height: 16.h),

                    // 3. Custom Backdrop / Prompt Refinement Input
                    if (_selectedMode != 'pure_white') ...[
                      Padding(
                        padding: EdgeInsets.only(bottom: 6.h),
                        child: Text(
                          _selectedTemplateId == 'custom'
                              ? 'Describe Desired Scene'
                              : 'Refine Scene Prompt (Optional)',
                          style: AppTextStyles.captionBold.copyWith(color: AppColors.textSecondary),
                        ),
                      ),
                      TextField(
                        controller: _customBackdropCtrl,
                        style: AppTextStyles.bodySmall,
                        decoration: InputDecoration(
                          hintText: _selectedTemplateId == 'custom'
                              ? 'e.g. Modern marble podium with sunlight'.tr
                              : 'Tweak lighting, materials or background details...'
                                  .tr,
                          hintStyle: AppTextStyles.caption.copyWith(color: AppColors.textTertiary),
                          filled: true,
                          fillColor: AppColors.surfaceLight.withValues(alpha: 0.50),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppDimens.radiusMd),
                            borderSide: BorderSide(color: AppColors.glassBorderSubtle),
                          ),
                          contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                        ),
                      ),
                      SizedBox(height: 16.h),
                    ],

                    // 4. Output Ratio Dropdown
                    _buildRatioDropdown(),
                    SizedBox(height: 16.h),

                    // 5. Lighting Harmonization (CIELAB Color Match & Edge Rim synthesis)
                    if (!isPureWhite) ...[
                      _buildHarmonizationToggle(),
                      SizedBox(height: 16.h),
                    ],

                    // 6. Choose Quality
                    if (!isPureWhite) ...[
                      _buildQualitySelector(),
                      SizedBox(height: 16.h),
                    ],
                  ],
                ),
              ),

              // Bottom Fixed Action Button
              Container(
                padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 24.h),
                decoration: BoxDecoration(
                  color: AppColors.glassDarkSurface,
                  border: Border(top: BorderSide(color: AppColors.glassBorderSubtle)),
                ),
                child: Obx(() {
                  final isProcessing = controller.isProcessing.value;
                  final buttonLabel = isPureWhite
                      ? 'Replace background (Free)'
                      : 'Replace background ✦ $creditCost';

                  return ModernAiButton(
                    label: buttonLabel,
                    isLoading: isProcessing,
                    loadingMessage: controller.processingMessage.value.isNotEmpty
                        ? controller.processingMessage.value
                        : 'Diffusing Background...',
                    onPressed: isProcessing ? null : _handleReplaceBackground,
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUploadSection() {
    return Container(
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimens.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.photo_outlined, size: 18.sp, color: AppColors.textPrimary),
                  SizedBox(width: 8.w),
                  RichText(
                    text: TextSpan(
                      text: 'Upload an image ',
                      style: AppTextStyles.bodySmallBold.copyWith(color: AppColors.textPrimary),
                      children: [
                        TextSpan(text: '*', style: TextStyle(color: Colors.red, fontSize: 13.sp)),
                      ],
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: Icon(Icons.add_circle, color: AppColors.primary, size: 24.sp),
                onPressed: () => _showPickerSheet(),
              ),
            ],
          ),
          if (_selectedImagePath != null) ...[
            SizedBox(height: 10.h),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppDimens.radiusSm),
              child: SizedBox(
                height: 120.h,
                width: double.infinity,
                child: _selectedImagePath!.startsWith('http')
                    ? CachedNetworkImage(imageUrl: _selectedImagePath!, fit: BoxFit.contain)
                    : Image.file(File(_selectedImagePath!), fit: BoxFit.contain),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildModeSelector() {
    return Container(
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimens.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text('Choose a background', style: AppTextStyles.captionBold.copyWith(color: AppColors.textPrimary)),
              ),
              Text('6 Curated Presets', style: AppTextStyles.captionXs.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600)),
            ],
          ),
          SizedBox(height: 12.h),
          SizedBox(
            height: 108.h,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _backdropTemplates.length,
              separatorBuilder: (_, __) => SizedBox(width: 8.w),
              itemBuilder: (_, idx) {
                final t = _backdropTemplates[idx];
                final isSelected = _selectedTemplateId == t['id'];
                return BouncyTap(
                  onTap: () {
                    setState(() {
                      _selectedTemplateId = t['id'] as String;
                      _selectedMode = t['mode'] as String;
                      if (t['id'] != 'custom') {
                        _customBackdropCtrl.text = t['backdrop'] as String;
                      } else {
                        _customBackdropCtrl.clear();
                      }
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 112.w,
                    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 6.h),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? (t['accent'] as Color).withValues(alpha: 0.16)
                          : AppColors.surfaceLight.withValues(alpha: 0.50),
                      borderRadius: BorderRadius.circular(AppDimens.radiusMd),
                      border: Border.all(
                        color: isSelected ? (t['accent'] as Color) : AppColors.glassBorderSubtle,
                        width: isSelected ? 1.5 : 1.0,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: (t['accent'] as Color).withValues(alpha: 0.25),
                                blurRadius: 8.r,
                                offset: const Offset(0, 2),
                              )
                            ]
                          : null,
                    ),
                    child: SingleChildScrollView(
                      physics: const NeverScrollableScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Icon(
                                (t['iconData'] as IconData?) ?? AppIcons.backdropSmart,
                                size: 18.sp,
                                color: isSelected ? (t['accent'] as Color) : AppColors.textSecondary,
                              ),
                              if (t['isFree'] == true)
                                Container(
                                  padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
                                  decoration: BoxDecoration(
                                    color: AppColors.accentSuccess.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(AppDimens.radiusSm),
                                  ),
                                  child: Text(
                                    'FREE',
                                    style: AppTextStyles.captionXs.copyWith(
                                      color: AppColors.accentSuccess,
                                      fontSize: 9.sp,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          SizedBox(height: 6.h),
                          Text(
                            t['title'] as String,
                            style: AppTextStyles.captionBold.copyWith(
                              color: isSelected ? AppColors.textPrimary : AppColors.textSecondary,
                              fontSize: 11.sp,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            t['subtitle'] as String,
                            style: AppTextStyles.captionXs.copyWith(
                              color: AppColors.textTertiary,
                              fontSize: 9.sp,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          SizedBox(height: 10.h),
          Text(
            _selectedTemplateId == 'pure_white'
                ? '⚪ Pure White Cyclo: Clean seamless studio background with double occlusion shadow (Free).'
                : _selectedTemplateId == 'marble'
                    ? '🏛️ Luxury Marble: High-end display block with overhead spotlight.'
                    : _selectedTemplateId == 'wood'
                        ? '🪵 Warm Wood: Cozy cafe tabletop with sunlight and ambient glow.'
                        : _selectedTemplateId == 'neon'
                            ? '🌆 Cyber Neon: Atmospheric cyan and magenta studio backlight.'
                            : _selectedTemplateId == 'studio'
                                ? '🏢 Modern Studio: Professional commercial product lighting.'
                                : '✍️ Custom Backdrop: Enter your specific artistic scene description below.',
            style: AppTextStyles.captionXs.copyWith(color: AppColors.textTertiary),
          ),
        ],
      ),
    );
  }

  Widget _buildRatioDropdown() {
    return Container(
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimens.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Output ratio', style: AppTextStyles.captionBold.copyWith(color: AppColors.textSecondary)),
          SizedBox(height: 8.h),
          DropdownButtonFormField<String>(
            initialValue: _selectedRatio,
            decoration: InputDecoration(
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppDimens.radiusSm),
                borderSide: BorderSide(color: AppColors.border),
              ),
              contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
            ),
            items: _ratios.map((r) => DropdownMenuItem(value: r, child: Text(r, style: AppTextStyles.bodySmall))).toList(),
            onChanged: (val) {
              if (val != null) setState(() => _selectedRatio = val);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHarmonizationToggle() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimens.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.wb_sunny_outlined, size: 16.sp, color: AppColors.primary),
                    SizedBox(width: 6.w),
                    Text('Lighting Harmonization', style: AppTextStyles.captionBold.copyWith(color: AppColors.textPrimary)),
                  ],
                ),
                SizedBox(height: 2.h),
                Text(
                  'Auto-blends subject with ambient color temperature & edge rim lighting',
                  style: AppTextStyles.captionXs.copyWith(color: AppColors.textTertiary, fontSize: 10.sp),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: _harmonizeLighting,
            activeTrackColor: AppColors.primary,
            onChanged: (val) => setState(() => _harmonizeLighting = val),
          ),
        ],
      ),
    );
  }

  Widget _buildQualitySelector() {
    return Container(
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimens.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Choose quality', style: AppTextStyles.captionBold.copyWith(color: AppColors.textSecondary)),
          SizedBox(height: 10.h),
          Row(
            children: [
              Expanded(child: _buildQualityOption('1k', 'Fast 1K', '✦ 10 per')),
              SizedBox(width: 12.w),
              Expanded(child: _buildQualityOption('2k', 'HD 2K', '✦ 14 per')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQualityOption(String qualityKey, String title, String costLabel) {
    final isSelected = _selectedQuality == qualityKey;
    return GestureDetector(
      onTap: () => setState(() => _selectedQuality = qualityKey),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.surface : AppColors.background,
          borderRadius: BorderRadius.circular(AppDimens.radiusMd),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title, style: AppTextStyles.captionBold.copyWith(color: AppColors.textPrimary)),
            Text(costLabel, style: AppTextStyles.captionXs.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  void _showPickerSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppDimens.radiusLg))),
      builder: (_) {
        final libCtrl = Get.isRegistered<LibraryController>() ? Get.find<LibraryController>() : null;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.photo_library, color: AppColors.primary),
                title: const Text('Choose from Gallery'),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: Icon(Icons.camera_alt, color: AppColors.primary),
                title: const Text('Take a Photo'),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.camera);
                },
              ),
              if (libCtrl != null && libCtrl.myCreations.isNotEmpty) ...[
                const Divider(),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Recent Creations', style: AppTextStyles.captionBold.copyWith(color: AppColors.textSecondary)),
                  ),
                ),
                SizedBox(
                  height: 70.h,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 6.h),
                    itemCount: libCtrl.myCreations.length.clamp(0, 10),
                    separatorBuilder: (_, __) => SizedBox(width: 8.w),
                    itemBuilder: (_, idx) {
                      final job = libCtrl.myCreations[idx];
                      return GestureDetector(
                        onTap: () {
                          Navigator.pop(context);
                          setState(() => _selectedImagePath = job.previewUrl);
                        },
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(AppDimens.radiusSm),
                          child: CachedNetworkImage(imageUrl: job.previewUrl, width: 60.w, height: 60.h, fit: BoxFit.cover),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _handleReplaceBackground() async {
    if (_selectedImagePath == null) {
      Get.snackbar('Image Required', 'Please upload a photo first.',
          snackPosition: SnackPosition.BOTTOM, backgroundColor: AppColors.surface, colorText: AppColors.accentWarning);
      return;
    }

    final outUrl = await controller.runAiBackground(
      path: _selectedImagePath!,
      mode: _selectedMode,
      customBackdrop: _customBackdropCtrl.text.trim().isNotEmpty ? _customBackdropCtrl.text.trim() : null,
      aspectRatio: _selectedRatio,
      quality: _selectedQuality,
      harmonizeLighting: _harmonizeLighting,
    );

    if (outUrl != null && mounted) {
      Navigator.of(context).pop();
      ToolResultPreviewSheet.show(
        context: context,
        title: 'AI Backgrounds',
        resultImageUrl: outUrl,
        originalImageUrl: _selectedImagePath,
        creditsUsed: _selectedMode == 'pure_white' ? 0.0 : (_selectedQuality == '1k' ? 10.0 : 14.0),
        badgeText: 'Mode: ${_selectedMode == "pure_white" ? "Pure White" : _selectedMode.capitalizeFirst} • $_selectedRatio',
        enableBeforeAfter: true,
      );
    }
  }
}
