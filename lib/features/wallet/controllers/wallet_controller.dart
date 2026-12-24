import 'package:get/get.dart';
import 'package:craftai_studio_mobile/core/constants/app_colors.dart';
import 'package:craftai_studio_mobile/core/services/supabase_service.dart';
import 'package:craftai_studio_mobile/core/utils/app_logger.dart';
import 'package:craftai_studio_mobile/data/models/wallet_model.dart';
import 'package:craftai_studio_mobile/features/shell/controllers/shell_controller.dart';

class CreditPackageModel {
  final String packageId;
  final String name;
  final double priceInr;
  final double priceUsd;
  final int credits;
  final int bonusCredits;
  final String badge;
  final bool isPopular;

  const CreditPackageModel({
    required this.packageId,
    required this.name,
    required this.priceInr,
    required this.priceUsd,
    required this.credits,
    required this.bonusCredits,
    required this.badge,
    this.isPopular = false,
  });

  int get totalCredits => credits + bonusCredits;

  String get formattedCredits {
    final s = totalCredits.toString();
    if (s.length <= 3) return s;
    return '${s.substring(0, s.length - 3)},${s.substring(s.length - 3)}';
  }

  String get priceInrLabel => '₹${priceInr.toInt()}';

  factory CreditPackageModel.fromJson(Map<String, dynamic> json) {
    return CreditPackageModel(
      packageId: (json['package_id'] ?? json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Credit Pack').toString(),
      priceInr: (json['price_inr'] as num?)?.toDouble() ?? 0.0,
      priceUsd: (json['price_usd'] as num?)?.toDouble() ?? 0.0,
      credits: (json['credits'] as num?)?.toInt() ?? 0,
      bonusCredits: (json['bonus_credits'] as num?)?.toInt() ?? 0,
      badge: (json['badge'] ?? '').toString(),
      isPopular: json['is_popular'] == true,
    );
  }
}

class WalletLedgerItem {
  final String id;
  final double amount;
  final double balanceAfter;
  final String description;
  final String createdAt;

  const WalletLedgerItem({
    required this.id,
    required this.amount,
    required this.balanceAfter,
    required this.description,
    required this.createdAt,
  });

  factory WalletLedgerItem.fromJson(Map<String, dynamic> json) {
    return WalletLedgerItem(
      id: (json['id'] ?? '').toString(),
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      balanceAfter: (json['balance_after'] as num?)?.toDouble() ?? 0.0,
      description: (json['description'] ?? json['tx_type'] ?? 'Wallet Transaction').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

class WalletController extends GetxController {
  final ShellController shellCtrl = Get.find<ShellController>();

  static const List<CreditPackageModel> canonicalPackages = [
    CreditPackageModel(
      packageId: 'pack_starter_99',
      name: 'Starter Pack',
      priceInr: 99,
      priceUsd: 1.29,
      credits: 100,
      bonusCredits: 0,
      badge: 'Quick Trial',
    ),
    CreditPackageModel(
      packageId: 'pack_creator_249',
      name: 'Creator Pack',
      priceInr: 249,
      priceUsd: 2.99,
      credits: 250,
      bonusCredits: 50,
      badge: 'Most Popular',
      isPopular: true,
    ),
    CreditPackageModel(
      packageId: 'pack_pro_499',
      name: 'Pro Studio Pack',
      priceInr: 499,
      priceUsd: 5.99,
      credits: 500,
      bonusCredits: 150,
      badge: 'Best Value',
    ),
    CreditPackageModel(
      packageId: 'pack_master_999',
      name: 'Master Agency Pack',
      priceInr: 999,
      priceUsd: 11.99,
      credits: 1000,
      bonusCredits: 500,
      badge: 'Max Power',
    ),
  ];

  final RxList<CreditPackageModel> packages = <CreditPackageModel>[...canonicalPackages].obs;
  final RxList<WalletLedgerItem> ledgerItems = <WalletLedgerItem>[].obs;
  final RxBool isLoadingPackages = false.obs;
  final RxBool isLoadingLedger = false.obs;

  Rx<WalletModel> get wallet => shellCtrl.walletModel;

  @override
  void onInit() {
    super.onInit();
    refreshAll();
  }

  Future<void> refreshAll() async {
    await Future.wait([
      shellCtrl.fetchWalletCredits(),
      fetchCreditPackages(),
      fetchWalletLedger(),
    ]);
  }

  Future<void> fetchCreditPackages() async {
    isLoadingPackages.value = true;
    try {
      final rows = await SupabaseService.client
          .from('credit_packages')
          .select('*')
          .eq('is_active', true)
          .order('sort_order', ascending: true);
      if (rows.isNotEmpty) {
        packages.assignAll(
          rows.map((r) => CreditPackageModel.fromJson(r)).toList(),
        );
      }
    } catch (e) {
      AppLogger.d('credit_packages fetch fallback: $e', tag: 'WALLET');
    } finally {
      isLoadingPackages.value = false;
    }
  }

  Future<void> fetchWalletLedger() async {
    final uid = SupabaseService.client.auth.currentUser?.id;
    if (uid == null || uid.isEmpty) {
      ledgerItems.clear();
      return;
    }
    isLoadingLedger.value = true;
    try {
      final rows = await SupabaseService.client
          .from('wallet_ledger')
          .select('id,amount,balance_after,description,tx_type,created_at')
          .eq('user_id', uid)
          .order('created_at', ascending: false)
          .limit(20);
      ledgerItems.assignAll(
        rows.map((r) => WalletLedgerItem.fromJson(r)).toList(),
      );
    } catch (e) {
      AppLogger.d('wallet_ledger fetch skipped: $e', tag: 'WALLET');
    } finally {
      isLoadingLedger.value = false;
    }
  }

  void buyCreditPack(String name, double credits, double priceInr) {
    Get.snackbar(
      'Top Up via CraftAI Web',
      'Selected $name (${credits.toInt()} Credits • ₹${priceInr.toInt()}). Complete Razorpay checkout on CraftAI Studio Web — credits sync instantly!',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: AppColors.surface,
      colorText: AppColors.textPrimary,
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
