import 'package:dio/dio.dart';
import 'package:flutter/material.dart' show Color;
import 'package:get/get.dart';
import 'package:craftai_studio_mobile/core/constants/app_colors.dart';
import 'package:craftai_studio_mobile/core/network/api_client.dart';
import 'package:craftai_studio_mobile/core/services/payment_service.dart';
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
  final PaymentService _paymentService = PaymentService();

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
  final RxBool isPurchasing = false.obs;

  Rx<WalletModel> get wallet => shellCtrl.walletModel;

  @override
  void onInit() {
    super.onInit();
    refreshAll();
  }

  @override
  void onClose() {
    _paymentService.dispose();
    super.onClose();
  }

  void clearLocalData() {
    ledgerItems.clear();
    isLoadingPackages.value = false;
    isLoadingLedger.value = false;
    isPurchasing.value = false;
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

  Future<void> purchasePackage(
    CreditPackageModel pkg, {
    void Function(int creditsAdded)? onSuccess,
    void Function(String message)? onError,
  }) async {
    if (isPurchasing.value) return;

    final user = SupabaseService.client.auth.currentUser;
    if (user == null) {
      const msg = 'Please sign in to purchase credits.';
      onError?.call(msg);
      return;
    }

    isPurchasing.value = true;
    try {
      final orderRes = await ApiClient.client.post(
        '/payments/create-order',
        data: {'package_id': pkg.packageId},
      );
      final orderData = Map<String, dynamic>.from(orderRes.data as Map);
      final orderId = (orderData['order_id'] ?? '').toString();
      final amountPaise = (orderData['amount_paise'] as num?)?.toInt() ?? (pkg.priceInr * 100).round();
      final keyId = (orderData['key_id'] ?? '').toString();
      final totalCredits = (orderData['total_credits'] as num?)?.toInt() ?? pkg.totalCredits;

      if (orderId.isEmpty || keyId.isEmpty) {
        throw Exception('Invalid order response from server.');
      }

      _paymentService.openCheckout(
        keyId: keyId,
        orderId: orderId,
        amountPaise: amountPaise,
        packageName: pkg.name,
        totalCredits: totalCredits,
        userEmail: user.email ?? '',
        onSuccess: (response) async {
          try {
            await ApiClient.client.post(
              '/payments/verify',
              data: {
                'package_id': pkg.packageId,
                'razorpay_order_id': response.orderId ?? orderId,
                'razorpay_payment_id': response.paymentId ?? '',
                'razorpay_signature': response.signature ?? '',
              },
            );
            await refreshAll();
            isPurchasing.value = false;
            onSuccess?.call(totalCredits);
          } catch (verifyErr) {
            isPurchasing.value = false;
            final errMsg = _extractDioError(verifyErr, 'Payment verification failed. Please contact support.');
            onError?.call(errMsg);
          }
        },
        onError: (failure) {
          isPurchasing.value = false;
          final msg = failure.message?.isNotEmpty == true
              ? failure.message!
              : 'Payment was cancelled or declined.';
          onError?.call(msg);
        },
        onExternalWallet: (walletResp) {
          isPurchasing.value = false;
          AppLogger.d('External wallet selected: ${walletResp.walletName}', tag: 'WALLET');
        },
      );
    } catch (e) {
      isPurchasing.value = false;
      final errMsg = _extractDioError(e, 'Could not start Razorpay checkout. Please try again.');
      onError?.call(errMsg);
    }
  }

  String _extractDioError(Object err, String fallback) {
    if (err is DioException) {
      final data = err.response?.data;
      if (data is Map && data['detail'] != null) {
        return data['detail'].toString();
      }
    }
    return fallback;
  }

  void buyCreditPack(String name, double credits, double priceInr) {
    final pkg = packages.firstWhereOrNull((p) => p.name == name || p.priceInr == priceInr) ??
        CreditPackageModel(
          packageId: 'pack_starter_99',
          name: name,
          priceInr: priceInr,
          priceUsd: 0,
          credits: credits.toInt(),
          bonusCredits: 0,
          badge: '',
        );

    purchasePackage(
      pkg,
      onSuccess: (added) {
        Get.snackbar(
          'Credits Added',
          '+$added Credits added to your CraftAI wallet!',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surface,
          colorText: const Color(0xFF10B981),
        );
      },
      onError: (msg) {
        Get.snackbar(
          'Payment Notice',
          msg,
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surface,
          colorText: AppColors.accentWarning,
        );
      },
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
