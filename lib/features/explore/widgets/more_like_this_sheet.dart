import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:craftai_studio_mobile/core/constants/app_colors.dart';
import 'package:craftai_studio_mobile/data/models/explore_card_model.dart';
import 'package:craftai_studio_mobile/features/explore/controllers/explore_controller.dart';
import 'package:craftai_studio_mobile/features/explore/views/explore_image_detail_view.dart';
import 'package:craftai_studio_mobile/shared/widgets/app_network_image.dart';

class MoreLikeThisSheet extends StatelessWidget {
  final ExploreCardModel referenceCard;
  const MoreLikeThisSheet({super.key, required this.referenceCard});

  @override
  Widget build(BuildContext context) {
    final future = Get.isRegistered<ExploreController>()
        ? Get.find<ExploreController>().fetchSimilarCreations(referenceCard.id)
        : Future.value(<ExploreCardModel>[]);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.all(16.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'More Like This',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.bold, color: AppColors.primary),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Text(
                    referenceCard.category,
                    style: TextStyle(fontSize: 11.sp, color: AppColors.textMuted),
                  ),
                ],
              ),
              SizedBox(height: 12.h),
              SizedBox(
                height: 120.h,
                child: FutureBuilder<List<ExploreCardModel>>(
                  future: future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return Center(child: CircularProgressIndicator(color: AppColors.primary));
                    }
                    final items = (snapshot.data ?? [])
                        .where((c) => c.id != referenceCard.id)
                        .toList();
                    if (items.isEmpty) {
                      return Center(
                        child: Text(
                          'No similar artworks found yet.',
                          style: TextStyle(fontSize: 12.sp, color: AppColors.textSecondary),
                        ),
                      );
                    }
                    return ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: items.length,
                      itemBuilder: (context, i) {
                        final card = items[i];
                        return GestureDetector(
                          onTap: () {
                            Navigator.of(context).pop();
                            Get.to(() => ExploreImageDetailView(card: card));
                          },
                          child: Container(
                            width: 100.w,
                            margin: EdgeInsets.only(right: 8.w),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10.r),
                              border: Border.all(color: AppColors.border),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: AppNetworkImage(
                              imageUrl: card.previewUrl,
                              fit: BoxFit.cover,
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
