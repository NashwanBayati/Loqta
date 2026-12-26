import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'dart:math';

import '../models/coin_transaction.dart';
import '../models/coin_package.dart';

class WeeklyStayPlanState {
  final int completedDays;
  final bool claimedToday;
  final bool completionBonusAwarded;

  const WeeklyStayPlanState({
    required this.completedDays,
    required this.claimedToday,
    required this.completionBonusAwarded,
  });

  bool get isCompleted => completedDays >= 7;
}

class WeeklyStayClaimResult {
  final bool success;
  final bool alreadyClaimedToday;
  final bool alreadyCompleted;
  final int awardedCoins;
  final bool bonusGranted;

  const WeeklyStayClaimResult({
    this.success = false,
    this.alreadyClaimedToday = false,
    this.alreadyCompleted = false,
    this.awardedCoins = 0,
    this.bonusGranted = false,
  });
}

class SpinWheelResult {
  final bool success;
  final bool alreadySpunToday;
  final int coinsWon;

  const SpinWheelResult({
    this.success = false,
    this.alreadySpunToday = false,
    this.coinsWon = 0,
  });
}

/// Coin reward amounts – easy to change in one place.
class CoinRewards {
  static const int postProduct = 10;
  static const int postService = 10;
  static const int referralInviter = 50;
  static const int referralInvitee = 20;
  static const int shareProduct = 5;
  static const int dailyLogin = 3;
  static const int weeklyStayDaily = 100;
  static const int weeklyStayFinalBonus = 1000;

  // Spin wheel segments (coins per segment)
  static const List<int> spinWheelSegments = [10, 50, 25, 10, 100, 25, 10, 500];

  // Spend costs
  static const int boostPost = 30;
  static const int highlightPost = 20;
  static const int premiumListing = 50;
}

class ReferralInitResult {
  final bool referralApplied;
  final bool invalidCode;

  const ReferralInitResult({
    this.referralApplied = false,
    this.invalidCode = false,
  });
}

class BoostResult {
  final bool success;
  final bool insufficientCoins;
  final bool notOwner;
  final bool alreadyBoosted;
  final bool dailyLimitReached;

  const BoostResult({
    this.success = false,
    this.insufficientCoins = false,
    this.notOwner = false,
    this.alreadyBoosted = false,
    this.dailyLimitReached = false,
  });
}

class CoinService extends ChangeNotifier {
  // Read-only pending trusted rewards/receipt validation. Server rules also close writes.
  static bool get mutationsEnabled => false;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  int _coins = 0;
  bool _isLoading = false;

  int get coins => _coins;
  bool get isLoading => _isLoading;

