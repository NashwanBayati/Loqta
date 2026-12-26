import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'coin_service.dart';
import '../models/product.dart';
import '../../features/chat/services/chat_service.dart';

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

class _ProductCleanupCandidate {
  const _ProductCleanupCandidate({required this.doc, required this.product});

  final QueryDocumentSnapshot<Map<String, dynamic>> doc;
  final Product product;
}

/// Service for managing product lifecycle and cleanup
/// - Finds products expiring in 7 days
/// - Deletes expired products (6+ months old)
/// - Allows users to extend product lifetime
class ProductCleanupService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  List<Product> _expiringProducts = [];
  bool _isLoading = false;

  // Getters
  List<Product> get expiringProducts => _expiringProducts;
  bool get isLoading => _isLoading;

  // ============== CHECK FOR EXPIRING PRODUCTS ==============

  /// Find products that will expire in the next 7 days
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
          .where('sellerId', isEqualTo: trimmedSellerId).where('interactionVersion',isEqualTo:2).limit(50)
          .get();

      _expiringProducts = snapshot.docs
          .map((doc) => Product.fromJson(doc.data()))
          .where((product) {
        final expiresAt = product.expiresAt;
        if (expiresAt == null) return false;
        return expiresAt.isAfter(now) &&
            (expiresAt.isBefore(sevenDaysFromNow) ||
                expiresAt.isAtSameMomentAs(sevenDaysFromNow));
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

  // ============== CLEANUP EXPIRED PRODUCTS ==============

  /// Delete products that have expired (past expiresAt date)
  /// This deletes both Firestore documents AND Storage images
  Future<int> cleanupExpiredProducts() async {
    try {
      final now = DateTime.now();
      print(
          '[CLEANUP] Starting cleanup for expired products before: ${now.toIso8601String()}');

      // Find all expired products and filter in memory so old string dates
      // and new Timestamp dates are handled consistently.
      final snapshot = await _firestore.collection('products').where('interactionVersion',isEqualTo:2).where('expiresAt',isLessThan:Timestamp.fromDate(now)).limit(50).get();

      final expiredProducts = snapshot.docs
          .map((doc) => _ProductCleanupCandidate(
              doc: doc, product: Product.fromJson(doc.data())))
          .where((candidate) {
        final expiresAt = candidate.product.expiresAt;
        return expiresAt != null && !expiresAt.isAfter(now);
      }).toList();

      int deletedCount = 0;

      for (final candidate in expiredProducts) {
        try {
          final product = candidate.product;
          final doc = candidate.doc;

          // Delete Firestore document first so the post disappears even if
          // storage cleanup hits an issue.
          await doc.reference.delete();

          // Delete product images from Storage.
          await _deleteProductImages(product);

          // Keep chats for a 7-day grace period, then remove them server-side.

          deletedCount++;
          print(
              '[CLEANUP] Deleted expired product: ${product.name} (ID: ${product.id})');
        } catch (e) {
          debugPrint(
              '[CLEANUP] Error deleting product ${candidate.doc.id}: $e');
        }
      }

      print('[CLEANUP] Cleanup complete. Deleted $deletedCount products');
      return deletedCount;
    } catch (e) {
      debugPrint('[CLEANUP] Error during cleanup: $e');
      return 0;
    }
  }

  /// Delete all images for a product from Firebase Storage
  Future<void> _deleteProductImages(Product product) async {
    try {
      if (product.sellerId == null) return;

      // Delete all images in the product folder
      final productFolder = 'products/${product.sellerId}/${product.id}';
      final ref = _storage.ref(productFolder);

      // List all files in the folder
      final listResult = await ref.listAll();

      // Delete each file
      for (var fileRef in listResult.items) {
        try {
          await fileRef.delete();
          print('[CLEANUP] Deleted image: ${fileRef.fullPath}');
        } catch (e) {
          debugPrint('[CLEANUP] Error deleting image ${fileRef.fullPath}: $e');
        }
      }
    } catch (e) {
      debugPrint(
          '[CLEANUP] Error deleting images for product ${product.id}: $e');
    }
  }

  // ============== EXTEND PRODUCT LIFETIME ==============

  /// Extend product lifetime with coin cost.
  /// User can call this when notified about expiring product
  Future<ProductExtensionResult> extendProductLifetime({
    required String productId,
    required String sellerId,
    required int extensionDays,
    required int coinCost,
  }) async {
    if (!CoinService.mutationsEnabled) return const ProductExtensionResult();
    try {
      final userRef = _firestore.collection('users').doc(sellerId);
      final productRef = _firestore.collection('products').doc(productId);

      await _firestore.runTransaction((txn) async {
        final userSnap = await txn.get(userRef);
        final productSnap = await txn.get(productRef);

        if (!productSnap.exists) {
          throw Exception('المنتج غير موجود');
        }

        final product = Product.fromJson(productSnap.data()!);
        if (product.sellerId == null || product.sellerId != sellerId) {
          throw StateError('NOT_OWNER');
        }
        if (product.expiresAt == null) {
          throw Exception('تاريخ انتهاء المنتج غير محدد');
        }

        final currentCoins = (userSnap.data()?['coins'] as num?)?.toInt() ?? 0;
        if (currentCoins < coinCost) {
          throw StateError('INSUFFICIENT_COINS');
        }

        final now = DateTime.now();
        final baseExpiry =
            product.expiresAt!.isAfter(now) ? product.expiresAt! : now;
        final newExpiryDate = baseExpiry.add(Duration(days: extensionDays));

        txn.update(productRef, {
          'expiresAt': Timestamp.fromDate(newExpiryDate),
        });
        txn.update(userRef, {
          'coins': currentCoins - coinCost,
        });

        final txRef = _firestore.collection('coin_transactions').doc();
        txn.set(txRef, {
          'transactionId': txRef.id,
          'userId': sellerId,
          'type': 'spend',
          'amount': -coinCost,
          'reason': 'تمديد المنتج $extensionDays يوم',
          'postId': productId,
          'createdAt': Timestamp.fromDate(now),
        });
      });

      await checkExpiringProducts(sellerId);
      return const ProductExtensionResult(success: true);
    } catch (e) {
      if (e is StateError && e.message == 'INSUFFICIENT_COINS') {
        return const ProductExtensionResult(insufficientCoins: true);
      }
      if (e is StateError && e.message == 'NOT_OWNER') {
        return const ProductExtensionResult(unauthorized: true);
      }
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
    if (product.expiresAt == null) return false;

    return DateTime.now().isAfter(product.expiresAt!);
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
