import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:craftai_studio_mobile/core/constants/app_colors.dart';
import 'package:craftai_studio_mobile/core/services/supabase_service.dart';
import 'package:craftai_studio_mobile/core/utils/app_logger.dart';
import 'package:craftai_studio_mobile/data/models/wallet_model.dart';
import 'package:craftai_studio_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:craftai_studio_mobile/features/explore/controllers/explore_controller.dart';
import 'package:craftai_studio_mobile/features/library/controllers/collection_controller.dart';
import 'package:craftai_studio_mobile/features/library/controllers/library_controller.dart';
import 'package:craftai_studio_mobile/features/studio/presentation/controllers/studio_controller.dart';
import 'package:craftai_studio_mobile/shared/widgets/designer/feed_card.dart' show feedLikes;

/// [ShellController] manages the root navigation shell of the application.
///
/// Responsibilities:
/// - Tracks active bottom navigation tab index ([currentIndex])
/// - Holds reactive user wallet credits balance ([userCredits]) across all tabs
/// - Synchronizes credit state with Supabase wallets ledger
class ShellController extends GetxController with WidgetsBindingObserver {
  static ShellController get to => Get.find<ShellController>();

  RealtimeChannel? _userSyncChannel;
  DateTime _lastResumeSync = DateTime.fromMillisecondsSinceEpoch(0);

  /// Active tab index: 0 = Explore, 1 = Studio, 2 = AI Tools, 3 = Library, 4 = Profile.
  final RxInt currentIndex = 0.obs;

  /// Observable wallet credit balance.
  /// Starts at 0.0 with isWalletLoaded flag to prevent flashing 500 before remote fetch completes.
  final RxDouble userCredits = 0.0.obs;
  final RxBool isWalletLoaded = false.obs;
  final RxBool isWalletLoading = false.obs;

  static const _storage = FlutterSecureStorage();

