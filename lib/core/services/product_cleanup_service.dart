import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/product.dart';
import 'coin_service.dart';

class ProductExtensionResult {
  final bool success;
  final bool insufficientCoins;
  final bool unauthorized;

  const ProductExtensionResult({
    this.success = false,
    this.insufficientCoins = false,
    this.unauthorized = false,
  });
}

/// Manages listing expiry without deleting listing records or photos.
class ProductCleanupService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  List<Product> _expiringProducts = [];
  bool _isLoading = false;

  // Getters
  List<Product> get expiringProducts => _expiringProducts;
  bool get isLoading => _isLoading;

  // ============== CHECK FOR EXPIRING PRODUCTS ==============

  /// Find expired products and those expiring within the next 7 days.
  /// Call this daily to notify sellers
  Future<List<Product>> checkExpiringProducts(String sellerId) async {
    final trimmedSellerId = sellerId.trim();
    if (trimmedSellerId.isEmpty) {
      _expiringProducts = [];
      _isLoading = false;
      notifyListeners();
      return [];
    }

    _isLoading = true;
    _expiringProducts = [];
    notifyListeners();

    try {
      final now = DateTime.now();
      final sevenDaysFromNow = now.add(Duration(days: 7));

      print(
          '[CLEANUP] Checking for products expiring before: ${sevenDaysFromNow.toIso8601String()}');

      // Query by seller first, then filter by expiry window in memory.
      final snapshot = await _firestore
          .collection('products')
          .where('sellerId', isEqualTo: trimmedSellerId)
          .get();

      _expiringProducts = snapshot.docs
          .map((doc) => Product.fromJson({...doc.data(), 'id': doc.id}))
          .where((product) {
        final expiresAt = product.expiresAt;
        if (expiresAt == null) return false;
        return !expiresAt.isAfter(sevenDaysFromNow);
      }).toList()
        ..sort((a, b) => a.expiresAt!.compareTo(b.expiresAt!));

      print('[CLEANUP] Found ${_expiringProducts.length} expiring products');

      return _expiringProducts;
    } catch (e) {
      debugPrint('[CLEANUP] Error checking expiring products: $e');
      _expiringProducts = [];
      return [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Expiry is a display state, not deletion. There is deliberately no
  // client cleanup operation: sellers may renew their stored listings.

  // ============== EXTEND PRODUCT LIFETIME ==============

  /// Extend product lifetime with coin cost.
  /// User can call this when notified about expiring product
  Future<ProductExtensionResult> extendProductLifetime({
    required String productId,
    required String sellerId,
    required int extensionDays,
    required int coinCost,
  }) async {
    try {
      // The server fixes prices at 7 days / 30 coins and 30 days / 100 coins.
      final result = await callCoinOperation(sellerId, 'renew', {
        'postId': productId,
        'days': extensionDays,
      });
      if (result['success'] == true) {
        await checkExpiringProducts(sellerId);
      }
      return ProductExtensionResult(
        success: result['success'] == true,
        insufficientCoins: result['insufficientCoins'] == true,
        unauthorized: result['notOwner'] == true,
      );
    } catch (e) {
      debugPrint('[CLEANUP] Error extending product lifetime: $e');
      return const ProductExtensionResult();
    }
  }

  /// Get days remaining until product expires
  int getDaysUntilExpiry(Product product) {
    if (product.expiresAt == null) return -1;

    final now = DateTime.now();
    final difference = product.expiresAt!.difference(now);

    return difference.inDays;
  }

  /// Check if product has expired
  bool isProductExpired(Product product) {
    return product.isExpiredAt(DateTime.now());
  }

  /// Check if product will expire soon (within 7 days)
  bool isProductExpiringSoon(Product product) {
    if (product.expiresAt == null) return false;

    final now = DateTime.now();
    final sevenDaysFromNow = now.add(Duration(days: 7));

    return product.expiresAt!.isBefore(sevenDaysFromNow) &&
        product.expiresAt!.isAfter(now);
  }
}
