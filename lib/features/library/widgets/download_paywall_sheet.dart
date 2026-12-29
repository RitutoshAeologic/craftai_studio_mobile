import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:craftai_studio_mobile/core/constants/app_colors.dart';
import 'package:craftai_studio_mobile/core/constants/app_dimens.dart';
import 'package:craftai_studio_mobile/core/design/craft_theme.dart' show AppText;
import 'package:craftai_studio_mobile/shared/widgets/designer/common.dart' show BrandPill;
import 'package:craftai_studio_mobile/data/models/job_model.dart';
import '../controllers/library_controller.dart';

class DownloadPaywallSheet extends StatefulWidget {
  final JobModel job;
  const DownloadPaywallSheet({super.key, required this.job});

  @override
  State<DownloadPaywallSheet> createState() => _DownloadPaywallSheetState();
}

class _DownloadPaywallSheetState extends State<DownloadPaywallSheet> {
  bool _isProcessing = false;

  @override
  Widget build(BuildContext context) {
    final LibraryController controller = Get.find<LibraryController>();

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.all(20.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.verified_outlined, color: AppColors.primary, size: 36.sp),
              SizedBox(height: 8.h),
              Text(
                'Lossless 4K Master Export',
                style: TextStyle(fontSize: 17.sp, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              ),
              SizedBox(height: 6.h),
              Text(
                widget.job.isDownloadUnlocked
                    ? 'This image was previously unlocked. Re-downloading is free.'
                    : 'Unlock the full-resolution master file without watermark for ${widget.job.downloadCost} Credits. Re-downloads are always free.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.sp, color: AppColors.textSecondary),
              ),
              SizedBox(height: 16.h),
              SizedBox(
                width: double.infinity,
                height: AppDimens.footerButtonHeight,
                child: GestureDetector(
                  onTap: _isProcessing
                      ? null
                      : () async {
                          setState(() => _isProcessing = true);
                          try {
                            await controller.unlock4KDownload(widget.job);
                            if (context.mounted) {
                              Navigator.of(context).pop();
                            }
                          } finally {
                            if (mounted) {
                              setState(() => _isProcessing = false);
                            }
                          }
                        },
                  child: Opacity(
                    opacity: _isProcessing ? 0.65 : 1.0,
                    child: BrandPill(
                      child: Center(
                        child: _isProcessing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.black),
                                ),
                              )
                            : Text(
                                widget.job.isDownloadUnlocked
                                    ? 'Copy Download Link (Free)'
                                    : 'Confirm & Unlock (${widget.job.downloadCost} Credits)',
                                style: AppText.inter(
                                  size: 15.sp,
                                  weight: FontWeight.w600,
                                  color: Colors.black,
                                  letterSpacing: AppText.track(15),
                                  height: 1.2,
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
    );
  }
}