  /// Complete observable dual-ledger wallet model (purchased, royalties, free)
  final Rx<WalletModel> walletModel = WalletModel(
    purchasedBalance: 0.0,
    earnedRoyaltyBalance: 0.0,
    freeDailyBalance: 0.0,
    totalGenerations: 0,
    totalRoyaltiesEarned: 0.0,
  ).obs;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _loadCachedWallet();
    fetchWalletCredits();
    _subscribeUserSync();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _unsubscribeUserSync();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      // Release Supabase Realtime slot & battery when backgrounded
      _unsubscribeUserSync();
    } else if (state == AppLifecycleState.resumed) {
      _onAppResumed();
    }
  }

  void ensureUserSync() {
    if (_userSyncChannel == null) {
      _subscribeUserSync();
    }
  }

  void _subscribeUserSync() {
    final uid = SupabaseService.instance.currentUser?.id;
    if (uid == null || uid.isEmpty) return;
    _unsubscribeUserSync();
    try {
      final channel = SupabaseService.client.channel('user_sync_$uid');
      channel
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'wallets',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: uid,
            ),
            callback: (payload) {
              final row = payload.newRecord;
              if (row.isNotEmpty) {
                final purchased = (row['purchased_balance'] as num?)?.toDouble() ?? 0.0;
                final royalty = (row['earned_royalty_balance'] as num?)?.toDouble() ?? 0.0;
                final free = ((row['welcome_credits_balance'] ?? row['free_daily_balance']) as num?)?.toDouble() ?? 0.0;
                userCredits.value = purchased + royalty + free;
                walletModel.value = WalletModel(
                  purchasedBalance: purchased,
                  earnedRoyaltyBalance: royalty,
                  freeDailyBalance: free,
                  totalGenerations: (row['total_generations'] as num?)?.toInt() ?? 0,
                  totalRoyaltiesEarned: (row['total_royalties_earned'] as num?)?.toDouble() ?? 0.0,
                );
                _persistBalance();
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.delete,
            schema: 'public',
            table: 'wallets',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: uid,
            ),
            callback: (_) {
              if (Get.isRegistered<AuthController>()) {
                Get.find<AuthController>().signOut();
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'explore_prompts',
            callback: (payload) {
              final row = payload.newRecord;
              final pid = row['id']?.toString() ?? '';
              if (pid.isEmpty || !Get.isRegistered<ExploreController>()) return;
              final ctrl = Get.find<ExploreController>();
              final idx = ctrl.cards.indexWhere((c) => c.id == pid);
              if (idx != -1) {
                final card = ctrl.cards[idx];
                ctrl.cards[idx] = card.copyWith(
                  likeCount: (row['likes_count'] as num?)?.toInt() ?? card.likeCount,
                  downloadCount: (row['downloads_count'] as num?)?.toInt() ?? card.downloadCount,
                );
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'prompt_likes',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: uid,
            ),
            callback: (payload) {
              final pid = payload.newRecord['prompt_id']?.toString() ?? '';
              if (pid.isEmpty) return;
              feedLikes.value = {...feedLikes.value, pid};
              if (Get.isRegistered<ExploreController>()) {
                final ctrl = Get.find<ExploreController>();
                final idx = ctrl.cards.indexWhere((c) => c.id == pid);
                if (idx != -1) {
                  ctrl.cards[idx] = ctrl.cards[idx].copyWith(isLiked: true);
                }
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.delete,
            schema: 'public',
            table: 'prompt_likes',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: uid,
            ),
            callback: (payload) {
              final pid = payload.oldRecord['prompt_id']?.toString() ?? '';
              if (pid.isEmpty) return;
              final next = {...feedLikes.value}..remove(pid);
              feedLikes.value = next;
              if (Get.isRegistered<ExploreController>()) {
                final ctrl = Get.find<ExploreController>();
                final idx = ctrl.cards.indexWhere((c) => c.id == pid);
                if (idx != -1) {
                  ctrl.cards[idx] = ctrl.cards[idx].copyWith(isLiked: false);
                }
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'collection_items',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: uid,
            ),
            callback: (_) {
              if (Get.isRegistered<CollectionController>()) {
                Get.find<CollectionController>().fetchCollections();
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'jobs',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: uid,
            ),
            callback: (payload) {
              final status = payload.newRecord['status']?.toString().toLowerCase() ?? '';
              if (payload.eventType == PostgresChangeEvent.delete || status == 'completed') {
                if (Get.isRegistered<LibraryController>()) {
                  Get.find<LibraryController>().fetchUserCreations(isRefresh: true);
                }
              }
            },
          )
          .subscribe();
      _userSyncChannel = channel;
    } catch (e) {
      AppLogger.d('Realtime user_sync skipped: $e', tag: 'WALLET');
    }
  }

  void _unsubscribeUserSync() {
    final ch = _userSyncChannel;
    if (ch != null) {
      _userSyncChannel = null;
      try {
        SupabaseService.client.removeChannel(ch);
      } catch (_) {}
    }
  }

  Future<void> _onAppResumed() async {
    final now = DateTime.now();
    if (now.difference(_lastResumeSync).inSeconds < 15) {
      _subscribeUserSync();
      return;
    }
    _lastResumeSync = now;
    final current = SupabaseService.instance.currentUser;
    if (current == null) return;

    try {
      // Server-side JWT validation: auto-sign out if account was deleted on Web
      final userRes = await SupabaseService.client.auth.getUser();
      if (userRes.user == null) {
        if (Get.isRegistered<AuthController>()) {
          await Get.find<AuthController>().signOut();
        }
        return;
      }
    } catch (_) {}

    _subscribeUserSync();
    await fetchWalletCredits();
    if (Get.isRegistered<ExploreController>()) {
      Get.find<ExploreController>().fetchExploreCards(isRefresh: true);
    }
    if (Get.isRegistered<LibraryController>()) {
      Get.find<LibraryController>().fetchUserCreations(isRefresh: true);
    }
  }

  /// Restores last known wallet balance from secure storage for 0ms initial render
  Future<void> _loadCachedWallet() async {
    try {
      final user = SupabaseService.instance.currentUser;
      if (user != null) {
        final cached = await _storage.read(key: 'craftai_credits_${user.id}');
        if (cached != null) {
          final parsed = double.tryParse(cached);
          if (parsed != null && !isWalletLoaded.value) {
            userCredits.value = parsed;
            walletModel.value = WalletModel(
              purchasedBalance: parsed,
              earnedRoyaltyBalance: 0.0,
              freeDailyBalance: 0.0,
              totalGenerations: 0,
              totalRoyaltiesEarned: 0.0,
            );
            isWalletLoaded.value = true;
            AppLogger.d('Restored cached wallet credits: $parsed Cr', tag: 'WALLET');
          }
        }
      }
    } catch (_) {}
  }

  /// Fetches latest wallet balance from Supabase wallets table
  Future<void> fetchWalletCredits() async {
    ensureUserSync();
    final user = SupabaseService.instance.currentUser;
    if (user == null) {
      isWalletLoading.value = false;
      return;
    }

    isWalletLoading.value = true;
    try {
      final res = await SupabaseService.client
          .from('wallets')
          .select('*')
          .eq('user_id', user.id)
          .maybeSingle();

      if (res != null) {
        final wallet = WalletModel.fromJson(res);
        walletModel.value = wallet;
        userCredits.value = wallet.totalSpendable;
        isWalletLoaded.value = true;
        try {
          await _storage.write(key: 'craftai_credits_${user.id}', value: wallet.totalSpendable.toString());
        } catch (_) {}
        AppLogger.s('Synced wallet balance from Supabase: ${userCredits.value} Cr (Purchased: ${wallet.purchasedBalance}, Royalties: ${wallet.earnedRoyaltyBalance}, Free: ${wallet.freeDailyBalance})', tag: 'WALLET');
      } else {
        // Brand new user: auto-create wallet row in Supabase with initial 500 credits
        try {
          await SupabaseService.client.from('wallets').upsert({
            'user_id': user.id,
            'welcome_credits_balance': 500.0,
            'free_daily_balance': 500.0,
            'purchased_balance': 0.0,
            'earned_royalty_balance': 0.0,
          }, onConflict: 'user_id');
          userCredits.value = 500.0;
          isWalletLoaded.value = true;
          walletModel.value = WalletModel(
            purchasedBalance: 0.0,
            earnedRoyaltyBalance: 0.0,
            freeDailyBalance: 500.0,
            totalGenerations: 0,
            totalRoyaltiesEarned: 0.0,
          );
          try {
            await _storage.write(key: 'craftai_credits_${user.id}', value: '500.0');
          } catch (_) {}
          AppLogger.s('Initialized new user wallet with 500.0 Cr in Supabase', tag: 'WALLET');
        } catch (_) {}
      }
    } catch (e) {
      AppLogger.d('Wallet fetch skipped or table pending migration: $e', tag: 'WALLET');
    } finally {
      isWalletLoading.value = false;
    }
  }

  /// Programmatically switches the active bottom bar tab.
  /// [index]: 0 (Explore), 1 (Studio), 2 (AI Tools), 3 (Library), 4 (Profile).
  void switchTab(int index) {
    if (Get.isRegistered<StudioController>()) {
      final studioCtrl = Get.find<StudioController>();
      if (studioCtrl.isGenerating.value && index != 3) {
        Get.snackbar(
          'Generation in Progress ⏳',
          'Canvas is currently generating your artwork on GPU. Please wait a moment.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surface,
          colorText: AppColors.primary,
          duration: const Duration(seconds: 2),
        );
        return;
      }
    }
    currentIndex.value = index;
  }

  /// Deducts [amount] credits from the user's wallet.
  /// Automatically triggers reactive UI updates for credit badges and syncs to Supabase.
  void deductCredits(double amount) {
    if (userCredits.value >= amount) {
      userCredits.value -= amount;
      final current = walletModel.value;
      double remaining = amount;
      double newFree = current.freeDailyBalance;
      double newPurchased = current.purchasedBalance;
      double newRoyalty = current.earnedRoyaltyBalance;

      if (newFree >= remaining) {
        newFree -= remaining;
        remaining = 0;
      } else {
        remaining -= newFree;
        newFree = 0;
        if (newPurchased >= remaining) {
          newPurchased -= remaining;
          remaining = 0;
        } else {
          remaining -= newPurchased;
          newPurchased = 0;
          newRoyalty = (newRoyalty - remaining).clamp(0.0, double.infinity);
        }
      }

      walletModel.value = WalletModel(
        purchasedBalance: newPurchased,
        earnedRoyaltyBalance: newRoyalty,
        freeDailyBalance: newFree,
        totalGenerations: current.totalGenerations + 1,
        totalRoyaltiesEarned: current.totalRoyaltiesEarned,
      );
      _persistBalance();
    }
  }

  /// Adds [amount] credits to the user's wallet (e.g. after a pack purchase or reward).
  void addCredits(double amount, {bool isPurchased = false}) {
    userCredits.value += amount;
    final current = walletModel.value;
    walletModel.value = WalletModel(
      purchasedBalance: isPurchased ? current.purchasedBalance + amount : current.purchasedBalance,
      earnedRoyaltyBalance: current.earnedRoyaltyBalance,
      freeDailyBalance: isPurchased ? current.freeDailyBalance : current.freeDailyBalance + amount,
      totalGenerations: current.totalGenerations,
      totalRoyaltiesEarned: current.totalRoyaltiesEarned,
    );
    _persistBalance();
  }

  Future<void> _persistBalance() async {
    try {
      final user = SupabaseService.instance.currentUser;
      if (user != null) {
        await _storage.write(
          key: 'craftai_credits_${user.id}',
          value: userCredits.value.toString(),
        );
      }
    } catch (_) {}
  }

  /// Cleans up in-memory wallet balances, secure cache, and closes Realtime sync on user sign-out
  void clearLocalData() {
    _unsubscribeUserSync();
    try {
      final uid = SupabaseService.client.auth.currentUser?.id;
      if (uid != null && uid.isNotEmpty) {
        _storage.delete(key: 'craftai_credits_$uid');
      }
    } catch (_) {}
    userCredits.value = 0.0;
    isWalletLoaded.value = false;
    isWalletLoading.value = false;
    walletModel.value = WalletModel(
      purchasedBalance: 0.0,
      earnedRoyaltyBalance: 0.0,
      freeDailyBalance: 0.0,
      totalGenerations: 0,
      totalRoyaltiesEarned: 0.0,
    );
  }
}

