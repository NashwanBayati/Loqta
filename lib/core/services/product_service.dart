import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import '../models/product.dart';
import 'discover_ranking_service.dart';
import 'post_engagement_service.dart';
import 'image_compression_service.dart';
import '../../features/chat/services/chat_service.dart';

class ProductService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  List<Product> _products = [];
  List<Product> _sellerProducts = [];
  bool _isLoading = false;
  String? _errorMessage;

  // Getters
  List<Product> get products => _products;
  List<Product> get sellerProducts => _sellerProducts;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  // ============== PUBLIC METHODS ==============

  /// Upload product to Firestore with image to Firebase Storage
  Future<bool> uploadProduct({
    required String name,
    required String description,
    required double price,
    required String imageUrl, // Local file path (main image)
    required List<String> images, // Local file paths (all images)
    required String category,
    required String sellerId,
    required String sellerName,
    required String sellerAvatar,
    String? brand,
    String? city,
    String? locationSource,
    double? locationLat,
    double? locationLng,
    List<String>? sizes,
    List<String>? colors,
    String currency = 'USD',
    String condition = 'used',
    Map<String, dynamic>? attributes,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      // Validate inputs
      if (name.isEmpty || description.isEmpty) {
        throw Exception('اسم والوصف مطلوب');
      }
      if (price <= 0) {
        throw Exception('السعر يجب أن يكون أكثر من صفر');
      }

      // Generate product ID
      final productId = _firestore.collection('products').doc().id;

      // --- Upload all images to Firebase Storage and get download URLs ---
      List<String> uploadedImageUrls = [];
      String discoverThumbUrl = '';
      if (images.isNotEmpty && sellerId.isNotEmpty) {
        for (int i = 0; i < images.length; i++) {
          final localPath = images[i];
          if (localPath.startsWith('http')) {
            // Already a remote URL (e.g. editing), keep it as is.
            uploadedImageUrls.add(localPath);
            if (i == 0 && discoverThumbUrl.isEmpty) {
              discoverThumbUrl = localPath;
            }
          } else if (localPath.isNotEmpty) {
            final fileName = 'product_${productId}_$i.jpg';
            final downloadUrl = await _uploadImageToStorage(
              localPath: localPath,
              storagePath: 'products/$sellerId/$productId/$fileName',
              tempTag: 'product_${productId}_$i',
            );
            uploadedImageUrls.add(downloadUrl);

            if (i == 0) {
              discoverThumbUrl = await _uploadDiscoverThumbnailToStorage(
                localPath: localPath,
                storagePath:
                    'products/$sellerId/$productId/product_${productId}_thumb.jpg',
                tempTag: 'product_${productId}_thumb',
              );
            }
          }
        }
      }

      // Fallback: if no images uploaded, try to upload main imageUrl
      if (uploadedImageUrls.isEmpty &&
          imageUrl.isNotEmpty &&
          !imageUrl.startsWith('http')) {
        try {
          final mainUrl = await _uploadImageToStorage(
            localPath: imageUrl,
            storagePath:
                'products/$sellerId/$productId/product_${productId}_main.jpg',
            tempTag: 'product_${productId}_main',
          );
          uploadedImageUrls.add(mainUrl);
          discoverThumbUrl = await _uploadDiscoverThumbnailToStorage(
            localPath: imageUrl,
            storagePath:
                'products/$sellerId/$productId/product_${productId}_thumb.jpg',
            tempTag: 'product_${productId}_thumb',
          );
        } catch (e) {
          debugPrint('[STORAGE] Main image upload failed: $e');
        }
      }

      final mergedAttributes =
          Map<String, dynamic>.from(attributes ?? const {});
      if (discoverThumbUrl.isNotEmpty) {
        mergedAttributes['discoverThumbUrl'] = discoverThumbUrl;
      }

      // Set timestamps: createdAt = now, expiresAt = 6 months later
      final now = DateTime.now();
      final expiresAt = now.add(const Duration(days: 180));
      final relevanceScore = 50.0;
      final freshnessScore = DiscoverRankingService.freshnessScore(now);
      final qualityScore = DiscoverRankingService.qualityScore(
        imageCount: uploadedImageUrls.length,
        description: description,
        hasCity: (city ?? '').trim().isNotEmpty,
        hasBrandOrName: (brand ?? name).trim().isNotEmpty,
        filledAttributes:
            DiscoverRankingService.countFilledAttributes(attributes),
      );
      final engagementScore = DiscoverRankingService.engagementScore(
        viewCount: 0,
        likeCount: 0,
        savedCount: 0,
      );
      final ratingScore = DiscoverRankingService.ratingScore(
        ratingAvg: 0,
        reviewCount: 0,
      );
      final discoverScore = DiscoverRankingService.discoverScore(
        relevance: relevanceScore,
        freshness: freshnessScore,
        quality: qualityScore,
        engagement: engagementScore,
        rating: ratingScore,
      );

      // Create product object with cloud URLs
      final product = Product(
        categoryId: category,
        id: productId,
        name: name,
        description: description,
        price: price,
        imageUrl: uploadedImageUrls.isNotEmpty ? uploadedImageUrls.first : '',
        images: uploadedImageUrls,
        category: category,
        brand: brand ?? 'Unknown',
        city: city ?? 'Iraq',
        locationSource: locationSource,
        locationLat: locationLat,
        locationLng: locationLng,
        sizes: sizes ?? [],
        colors: colors ?? [],
        rating: 0,
        reviewCount: 0,
        isInStock: true,
        isFavorite: false,
        tags: [],
        sellerId: sellerId,
        sellerName: sellerName,
        sellerAvatar: sellerAvatar,
        createdAt: now,
        expiresAt: expiresAt,
        currency: currency,
        condition: condition,
        attributes: mergedAttributes,
        relevanceScore: relevanceScore,
        freshnessScore: freshnessScore,
        qualityScore: qualityScore,
        engagementScore: engagementScore,
        ratingScore: ratingScore,
        discoverScore: discoverScore,
        isBoosted: false,
        boostUntil: null,
      );

      // Save product to Firestore
      await _firestore
          .collection('products')
          .doc(productId)
          .set(product.toJson()..addAll({
            // A new listing cannot supply its own ranking boost. Discover
            // calculates a display fallback until trusted engagement updates it.
            'relevanceScore': 50, 'freshnessScore': 0, 'qualityScore': 0,
            'engagementScore': 0, 'ratingScore': 0, 'discoverScore': 0,
          }));
      await fetchProducts();

      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      debugPrint('[PRODUCT] Upload error: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Upload image to Firebase Storage with aggressive compression.
  Future<String> _uploadImageToStorage({
    required String localPath,
    required String storagePath,
    required String tempTag,
  }) async {
    try {
      final prepared = await ImageCompressionService.prepareForUpload(
        localPath,
        tempTag: tempTag,
      );

      final ref = _storage.ref(storagePath);
      await ref.putData(
        prepared.bytes,
        SettableMetadata(contentType: prepared.contentType),
      );

      final downloadUrl = await ref.getDownloadURL();
      debugPrint(
        '[STORAGE] Uploaded image ${prepared.originalSizeBytes} -> ${prepared.uploadSizeBytes} bytes',
      );

      return downloadUrl;
    } on FirebaseException catch (e) {
      throw Exception(_mapStorageExceptionToMessage(e));
    } catch (e) {
      throw Exception('خطأ في رفع الصورة: $e');
    }
  }

  Future<String> _uploadDiscoverThumbnailToStorage({
    required String localPath,
    required String storagePath,
    required String tempTag,
  }) async {
    try {
      final prepared =
          await ImageCompressionService.prepareForDiscoverThumbnail(
        localPath,
        tempTag: tempTag,
      );
      final ref = _storage.ref(storagePath);
      await ref.putData(
        prepared.bytes,
        SettableMetadata(contentType: prepared.contentType),
      );
      return await ref.getDownloadURL();
    } on FirebaseException catch (e) {
      throw Exception(_mapStorageExceptionToMessage(e));
    }
  }

  String _mapStorageExceptionToMessage(FirebaseException e) {
    final code = e.code;
    final lowerMessage = (e.message ?? '').toLowerCase();
    final lowerDetails = e.toString().toLowerCase();

    final isBillingDisabled = lowerMessage.contains('billing account') ||
        lowerMessage.contains('state closed') ||
        lowerDetails.contains('billing account') ||
        lowerDetails.contains('httpresult: 402');
    final isUnknownStorageFailure =
        code == 'unknown' || lowerMessage.contains('unknown error');

    if (isBillingDisabled) {
      return 'خطأ في رفع الصورة: تم إيقاف الفوترة (Billing) لمشروع Firebase. فعّل الفوترة ثم أعد المحاولة.';
    }

    if (isUnknownStorageFailure) {
      return 'خطأ في رفع الصورة: تعذّر الرفع إلى Firebase Storage. غالباً السبب هو إيقاف Billing أو إعدادات المشروع. تحقّق من تفعيل Billing ثم أعد المحاولة.';
    }

    return 'خطأ في رفع الصورة: [$code] ${e.message ?? 'unknown error'}';
  }

  /// Fetch all products from Firestore
  Future<void> fetchProducts({String? category, String? searchQuery}) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      Query query = _firestore.collection('products');

      // Filter by category if provided
      if (category != null && category.isNotEmpty) {
        query = query.where('category', isEqualTo: category);
      }

      final snapshot = await query.get();

      _products = snapshot.docs.map((doc) {
        final product = Product.fromJson(doc.data() as Map<String, dynamic>);

        // Browsing is read-only. Derive ranking locally from listing data.
        final relevanceScore = 50.0;
        final freshnessScore = DiscoverRankingService.freshnessScore(
          product.createdAt ?? DateTime.now(),
        );
        final qualityScore = DiscoverRankingService.qualityScore(
          imageCount: product.images.isNotEmpty
              ? product.images.length
              : (product.imageUrl.isNotEmpty ? 1 : 0),
          description: product.description,
          hasCity: product.city.trim().isNotEmpty,
          hasBrandOrName: product.brand.trim().isNotEmpty,
          filledAttributes: DiscoverRankingService.countFilledAttributes(
            product.attributes,
          ),
        );
        final engagementScore = DiscoverRankingService.engagementScore(
          viewCount: product.viewCount,
          likeCount: product.likeCount,
          savedCount: product.savedBy.length,
        );
        final ratingScore = DiscoverRankingService.ratingScore(
          ratingAvg: product.rating,
          reviewCount: product.reviewCount,
        );
        final discoverScore = DiscoverRankingService.discoverScore(
          relevance: relevanceScore,
          freshness: freshnessScore,
          quality: qualityScore,
          engagement: engagementScore,
          rating: ratingScore,
        );

        return product.copyWith(
          freshnessScore: freshnessScore,
          qualityScore: qualityScore,
          engagementScore: engagementScore,
          ratingScore: ratingScore,
          discoverScore: discoverScore,
        );
      }).toList();

      _products.sort((a, b) => b.discoverScore.compareTo(a.discoverScore));

      // Filter by search query if provided
      if (searchQuery != null && searchQuery.isNotEmpty) {
        _products = _products
            .where((p) =>
                p.name.toLowerCase().contains(searchQuery.toLowerCase()) ||
                p.description.toLowerCase().contains(searchQuery.toLowerCase()))
            .toList();
      }

      print('[PRODUCT] Fetched ${_products.length} products');
      notifyListeners();
    } catch (e) {
      _errorMessage = 'خطأ في تحميل المنتجات: $e';
      debugPrint('[PRODUCT] Fetch error: $e');
    } finally {
      _setLoading(false);
    }
  }

  /// Fetch seller's products
  Future<void> fetchSellerProducts(String sellerId) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      final snapshot = await _firestore
          .collection('products')
          .where('sellerId', isEqualTo: sellerId)
          .get();

      _sellerProducts =
          snapshot.docs.map((doc) => Product.fromJson(doc.data())).toList();

      print('[PRODUCT] Fetched ${_sellerProducts.length} seller products');
      notifyListeners();
    } catch (e) {
      _errorMessage = 'خطأ في تحميل منتجاتك: $e';
      debugPrint('[PRODUCT] Fetch seller products error: $e');
    } finally {
      _setLoading(false);
    }
  }

  /// Get single product by ID
  Future<Product?> getProduct(String productId) async {
    try {
      final doc = await _firestore.collection('products').doc(productId).get();
      if (doc.exists) {
        return Product.fromJson(doc.data() as Map<String, dynamic>);
      }
      return null;
    } catch (e) {
      debugPrint('[PRODUCT] Get product error: $e');
      return null;
    }
  }

  /// Delete product
  Future<bool> deleteProduct(String productId) async {
    _setLoading(true);
    try {
      await ChatService().scheduleChatsDeletionForProduct(productId);
      await _firestore.collection('products').doc(productId).delete();
      print('[PRODUCT] Product deleted: $productId');
      await fetchProducts();
      return true;
    } catch (e) {
      _errorMessage = 'خطأ في حذف المنتج: $e';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Update product
  Future<bool> updateProduct(String productId, Product updatedProduct) async {
    _setLoading(true);
    try {
      await _firestore
          .collection('products')
          .doc(productId)
          .update(updatedProduct.toJson()
            ..removeWhere((key, _) => const {
              'likedBy', 'savedBy', 'likeCount', 'viewCount', 'isFavorite',
              'isLiked', 'hasNewLikesForSeller', 'engagementScore',
              'discoverScore', 'rating', 'reviewCount', 'relevanceScore',
              'freshnessScore', 'qualityScore', 'ratingScore',
              'isBoosted', 'boostUntil', 'expiresAt', 'sellerId', 'id', 'createdAt',
            }.contains(key)));
      print('[PRODUCT] Product updated: $productId');
      await fetchProducts();
      return true;
    } catch (e) {
      _errorMessage = 'خطأ في تحديث المنتج: $e';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Keep the current viewer's cached membership/visible counters in sync
  /// with the authoritative transaction. Other memberships stay unchanged.
  void applyEngagementResult(String id, String uid, PostEngagementResult result, {
    bool updateLike = false, bool updateSave = false,
  }) {
    List<String> membership(List<String> previous, bool present) {
      final next = previous.where((value) => value != uid).toList();
      if (present) next.add(uid);
      return next;
    }
    Product update(Product product) => product.id != id ? product
        : product.copyWith(
            likedBy: updateLike ? membership(product.likedBy, result.liked) : product.likedBy,
            savedBy: updateSave ? membership(product.savedBy, result.saved) : product.savedBy,
            likeCount: updateLike ? result.likeCount : product.likeCount,
            viewCount: result.viewCount > product.viewCount ? result.viewCount : product.viewCount,
            isFavorite: updateSave ? result.saved : product.isFavorite,
            isLiked: updateLike ? result.liked : product.isLiked,
          );
    _products = _products.map(update).toList();
    _sellerProducts = _sellerProducts.map(update).toList();
    notifyListeners();
  }

  /// Search products
  Future<void> searchProducts(String query) async {
    if (query.isEmpty) {
      await fetchProducts();
      return;
    }

    _setLoading(true);
    try {
      // Simple client-side search (Firestore doesn't support CONTAINS)
      await fetchProducts();
      _products = _products
          .where((p) =>
              p.name.toLowerCase().contains(query.toLowerCase()) ||
              p.description.toLowerCase().contains(query.toLowerCase()) ||
              p.tags.any(
                  (tag) => tag.toLowerCase().contains(query.toLowerCase())))
          .toList();

      notifyListeners();
    } catch (e) {
      _errorMessage = 'خطأ في البحث: $e';
    } finally {
      _setLoading(false);
    }
  }

  // ============== PRIVATE METHODS ==============

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }
}
