import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'dart:async';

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

/// Result of the server-observed five-minute rewards session.
class WeeklyPresenceState {
  final String dayKey;
  final int seconds;
  const WeeklyPresenceState(this.dayKey, this.seconds);
}

/// Baghdad calendar aligns all daily rewards across devices.
String coinDayKey(DateTime value) {
  final local = value.toUtc().add(const Duration(hours: 3));
  return '${local.year.toString().padLeft(4, '0')}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
}

/// The client never submits an amount, balance or recipient UID. The callable
/// takes the Firebase identity from its authenticated context.
Future<Map<String, dynamic>> callCoinOperation(
  String userId,
  String action, [
  Map<String, dynamic> parameters = const {},
]) async {
  final auth = FirebaseAuth.instance.currentUser;
  if (auth == null || auth.isAnonymous || auth.uid != userId) return {};
  final result = await FirebaseFunctions.instance
      .httpsCallable('coinOperation')
      .call(<String, dynamic>{'action': action, ...parameters});
  final data = result.data;
  if (data is! Map || FirebaseAuth.instance.currentUser?.uid != userId)
    return {};
  return Map<String, dynamic>.from(data);
}

class CoinService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _walletSub;
  String? _owner;
  int _revision = 0;
  int _coins = 0;
  bool _isLoading = false;

  int get coins => _coins;
  bool get isLoading => _isLoading;

  bool _sameUser(String userId) {
    final auth = FirebaseAuth.instance.currentUser;
    return auth != null && !auth.isAnonymous && auth.uid == userId;
  }

  /// Listen to the authoritative wallet so background listing rewards and
  /// changes from another device are visible without locally earning coins.
  Future<void> loadUserCoins(String userId) async {
    if (!_sameUser(userId)) {
      resetCoins();
      return;
    }
    final revision = ++_revision;
    _owner = userId;
    _coins = 0;
    _isLoading = true;
    final old = _walletSub;
    _walletSub = null;
    await old?.cancel();
    if (revision != _revision || !_sameUser(userId)) return;
    notifyListeners();
    void update(DocumentSnapshot<Map<String, dynamic>> doc) {
      if (revision != _revision || !_sameUser(userId)) return;
      _coins = (doc.data()?['coins'] as num?)?.toInt() ?? 0;
      _isLoading = false;
      notifyListeners();
    }

    final wallet = _firestore.collection('users').doc(userId);
    _walletSub = wallet.snapshots().listen(update, onError: (Object _) {
      if (revision == _revision) {
        _isLoading = false;
        notifyListeners();
      }
    });
    try {
      update(await wallet.get());
    } catch (e) {
      if (revision == _revision) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  void resetCoins() {
    _revision++;
    _owner = null;
    _walletSub?.cancel();
    _walletSub = null;
    _coins = 0;
    _isLoading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _revision++;
    _owner = null;
    _walletSub?.cancel();
    super.dispose();
  }

  Future<Map<String, dynamic>> _call(
    String userId,
    String action, [
    Map<String, dynamic> parameters = const {},
  ]) async {
    try {
      final result = await callCoinOperation(userId, action, parameters);
      if (_owner == userId && _sameUser(userId) && result['balance'] is num) {
        _coins = (result['balance'] as num).toInt();
        notifyListeners();
      }
      return result;
    } catch (e) {
      debugPrint('[CoinService] $action unavailable: $e');
      return {};
    }
  }

  // Posting is rewarded by server onCreate triggers, not the client (not even
  // a client-chosen post ID). Keep old API methods fail-closed for callers.
  Future<bool> awardPostProduct(String userId, String postId) async => false;
  Future<bool> awardPostService(String userId, String postId) async => false;
  // Share completion cannot be verified by WhatsApp; do not credit it.
  Future<bool> awardShareProduct(String userId, String postId) async => false;
  Future<bool> awardReferralInviter(String userId, String inviteeId) async =>
      false;
  Future<bool> awardReferralInvitee(String userId) async => false;

  Future<bool> tryDailyLoginReward(String userId) async =>
      (await _call(userId, 'dailyLogin'))['success'] == true;

  Future<SpinWheelResult> spinDailyWheel(
      String userId, int coinsToAward) async {
    // The old parameter is ignored: only the server chooses the segment.
    final r = await _call(userId, 'spin');
    return SpinWheelResult(
      success: r['success'] == true,
      alreadySpunToday: r['alreadySpunToday'] == true,
      coinsWon: (r['coinsWon'] as num?)?.toInt() ?? 0,
    );
  }

  Future<bool> claimTreasureStation(
          String userId, String stationId, int coinsToAward) async =>
      (await _call(userId, 'station', {'stationId': stationId}))['success'] ==
      true;

  Future<WeeklyPresenceState?> heartbeatWeeklyStay(String userId,
      {required bool active}) async {
    final r = await _call(userId, active ? 'heartbeat' : 'pauseStay');
    if (r['success'] != true ||
        r['dayKey'] is! String ||
        r['seconds'] is! num) {
      return null;
    }
    return WeeklyPresenceState(
        r['dayKey'] as String, (r['seconds'] as num).toInt().clamp(0, 300));
  }

  Future<WeeklyStayPlanState> getWeeklyStayPlanState(String userId) async {
    try {
      if (!_sameUser(userId)) throw StateError('Not signed in');
      final doc = await _firestore.collection('users').doc(userId).get();
      final weekly = Map<String, dynamic>.from(
          doc.data()?['weeklyStayPlan'] as Map? ?? {});
      final days = (weekly['completedDayKeys'] as List? ?? const [])
          .whereType<String>()
          .toSet();
      return WeeklyStayPlanState(
        completedDays: days.length.clamp(0, 7),
        claimedToday: days.contains(coinDayKey(DateTime.now())),
        completionBonusAwarded: weekly['completionBonusAwarded'] == true,
      );
    } catch (_) {
      return const WeeklyStayPlanState(
          completedDays: 0, claimedToday: false, completionBonusAwarded: false);
    }
  }

  Future<WeeklyStayClaimResult> claimWeeklyStayReward(String userId) async {
    final r = await _call(userId, 'weeklyClaim');
    return WeeklyStayClaimResult(
      success: r['success'] == true,
      alreadyClaimedToday: r['alreadyClaimedToday'] == true,
      alreadyCompleted: r['alreadyCompleted'] == true,
      awardedCoins: (r['awardedCoins'] as num?)?.toInt() ?? 0,
      bonusGranted: r['bonusGranted'] == true,
    );
  }

  Future<BoostResult> _boostPost(
      String userId, String kind, String postId) async {
    final r = await _call(userId, 'boost', {'kind': kind, 'postId': postId});
    return BoostResult(
      success: r['success'] == true,
      insufficientCoins: r['insufficientCoins'] == true,
      notOwner: r['notOwner'] == true,
      alreadyBoosted: r['alreadyBoosted'] == true,
      dailyLimitReached: r['dailyLimitReached'] == true,
    );
  }

  Future<BoostResult> boostProductPost({
    required String userId,
    required String productId,
    Duration duration = const Duration(hours: 24),
  }) =>
      _boostPost(userId, 'product', productId);

  Future<BoostResult> boostServicePost({
    required String userId,
    required String serviceId,
    Duration duration = const Duration(hours: 24),
  }) =>
      _boostPost(userId, 'service', serviceId);

  Future<bool> spendBoostPost(String userId, String postId) async =>
      (await _boostPost(userId, 'product', postId)).success;
  // No implemented highlight/premium benefit exists; never charge for them.
  Future<bool> spendHighlightPost(String userId, String postId) async => false;
  Future<bool> spendPremiumListing(String userId, String postId) async => false;
  // Purchasing remains unavailable until independently verified payment.
  Future<bool> purchaseCoins(String userId, CoinPackage package) async => false;

  Future<ReferralInitResult> initReferral({
    required String userId,
    String? referredByCode,
  }) async {
    final r = await _call(userId, 'referral',
        {'code': (referredByCode ?? '').trim().toUpperCase()});
    return ReferralInitResult(
      referralApplied: r['referralApplied'] == true,
      invalidCode: r['invalidCode'] == true,
    );
  }

  Stream<List<CoinTransaction>> transactionsStream(String userId) => _firestore
      .collection('coin_transactions')
      .where('userId', isEqualTo: userId)
      .orderBy('createdAt', descending: true)
      .limit(50)
      .snapshots()
      .map((snap) => snap.docs.map(CoinTransaction.fromFirestore).toList());
}