  // ─────────────────────────── INITIALISE ────────────────────────────────
  /// Call once after user signs in to sync coins from Firestore.
  Future<void> loadUserCoins(String userId) async {
    _isLoading = true;
    notifyListeners();
    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      if (doc.exists) {
        _coins = (doc.data()?['coins'] as num?)?.toInt() ?? 0;
      }
    } catch (e) {
      debugPrint('[CoinService] loadUserCoins error: $e');
    }
    _isLoading = false;
    notifyListeners();
  }

  void resetCoins() {
    _coins = 0;
    notifyListeners();
  }

  // ─────────────────────────── EARN COINS ────────────────────────────────

  Future<bool> awardPostProduct(String userId, String postId) => _addCoins(
      userId: userId,
      amount: CoinRewards.postProduct,
      reason: 'نشر منتج',
      type: CoinTransactionType.reward,
      postId: postId);

  Future<bool> awardPostService(String userId, String postId) => _addCoins(
      userId: userId,
      amount: CoinRewards.postService,
      reason: 'نشر خدمة',
      type: CoinTransactionType.reward,
      postId: postId);

  Future<bool> awardShareProduct(String userId, String postId) => _addCoins(
      userId: userId,
      amount: CoinRewards.shareProduct,
      reason: 'مشاركة منتج',
      type: CoinTransactionType.reward,
      postId: postId);

  Future<bool> awardReferralInviter(String userId, String inviteeId) =>
      _addCoins(
          userId: userId,
          amount: CoinRewards.referralInviter,
          reason: 'دعوة صديق: $inviteeId',
          type: CoinTransactionType.reward);

  Future<bool> awardReferralInvitee(String userId) => _addCoins(
      userId: userId,
      amount: CoinRewards.referralInvitee,
      reason: 'تسجيل عبر رمز إحالة',
      type: CoinTransactionType.reward);

  /// Returns true if daily login reward was granted (once per calendar day).
  Future<bool> tryDailyLoginReward(String userId) async {
    if (!mutationsEnabled) return false;
    final prefs = await SharedPreferences.getInstance();
    final key = 'daily_login_$userId';
    final today = DateTime.now();
    final lastStr = prefs.getString(key);
    if (lastStr != null) {
      final last = DateTime.parse(lastStr);
      if (last.year == today.year &&
          last.month == today.month &&
          last.day == today.day) {
        return false; // already rewarded today
      }
    }
    final ok = await _addCoins(
      userId: userId,
      amount: CoinRewards.dailyLogin,
      reason: 'مكافأة تسجيل الدخول اليومي',
      type: CoinTransactionType.reward,
    );
    if (ok) {
      await prefs.setString(key, today.toIso8601String());
    }
    return ok;
  }

  /// Awards daily spin-wheel coins (once per calendar day).
  /// The UI picks the winning segment; we just record and award here.
  Future<SpinWheelResult> spinDailyWheel(
      String userId, int coinsToAward) async {
    if (!mutationsEnabled) return const SpinWheelResult();
    final prefs = await SharedPreferences.getInstance();
    final key = 'daily_spin_$userId';
    final today = DateTime.now();
    final lastStr = prefs.getString(key);
    if (lastStr != null) {
      final last = DateTime.parse(lastStr);
      if (last.year == today.year &&
          last.month == today.month &&
          last.day == today.day) {
        return const SpinWheelResult(alreadySpunToday: true);
      }
    }

    final ok = await _addCoins(
      userId: userId,
      amount: coinsToAward,
      reason: 'عجلة الحظ اليومية',
      type: CoinTransactionType.reward,
    );

    if (ok) {
      await prefs.setString(key, today.toIso8601String());
      return SpinWheelResult(success: true, coinsWon: coinsToAward);
    }
    return const SpinWheelResult();
  }

  /// يستلم مكافأة محطة من خريطة الكنز مرة واحدة فقط لكل محطة.
  /// التتبع في users/{uid}.treasureMap.claimedStations داخل transaction،
  /// فلا يتكرر الاستلام حتى مع اللمس المزدوج أو جهازين.
  Future<bool> claimTreasureStation(
      String userId, String stationId, int coinsToAward) async {
    if (!mutationsEnabled) return false;
    try {
      var granted = false;
      var alreadyClaimed = false;
      await _firestore.runTransaction((txn) async {
        final userRef = _firestore.collection('users').doc(userId);
        final snap = await txn.get(userRef);
        final data = snap.data() ?? {};
        final treasure =
            Map<String, dynamic>.from(data['treasureMap'] as Map? ?? {});
        final claimed = List<String>.from(
            treasure['claimedStations'] as List? ?? const []);
        if (claimed.contains(stationId)) {
          // مستلمة خادمياً أصلاً: نجاح دون منح مزدوج، حتى لا تُرجع
          // الواجهة المتفائلة حالة صحيحة.
          alreadyClaimed = true;
          return;
        }
        claimed.add(stationId);
        final current = (data['coins'] as num?)?.toInt() ?? 0;
        txn.update(userRef, {
          'coins': current + coinsToAward,
          'treasureMap': {'claimedStations': claimed},
        });
        final txRef = _firestore.collection('coin_transactions').doc();
        txn.set(
            txRef,
            CoinTransaction(
              transactionId: txRef.id,
              userId: userId,
              type: CoinTransactionType.reward,
              amount: coinsToAward,
              reason: 'خريطة الكنز: $stationId',
              createdAt: DateTime.now(),
            ).toFirestore());
        final notificationRef = userRef.collection('notifications').doc();
        txn.set(notificationRef, {
          'type': 'coin_received',
          'message': '+$coinsToAward كوين - خريطة الكنز',
          'amount': coinsToAward,
          'reason': 'خريطة الكنز: $stationId',
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
        granted = true;
      }).timeout(const Duration(seconds: 10));
      if (granted) {
        _coins += coinsToAward;
        notifyListeners();
      }
      return granted || alreadyClaimed;
    } on TimeoutException {
      // على الويب قد تُطبَّق كتابة المعاملة دون أن يكتمل مستقبلها؛
      // نتحقق من المستند نفسه بدل تعليق الواجهة.
      try {
        final snap = await _firestore
            .collection('users')
            .doc(userId)
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 5));
        final data = snap.data() ?? {};
        final treasure =
            Map<String, dynamic>.from(data['treasureMap'] as Map? ?? {});
        final claimed = List<String>.from(
            treasure['claimedStations'] as List? ?? const []);
        if (claimed.contains(stationId)) {
          _coins = (data['coins'] as num?)?.toInt() ?? _coins;
          notifyListeners();
          return true;
        }
      } catch (e) {
        debugPrint('[CoinService] claim verify error: $e');
      }
      return false;
    } catch (e) {
      debugPrint('[CoinService] claimTreasureStation error: $e');
      return false;
    }
  }

  Future<WeeklyStayPlanState> getWeeklyStayPlanState(String userId) async {
    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      final data = doc.data() ?? {};
      final weeklyPlan =
          Map<String, dynamic>.from(data['weeklyStayPlan'] as Map? ?? {});
      final completedDayKeys = List<String>.from(
          weeklyPlan['completedDayKeys'] as List? ?? const []);
      final todayKey = _dayKey(DateTime.now());

      return WeeklyStayPlanState(
        completedDays: completedDayKeys.length.clamp(0, 7),
        claimedToday: completedDayKeys.contains(todayKey),
        completionBonusAwarded:
            weeklyPlan['completionBonusAwarded'] as bool? ?? false,
      );
    } catch (e) {
      debugPrint('[CoinService] getWeeklyStayPlanState error: $e');
      return const WeeklyStayPlanState(
        completedDays: 0,
        claimedToday: false,
        completionBonusAwarded: false,
      );
    }
  }

  Future<WeeklyStayClaimResult> claimWeeklyStayReward(String userId) async {
    if (!mutationsEnabled) return const WeeklyStayClaimResult();
    try {
      final todayKey = _dayKey(DateTime.now());
      int awardedCoins = 0;
      bool bonusGranted = false;

      await _firestore.runTransaction((txn) async {
        final userRef = _firestore.collection('users').doc(userId);
        final snap = await txn.get(userRef);
        final data = snap.data() ?? {};
        final currentCoins = (data['coins'] as num?)?.toInt() ?? 0;
        final weeklyPlan =
            Map<String, dynamic>.from(data['weeklyStayPlan'] as Map? ?? {});
        final completedDayKeys = List<String>.from(
          weeklyPlan['completedDayKeys'] as List? ?? const [],
        );

        if (completedDayKeys.contains(todayKey)) {
          throw StateError('ALREADY_CLAIMED_TODAY');
        }
        if (completedDayKeys.length >= 7) {
          throw StateError('PLAN_ALREADY_COMPLETED');
        }

        final updatedDayKeys = [...completedDayKeys, todayKey];
        awardedCoins = CoinRewards.weeklyStayDaily;
        if (updatedDayKeys.length == 7 &&
            !(weeklyPlan['completionBonusAwarded'] as bool? ?? false)) {
          awardedCoins += CoinRewards.weeklyStayFinalBonus;
          bonusGranted = true;
        }

        txn.update(userRef, {
          'coins': currentCoins + awardedCoins,
          'weeklyStayPlan': {
            'completedDayKeys': updatedDayKeys,
            'lastClaimDayKey': todayKey,
            'completionBonusAwarded': bonusGranted ||
                (weeklyPlan['completionBonusAwarded'] as bool? ?? false),
            'updatedAt': FieldValue.serverTimestamp(),
          },
        });

        final reason = bonusGranted
            ? 'إكمال خطة 7 أيام + مكافأة 1000 كوين'
            : 'مكافأة البقاء 5 دقائق - اليوم ${updatedDayKeys.length}';

        final txRef = _firestore.collection('coin_transactions').doc();
        txn.set(
          txRef,
          CoinTransaction(
            transactionId: txRef.id,
            userId: userId,
            type: CoinTransactionType.reward,
            amount: awardedCoins,
            reason: reason,
            createdAt: DateTime.now(),
          ).toFirestore(),
        );

        final notificationRef = userRef.collection('notifications').doc();
        txn.set(notificationRef, {
          'type': 'coin_received',
          'message': '+$awardedCoins كوين - $reason',
          'amount': awardedCoins,
          'reason': reason,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      });

      _coins += awardedCoins;
      notifyListeners();
      return WeeklyStayClaimResult(
        success: true,
        awardedCoins: awardedCoins,
        bonusGranted: bonusGranted,
      );
    } catch (e) {
      if (e is StateError && e.message == 'ALREADY_CLAIMED_TODAY') {
        return const WeeklyStayClaimResult(alreadyClaimedToday: true);
      }
      if (e is StateError && e.message == 'PLAN_ALREADY_COMPLETED') {
        return const WeeklyStayClaimResult(alreadyCompleted: true);
      }
      debugPrint('[CoinService] claimWeeklyStayReward error: $e');
      return const WeeklyStayClaimResult();
    }
  }

  // ─────────────────────────── SPEND COINS ───────────────────────────────

  Future<bool> spendBoostPost(String userId, String postId) => _spendCoins(
      userId: userId,
      amount: CoinRewards.boostPost,
      reason: 'تمييز المنشور',
      postId: postId);

  Future<bool> spendHighlightPost(String userId, String postId) => _spendCoins(
      userId: userId,
      amount: CoinRewards.highlightPost,
      reason: 'إبراز المنشور',
      postId: postId);

  Future<bool> spendPremiumListing(String userId, String postId) => _spendCoins(
      userId: userId,
      amount: CoinRewards.premiumListing,
      reason: 'قائمة مميزة',
      postId: postId);

  Future<BoostResult> boostProductPost({
    required String userId,
    required String productId,
    Duration duration = const Duration(hours: 24),
  }) {
    return _boostPost(
      userId: userId,
      postId: productId,
      collection: 'products',
      ownerField: 'sellerId',
      reason: 'تمييز المنتج لمدة 24 ساعة',
      duration: duration,
    );
  }

  Future<BoostResult> boostServicePost({
    required String userId,
    required String serviceId,
    Duration duration = const Duration(hours: 24),
  }) {
    return _boostPost(
      userId: userId,
      postId: serviceId,
      collection: 'services',
      ownerField: 'ownerId',
      reason: 'تمييز الخدمة لمدة 24 ساعة',
      duration: duration,
    );
  }

  // ─────────────────────────── BUY COINS ─────────────────────────────────

  /// Called after successful in-app purchase confirmation.
  Future<bool> purchaseCoins(String userId, CoinPackage package) => _addCoins(
        userId: userId,
        amount: package.totalCoins,
        reason: 'شراء ${package.label}',
        type: CoinTransactionType.purchase,
      );

  // ─────────────────────────── REFERRAL SYSTEM ───────────────────────────

  /// Generates a short 6-character referral code for a user.
  static String generateReferralCode(String userId) {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rand = Random(userId.hashCode);
    return List.generate(6, (_) => chars[rand.nextInt(chars.length)]).join();
  }

  /// Ensures the user has a referralCode stored in Firestore;
  /// if they signed up with someone's code, award both parties.
  Future<ReferralInitResult> initReferral({
    required String userId,
    String? referredByCode,
  }) async {
    if (!mutationsEnabled) return const ReferralInitResult();
    final userRef = _firestore.collection('users').doc(userId);
    final doc = await userRef.get();
    final data = doc.data() ?? {};

    // Assign a code if the user doesn't already have one
    if (data['referralCode'] == null) {
      final code = generateReferralCode(userId);
      await userRef.update({'referralCode': code});
    }

    if (referredByCode == null || referredByCode.isEmpty) {
      return const ReferralInitResult();
    }

    if (data['referredBy'] != null) {
      return const ReferralInitResult();
    }

    // Handle referral reward (only once)
    final inviterQuery = await _firestore
        .collection('users')
        .where('referralCode', isEqualTo: referredByCode)
        .limit(1)
        .get();

    if (inviterQuery.docs.isEmpty) {
      return const ReferralInitResult(invalidCode: true);
    }

    final inviterId = inviterQuery.docs.first.id;
    if (inviterId == userId) {
      return const ReferralInitResult(invalidCode: true);
    }

    // Record who referred this user
    await userRef.update({'referredBy': inviterId});
    // Award both
    await awardReferralInvitee(userId);
    await awardReferralInviter(inviterId, userId);

    return const ReferralInitResult(referralApplied: true);
  }

  // ─────────────────────────── HISTORY ───────────────────────────────────

  Stream<List<CoinTransaction>> transactionsStream(String userId) {
    return _firestore
        .collection('coin_transactions')
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) => snap.docs.map(CoinTransaction.fromFirestore).toList());
  }

  // ─────────────────────────── PRIVATE ───────────────────────────────────

  Future<bool> _addCoins({
    required String userId,
    required int amount,
    required String reason,
    required CoinTransactionType type,
    String? postId,
  }) async {
    if (!mutationsEnabled) return false;
    try {
      await _firestore.runTransaction((txn) async {
        final userRef = _firestore.collection('users').doc(userId);
        final snap = await txn.get(userRef);
        final current = (snap.data()?['coins'] as num?)?.toInt() ?? 0;
        txn.update(userRef, {'coins': current + amount});

        final txRef = _firestore.collection('coin_transactions').doc();
        txn.set(
            txRef,
            CoinTransaction(
              transactionId: txRef.id,
              userId: userId,
              type: type,
              amount: amount,
              reason: reason,
              postId: postId,
              createdAt: DateTime.now(),
            ).toFirestore());

        final notificationRef = userRef.collection('notifications').doc();
        txn.set(notificationRef, {
          'type': 'coin_received',
          'message': '+$amount كوين - $reason',
          'amount': amount,
          'reason': reason,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      });
      _coins += amount;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('[CoinService] _addCoins error: $e');
      return false;
    }
  }

  Future<bool> _spendCoins({
    required String userId,
    required int amount,
    required String reason,
    String? postId,
  }) async {
    if (!mutationsEnabled) return false;
    if (_coins < amount) return false; // not enough coins
    try {
      await _firestore.runTransaction((txn) async {
        final userRef = _firestore.collection('users').doc(userId);
        final snap = await txn.get(userRef);
        final current = (snap.data()?['coins'] as num?)?.toInt() ?? 0;
        if (current < amount) throw Exception('رصيد غير كافٍ');
        txn.update(userRef, {'coins': current - amount});

        final txRef = _firestore.collection('coin_transactions').doc();
        txn.set(
            txRef,
            CoinTransaction(
              transactionId: txRef.id,
              userId: userId,
              type: CoinTransactionType.spend,
              amount: -amount,
              reason: reason,
              postId: postId,
              createdAt: DateTime.now(),
            ).toFirestore());
      });
      _coins -= amount;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('[CoinService] _spendCoins error: $e');
      return false;
    }
  }

  Future<BoostResult> _boostPost({
    required String userId,
    required String postId,
    required String collection,
    required String ownerField,
    required String reason,
    required Duration duration,
  }) async {
    if (!mutationsEnabled) return const BoostResult();
    try {
      final now = DateTime.now();
      final until = now.add(duration);

      await _firestore.runTransaction((txn) async {
        final userRef = _firestore.collection('users').doc(userId);
        final userSnap = await txn.get(userRef);
        final userData = userSnap.data() ?? {};
        final currentCoins = (userSnap.data()?['coins'] as num?)?.toInt() ?? 0;
        if (currentCoins < CoinRewards.boostPost) {
          throw StateError('INSUFFICIENT_COINS');
        }

        final nowDayKey =
            '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
        final lastBoostDay = userData['dailyBoostDayKey'] as String?;
        final currentDailyBoostCount =
            (userData['dailyBoostCount'] as num?)?.toInt() ?? 0;
        final isSameDay = lastBoostDay == nowDayKey;
        if (isSameDay && currentDailyBoostCount >= 3) {
          throw StateError('DAILY_LIMIT_REACHED');
        }
        final newDailyCount = isSameDay ? currentDailyBoostCount + 1 : 1;

        final postRef = _firestore.collection(collection).doc(postId);
        final postSnap = await txn.get(postRef);
        if (!postSnap.exists) {
          throw StateError('POST_NOT_FOUND');
        }

        final postData = postSnap.data() ?? {};
        final ownerId = postData[ownerField] as String?;
        if (ownerId == null || ownerId != userId) {
          throw StateError('NOT_OWNER');
        }

        final boostUntilRaw = postData['boostUntil'];
        DateTime? boostUntil;
        if (boostUntilRaw is Timestamp) {
          boostUntil = boostUntilRaw.toDate();
        } else if (boostUntilRaw is String && boostUntilRaw.isNotEmpty) {
          boostUntil = DateTime.tryParse(boostUntilRaw);
        }
        if (boostUntil != null && boostUntil.isAfter(now)) {
          throw StateError('ALREADY_BOOSTED');
        }

        txn.update(userRef, {
          'coins': currentCoins - CoinRewards.boostPost,
          'dailyBoostDayKey': nowDayKey,
          'dailyBoostCount': newDailyCount,
        });
        txn.update(postRef, {
          'isBoosted': true,
          'boostUntil': Timestamp.fromDate(until),
        });

        final txRef = _firestore.collection('coin_transactions').doc();
        txn.set(
          txRef,
          CoinTransaction(
            transactionId: txRef.id,
            userId: userId,
            type: CoinTransactionType.spend,
            amount: -CoinRewards.boostPost,
            reason: reason,
            postId: postId,
            createdAt: now,
          ).toFirestore(),
        );
      });

      _coins = _coins - CoinRewards.boostPost;
      if (_coins < 0) _coins = 0;
      notifyListeners();
      return const BoostResult(success: true);
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('INSUFFICIENT_COINS')) {
        return const BoostResult(insufficientCoins: true);
      }
      if (msg.contains('NOT_OWNER')) {
        return const BoostResult(notOwner: true);
      }
      if (msg.contains('ALREADY_BOOSTED')) {
        return const BoostResult(alreadyBoosted: true);
      }
      if (msg.contains('DAILY_LIMIT_REACHED')) {
        return const BoostResult(dailyLimitReached: true);
      }
      debugPrint('[CoinService] _boostPost error: $e');
      return const BoostResult();
    }
  }

  String _dayKey(DateTime value) {
    return '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
  }
}
