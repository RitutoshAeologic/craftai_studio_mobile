import 'package:get/get.dart';
import 'package:craftai_studio_mobile/core/constants/app_colors.dart';
import 'package:craftai_studio_mobile/data/models/wallet_model.dart';
import 'package:craftai_studio_mobile/features/shell/controllers/shell_controller.dart';

class WalletController extends GetxController {
  final ShellController shellCtrl = Get.find<ShellController>();

  Rx<WalletModel> get wallet => shellCtrl.walletModel;

  @override
  void onInit() {
    super.onInit();
    shellCtrl.fetchWalletCredits();
  }

  void buyCreditPack(String name, double credits, double priceUsd) {
    Get.snackbar(
      'In-App Checkout Unavailable',
      'Mobile credit pack purchase is coming soon. Please top up securely from CraftAI Studio Web.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: AppColors.surface,
      colorText: AppColors.accentWarning,
    );
  }

  void requestPayout() {
    if (wallet.value.earnedRoyaltyBalance < 250.0) {
      Get.snackbar(
        'Minimum Payout Threshold',
        'Minimum withdrawal threshold is 250 credits (\$25.00 USD). Current earned balance: ${wallet.value.earnedRoyaltyBalance.toStringAsFixed(1)} credits.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.surface,
        colorText: AppColors.accentWarning,
      );
    } else {
      Get.snackbar(
        'Payouts Coming Soon',
        'Creator royalty withdrawals will be available once Stripe / PayPal payouts are connected.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.surface,
        colorText: AppColors.accentWarning,
      );
    }
  }
}
