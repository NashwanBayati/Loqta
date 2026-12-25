import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import '../../product/presentation/pages/product_details_page.dart';
import '../../chat/services/chat_service.dart';
import '../../../../core/models/product.dart';
import '../../../../core/services/discover_ranking_service.dart';
import 'dart:io';

// Catalog definitions for product posting
const Map<String, String> categoriesAr = {
  'cars': 'سيارات',
  'houses': 'عقارات',
  'clothes': 'ملابس',
  'electronics': 'إلكترونيات',
  'home': 'منزل ومطبخ',
  'other': 'أخرى',
};

const Map<String, String> categoriesEn = {
  'cars': 'Cars',
  'houses': 'Real Estate',
  'clothes': 'Clothes',
  'electronics': 'Electronics',
  'home': 'Home & Kitchen',
  'other': 'Other',
};

/// Preview for a picked/stored image path without touching dart:io on
/// web, where File throws "Unsupported operation: _Namespace".
/// Remote and blob URLs render with Image.network; native file paths
/// use Image.file only off web.
Widget loqtaImagePreview(
  String path, {
  BoxFit fit = BoxFit.cover,
  Widget? fallback,
}) {
  final Widget errorWidget = fallback ??
      const ColoredBox(
        color: Colors.white,
        child: Icon(Icons.broken_image_outlined),
      );
  if (path.startsWith('http') || path.startsWith('blob:')) {
    return Image.network(
      path,
      fit: fit,
      errorBuilder: (context, error, stackTrace) => errorWidget,
    );
  }
  if (!kIsWeb && path.isNotEmpty && File(path).existsSync()) {
    return Image.file(
      File(path),
      fit: fit,
      errorBuilder: (context, error, stackTrace) => errorWidget,
    );
  }
  return errorWidget;
}

class UserProduct {
  final String id;
  final String title;
  final String description;
  final String price;
  final List<String> imagePaths;
  final int likeCount;
  final String category;
  final String city;
  final String currency;
  final String condition;
  final Map<String, dynamic> attributes;
  final String? ownerId;
  final bool isBoosted;
  final DateTime? boostUntil;

  UserProduct({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    required this.category,
    this.city = 'Unknown',
    this.currency = 'USD',
    this.condition = 'used',
    this.attributes = const {},
    this.ownerId,
    this.isBoosted = false,
    this.boostUntil,
    this.imagePaths = const [],
    this.likeCount = 0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'price': price,
        'imagePaths': imagePaths,
        'likeCount': likeCount,
        'category': category,
        'city': city,
        'currency': currency,
        'condition': condition,
        'attributes': attributes,
        'ownerId': ownerId,
        'isBoosted': isBoosted,
        'boostUntil': boostUntil?.toIso8601String(),
      };

  factory UserProduct.fromJson(Map<String, dynamic> json) => UserProduct(
        id: json['id'] as String,
        title: (json['title'] ?? json['name'] ?? '').toString(),
        description: json['description'] as String,
        price: (json['price'] ?? '0').toString(),
        imagePaths: List<String>.from(
          json['imagePaths'] as List? ?? json['images'] as List? ?? [],
        ),
        likeCount: (json['likeCount'] as num?)?.toInt() ?? 0,
        category: json['category'] as String? ?? 'other',
        city: json['city'] as String? ?? 'Unknown',
        currency: json['currency'] as String? ?? 'USD',
        condition: json['condition'] as String? ?? 'used',
        attributes: Map<String, dynamic>.from(
          json['attributes'] as Map? ?? const {},
        ),
        ownerId: json['ownerId'] as String?,
        isBoosted: json['isBoosted'] as bool? ?? false,
        boostUntil: _parseNullableDate(json['boostUntil']),
      );

  factory UserProduct.fromFirestore(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    return UserProduct(
      id: doc.id,
      title: (data['title'] ?? data['name'] ?? '').toString(),
      description: (data['description'] ?? '').toString(),
      price: (data['price'] ?? '0').toString(),
      imagePaths: List<String>.from(
        data['imagePaths'] as List? ?? data['images'] as List? ?? [],
      ),
      likeCount: (data['likeCount'] as num?)?.toInt() ?? 0,
      category: (data['category'] ?? 'other').toString(),
      city: (data['city'] ?? 'Unknown').toString(),
      currency: (data['currency'] ?? 'USD').toString(),
      condition: (data['condition'] ?? 'used').toString(),
      attributes: Map<String, dynamic>.from(
        data['attributes'] as Map? ?? const {},
      ),
      ownerId: data['ownerId'] as String?,
      isBoosted: data['isBoosted'] as bool? ?? false,
      boostUntil: _parseNullableDate(data['boostUntil']),
    );
  }

  static DateTime? _parseNullableDate(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}

class MyProductsPage extends StatefulWidget {
  final bool autoOpenAdd;

  const MyProductsPage({super.key, this.autoOpenAdd = false});

  @override
  State<MyProductsPage> createState() => _MyProductsPageState();
}

class _MyProductsPageState extends State<MyProductsPage> {
  final CollectionReference<Map<String, dynamic>> _productsRef =
      FirebaseFirestore.instance.collection('products');
  String? _ownerId;
  bool _isOwnerReady = false;

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';
  String _tr(String ar, String en) => _isArabic ? ar : en;
  Map<String, String> get _categories =>
      _isArabic ? categoriesAr : categoriesEn;

  @override
  void initState() {
    super.initState();
    _initOwnerId();
    if (widget.autoOpenAdd) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _addProduct();
      });
    }
  }

  Future<void> _initOwnerId() async {
    final prefs = await SharedPreferences.getInstance();
    final existingOwnerId = prefs.getString('my_products_owner_id');

    if (existingOwnerId != null && existingOwnerId.isNotEmpty) {
      _ownerId = existingOwnerId;
    } else {
      final generatedOwnerId =
          'owner_${DateTime.now().millisecondsSinceEpoch}_${DateTime.now().microsecondsSinceEpoch % 100000}';
      await prefs.setString('my_products_owner_id', generatedOwnerId);
      _ownerId = generatedOwnerId;
    }

    setState(() {
      _isOwnerReady = true;
    });
  }

  void _addProduct() {
    showDialog(
      context: context,
      builder: (context) => _AddProductDialog(
        onAdd: (
          title,
          description,
          price,
          imagePaths,
          category,
          condition,
          currency,
          attributes,
        ) async {
          // Enforce 1-5 images
          if (imagePaths == null || imagePaths.isEmpty) {
            if (!mounted) return;
            ScaffoldMessenger.of(this.context).showSnackBar(
              SnackBar(
                  content: Text(_tr('يجب إضافة صورة واحدة على الأقل',
                      'At least one image is required'))),
            );
            return;
          }
          if (imagePaths.length > 5) {
            if (!mounted) return;
            ScaffoldMessenger.of(this.context).showSnackBar(
              SnackBar(
                  content: Text(
                      _tr('الحد الأقصى 5 صور فقط', 'Maximum 5 images only'))),
            );
            return;
          }
          try {
            final doc = _productsRef.doc();
            final parsedPrice =
                double.tryParse(price.replaceAll(',', '.')) ?? 0;
            final now = DateTime.now();
            final expiresAt = now.add(const Duration(days: 30));
            final brandFromAttributes = (attributes['brand'] ?? '').toString();
            final cityFromAttributes = (attributes['city'] ?? '').toString();
            final selectedColor = (attributes['color'] ?? '').toString();
            final relevanceScore = 50.0;
            final freshnessScore = DiscoverRankingService.freshnessScore(now);
            final qualityScore = DiscoverRankingService.qualityScore(
              imageCount: imagePaths.length,
              description: description,
              hasCity: cityFromAttributes.trim().isNotEmpty,
              hasBrandOrName: brandFromAttributes.trim().isNotEmpty,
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

            await doc.set({
              'id': doc.id,
              'name': title,
              'title': title,
              'description': description,
              'price': parsedPrice,
              'currency': currency,
              'condition': condition,
              'attributes': attributes,
              'imageUrl': imagePaths.first,
              'images': imagePaths,
              'imagePaths': imagePaths,
              'savedBy': const <String>[],
              'likedBy': const <String>[],
              'likeCount': 0,
              'viewCount': 0,
              'isBoosted': false,
              'boostUntil': null,
              'hasNewLikesForSeller': false,
              'category': category,
              'brand': brandFromAttributes.isNotEmpty
                  ? brandFromAttributes
                  : _tr('بدون علامة', 'No Brand'),
              'city':
                  cityFromAttributes.isNotEmpty ? cityFromAttributes : 'Iraq',
              'sizes': attributes['sizes'] is List
                  ? List<String>.from(attributes['sizes'] as List)
                  : const <String>[],
              'colors': selectedColor.isNotEmpty
                  ? <String>[selectedColor]
                  : const <String>[],
              'rating': 0.0,
              'reviewCount': 0,
              'relevanceScore': relevanceScore,
              'freshnessScore': freshnessScore,
              'qualityScore': qualityScore,
              'engagementScore': engagementScore,
              'ratingScore': ratingScore,
              'discoverScore': discoverScore,
              'isInStock': true,
              'isFavorite': false,
              'isLiked': false,
              'tags': const <String>[],
              'sellerId': _ownerId,
              'sellerName': _tr('البائع', 'Seller'),
              'sellerAvatar': '',
              'ownerId': _ownerId,
              'createdAt': Timestamp.fromDate(now),
              'expiresAt': Timestamp.fromDate(expiresAt),
            });
            if (!mounted) return;
            ScaffoldMessenger.of(this.context).showSnackBar(
              SnackBar(
                  content: Text(_tr('تم نشر المنتج للجميع بنجاح!',
                      'Product published successfully!'))),
            );
          } catch (_) {
            if (!mounted) return;
            ScaffoldMessenger.of(this.context).showSnackBar(
              SnackBar(
                content: Text(_tr('فشل نشر المنتج. تحقق من إعدادات Firebase',
                    'Failed to publish product. Check Firebase setup.')),
              ),
            );
          }
        },
      ),
    );
  }

  void _editProduct(UserProduct product) {
    showDialog(
      context: context,
      builder: (context) => _AddProductDialog(
        initialProduct: product,
        submitText: _tr('حفظ', 'Save'),
        onAdd: (
          title,
          description,
          price,
          imagePaths,
          category,
          condition,
          currency,
          attributes,
        ) async {
          try {
            final parsedPrice =
                double.tryParse(price.replaceAll(',', '.')) ?? 0;
            final brandFromAttributes = (attributes['brand'] ?? '').toString();
            final cityFromAttributes = (attributes['city'] ?? '').toString();
            final selectedColor = (attributes['color'] ?? '').toString();

            await _productsRef.doc(product.id).update({
              'name': title,
              'title': title,
              'description': description,
              'price': parsedPrice,
              'currency': currency,
              'condition': condition,
              'attributes': attributes,
              'imageUrl': (imagePaths != null && imagePaths.isNotEmpty)
                  ? imagePaths.first
                  : '',
              'images': imagePaths ?? [],
              'imagePaths': imagePaths ?? [],
              'category': category,
              'brand': brandFromAttributes.isNotEmpty
                  ? brandFromAttributes
                  : _tr('بدون علامة', 'No Brand'),
              'city':
                  cityFromAttributes.isNotEmpty ? cityFromAttributes : 'Iraq',
              'sizes': attributes['sizes'] is List
                  ? List<String>.from(attributes['sizes'] as List)
                  : const <String>[],
              'colors': selectedColor.isNotEmpty
                  ? <String>[selectedColor]
                  : const <String>[],
              'updatedAt': FieldValue.serverTimestamp(),
            });
            if (!mounted) return;
            ScaffoldMessenger.of(this.context).showSnackBar(
              SnackBar(
                  content: Text(_tr('تم تحديث المنتج بنجاح!',
                      'Product updated successfully!'))),
            );
          } catch (_) {
            if (!mounted) return;
            ScaffoldMessenger.of(this.context).showSnackBar(
              SnackBar(
                  content: Text(
                      _tr('فشل تحديث المنتج', 'Failed to update product'))),
            );
          }
        },
      ),
    );
  }

  void _openProductAsBuyer(UserProduct product) {
    final imageList = product.imagePaths;
    final imageUrl = imageList.isNotEmpty ? imageList.first : '';
    final parsedPrice = double.tryParse(product.price.replaceAll(',', '.'));

    final mappedProduct = Product(
      id: product.id,
      name: product.title,
      description: product.description,
      price: parsedPrice ?? 0,
      imageUrl: imageUrl,
      images: imageList,
      category: product.category,
      brand: 'My Store',
      city: product.city,
      sizes: const [],
      colors: const [],
      rating: 0,
      reviewCount: 0,
      isInStock: true,
      isFavorite: false,
      tags: const [],
      sellerId: product.ownerId,
      sellerName: _tr('البائع', 'Seller'),
      currency: product.currency,
      condition: product.condition,
      attributes: product.attributes,
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProductDetailsPage(product: mappedProduct),
      ),
    );
  }

  Future<void> _deleteProduct(UserProduct product) async {
    if (_ownerId == null || product.ownerId != _ownerId) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(
          content: Text(_tr('يمكنك حذف منتجاتك فقط',
              'You can only delete your own products'))));
      return;
    }

    // Show reason dialog
    String? reason = await showDialog<String>(
      context: context,
      builder: (context) {
        String? selectedReason;
        return AlertDialog(
          title: Text(_tr('سبب الحذف', 'Reason for Deletion')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<String>(
                title: Text(_tr('تم البيع', 'Sold')),
                value: 'sold',
                groupValue: selectedReason,
                onChanged: (val) {
                  selectedReason = val;
                  Navigator.of(context).pop(val);
                },
              ),
              RadioListTile<String>(
                title: Text(_tr('بدون سبب', 'Other')),
                value: 'other',
                groupValue: selectedReason,
                onChanged: (val) {
                  selectedReason = val;
                  Navigator.of(context).pop(val);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(_tr('إلغاء', 'Cancel')),
            ),
          ],
        );
      },
    );
    if (reason == null) return;

    try {
      // Save deletion info to Firestore
      final deletedDoc = FirebaseFirestore.instance
          .collection('deleted_products')
          .doc(product.id);
      await deletedDoc.set({
        'id': product.id,
        'title': product.title,
        'description': product.description,
        'price': product.price,
        'imagePaths': product.imagePaths,
        'category': product.category,
        'city': product.city,
        'currency': product.currency,
        'ownerId': product.ownerId,
        'deletedAt': FieldValue.serverTimestamp(),
        'deleteReason': reason,
      });
      await ChatService().scheduleChatsDeletionForProduct(product.id);
      await _productsRef.doc(product.id).delete();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
          SnackBar(content: Text(_tr('تم حذف المنتج!', 'Product deleted!'))));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(
          content: Text(_tr('فشل حذف المنتج', 'Failed to delete product'))));
    }
  }

  String _formatPriceText(String rawPrice, String currency) {
    if (rawPrice == '0') return _tr('مجاني', 'Free');

    final normalized = rawPrice.replaceAll(',', '.');
    final parsed = double.tryParse(normalized);
    if (parsed == null) {
      if (currency == 'IQD') {
        return _isArabic ? '$rawPrice دينار' : '$rawPrice IQD';
      }
      return '\$$rawPrice';
    }

    if (currency == 'IQD') {
      return _isArabic
          ? '${parsed.toStringAsFixed(2)} دينار'
          : '${parsed.toStringAsFixed(2)} IQD';
    }

    return '\$${parsed.toStringAsFixed(2)}';
  }

  String _mapCondition(String condition) {
    switch (condition) {
      case 'new':
        return _tr('جديد', 'New');
      case 'used':
        return _tr('مستعمل', 'Used');
      case 'needs_repair':
        return _tr('يحتاج صيانة', 'Needs repair');
      default:
        return condition;
    }
  }

  String _formatBoostHours(DateTime until) {
    final remaining = until.difference(DateTime.now());
    if (remaining.isNegative) {
      return _tr('انتهى الترويج', 'Boost expired');
    }

    final hoursLeft = (remaining.inMinutes / 60).ceil();
    final safeHours = hoursLeft < 1 ? 1 : hoursLeft;
    return _tr('متبقي $safeHours ساعة', '$safeHours h left');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar:
          AppBar(title: Text(_tr('منتجاتي', 'My Products')), centerTitle: true),
      body: !_isOwnerReady
          ? const Center(child: CircularProgressIndicator())
          : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _productsRef
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      _tr('تعذر تحميل المنتجات العامة. تحقق من إعدادات Firebase',
                          'Unable to load products. Check Firebase setup.'),
                      textDirection:
                          _isArabic ? TextDirection.rtl : TextDirection.ltr,
                      textAlign: TextAlign.center,
                    ),
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = snapshot.data?.docs ?? [];
                final products =
                    docs.map((doc) => UserProduct.fromFirestore(doc)).toList();

                if (products.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_circle_outline,
                          size: 80,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 24),
                        Text(
                          _tr('لا توجد منتجات', 'No products yet'),
                          textDirection:
                              _isArabic ? TextDirection.rtl : TextDirection.ltr,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _tr('أضف منتجك الأول الآن!',
                              'Add your first product now!'),
                          textDirection:
                              _isArabic ? TextDirection.rtl : TextDirection.ltr,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 16),
                        ),
                        const SizedBox(height: 32),
                        ElevatedButton.icon(
                          onPressed: _addProduct,
                          icon: const Icon(Icons.add),
                          label: Text(_tr('إضافة منتج', 'Add Product')),
                        ),
                      ],
                    ),
                  );
                }

                return GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.75,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: products.length,
                  itemBuilder: (context, index) {
                    final product = products[index];
                    final canDelete =
                        _ownerId != null && product.ownerId == _ownerId;
                    final isBoostActive = canDelete &&
                        product.isBoosted &&
                        product.boostUntil != null &&
                        product.boostUntil!.isAfter(DateTime.now());
                    return InkWell(
                      onTap: () => _openProductAsBuyer(product),
                      borderRadius: BorderRadius.circular(12),
                      child: Card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Image
                            Expanded(
                              child: Container(
                                width: double.infinity,
                                color: Colors.grey[300],
                                child: product.imagePaths.isNotEmpty
                                    ? loqtaImagePreview(
                                        product.imagePaths.first,
                                        fallback: Icon(
                                          Icons.image_outlined,
                                          size: 48,
                                          color: Colors.grey[600],
                                        ),
                                      )
                                    : Icon(
                                        Icons.image_outlined,
                                        size: 48,
                                        color: Colors.grey[600],
                                      ),
                              ),
                            ),
                            // Info
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Category Tag
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary
                                          .withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      _categories[product.category] ??
                                          _tr('أخرى', 'Other'),
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      textDirection: _isArabic
                                          ? TextDirection.rtl
                                          : TextDirection.ltr,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  // Title
                                  Text(
                                    product.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                    textDirection: _isArabic
                                        ? TextDirection.rtl
                                        : TextDirection.ltr,
                                  ),
                                  const SizedBox(height: 4),
                                  // Description
                                  Text(
                                    product.description,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11),
                                    textDirection: _isArabic
                                        ? TextDirection.rtl
                                        : TextDirection.ltr,
                                  ),
                                  const SizedBox(height: 8),
                                  // Price
                                  Text(
                                    _formatPriceText(
                                        product.price, product.currency),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.primary,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _tr('الحالة: ', 'Condition: ') +
                                        _mapCondition(product.condition),
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  if (isBoostActive) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      _formatBoostHours(product.boostUntil!),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.favorite,
                                        size: 14,
                                        color: Colors.red,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        Localizations.localeOf(context)
                                                    .languageCode ==
                                                'ar'
                                            ? '${product.likeCount} إعجاب'
                                            : '${product.likeCount} Likes',
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ],
                                  ),
                                  if (canDelete) ...[
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: SizedBox(
                                            height: 28,
                                            child: ElevatedButton(
                                              onPressed: () =>
                                                  _editProduct(product),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    Theme.of(context)
                                                        .colorScheme
                                                        .primary
                                                        .withValues(
                                                            alpha: 0.12),
                                                foregroundColor:
                                                    Theme.of(context)
                                                        .colorScheme
                                                        .primary,
                                                elevation: 0,
                                                padding: EdgeInsets.zero,
                                              ),
                                              child: Text(
                                                _tr('تعديل', 'Edit'),
                                                style: TextStyle(fontSize: 12),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: SizedBox(
                                            height: 28,
                                            child: ElevatedButton(
                                              onPressed: () =>
                                                  _deleteProduct(product),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: Colors.red
                                                    .withValues(alpha: 0.1),
                                                foregroundColor: Colors.red,
                                                elevation: 0,
                                                padding: EdgeInsets.zero,
                                              ),
                                              child: Text(
                                                _tr('حذف', 'Delete'),
                                                style: TextStyle(fontSize: 12),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addProduct,
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _AddProductDialog extends StatefulWidget {
  final UserProduct? initialProduct;
  final String submitText;
  final Function(
    String title,
    String description,
    String price,
    List<String>? imagePaths,
    String category,
    String condition,
    String currency,
    Map<String, dynamic> attributes,
  ) onAdd;

  const _AddProductDialog({
    required this.onAdd,
    this.initialProduct,
    this.submitText = '',
  });

  @override
  State<_AddProductDialog> createState() => _AddProductDialogState();
}

class _AddProductDialogState extends State<_AddProductDialog> {
  final titleController = TextEditingController();
  final descriptionController = TextEditingController();
  final priceController = TextEditingController();
  final cityController = TextEditingController();
  final brandController = TextEditingController();
  final colorController = TextEditingController();
  final carKmController = TextEditingController();
  final compatibleCarsController = TextEditingController();
  final houseAreaController = TextEditingController();
  final houseRoomsController = TextEditingController();
  final houseBathroomsController = TextEditingController();
  final clothesSizeController = TextEditingController();
  final clothesMaterialController = TextEditingController();
  List<String> selectedImagePaths = [];
  String selectedCategory = 'other';
  String selectedPriceType = 'paid';
  String selectedCurrency = 'USD';
  String selectedCondition = 'used';
  bool houseFurnished = false;
  final ImagePicker _picker = ImagePicker();

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';
  String _tr(String ar, String en) => _isArabic ? ar : en;
  Map<String, String> get _categories =>
      _isArabic ? categoriesAr : categoriesEn;

  @override
  void initState() {
    super.initState();
    final product = widget.initialProduct;
    if (product == null) return;

    titleController.text = product.title;
    descriptionController.text = product.description;
    selectedCategory = product.category;
    selectedImagePaths = List<String>.from(product.imagePaths);
    selectedCurrency = product.currency;
    selectedCondition = product.condition;
    cityController.text = product.city;
    brandController.text = (product.attributes['brand'] ?? '').toString();
    colorController.text = (product.attributes['color'] ?? '').toString();
    carKmController.text = (product.attributes['km'] ?? '').toString();
    compatibleCarsController.text =
        (product.attributes['compatibleCars'] ?? '').toString();
    houseAreaController.text = (product.attributes['area'] ?? '').toString();
    houseRoomsController.text = (product.attributes['rooms'] ?? '').toString();
    houseBathroomsController.text =
        (product.attributes['bathrooms'] ?? '').toString();
    clothesSizeController.text = (product.attributes['size'] ?? '').toString();
    clothesMaterialController.text =
        (product.attributes['material'] ?? '').toString();
    houseFurnished = product.attributes['furnished'] == true;

    if (product.price == '0') {
      selectedPriceType = 'free';
      priceController.text = '0';
    } else {
      selectedPriceType = 'paid';
      priceController.text = product.price;
    }
  }

  Future<void> _pickImages() async {
    try {
      if (selectedImagePaths.length >= 5) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text(_tr('الحد الأقصى 5 صور فقط', 'Maximum 5 images only'))),
        );
        return;
      }

      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );

      if (image == null) return;
      if (!mounted) return;

      setState(() {
        selectedImagePaths.add(image.path);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(
          content:
              Text(_tr('خطأ في تحميل الصور: $e', 'Error loading images: $e'))));
    }
  }

  void _removeImage(int index) {
    if (index < 0 || index >= selectedImagePaths.length) return;
    setState(() {
      selectedImagePaths.removeAt(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.initialProduct != null
            ? _tr('تعديل المنتج', 'Edit Product')
            : _tr('منتج جديد', 'New Product'),
        textDirection: _isArabic ? TextDirection.rtl : TextDirection.ltr,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Image Upload
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(8),
                color: Colors.grey[100],
              ),
              child: selectedImagePaths.isEmpty
                  ? InkWell(
                      onTap: _pickImages,
                      child: SizedBox(
                        height: 120,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.cloud_upload_outlined,
                              size: 48,
                              color: Colors.grey[600],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _tr('اضغط لتحميل صور (حد أقصى 5)',
                                  'Tap to upload images (max 5)'),
                              textDirection: _isArabic
                                  ? TextDirection.rtl
                                  : TextDirection.ltr,
                            ),
                          ],
                        ),
                      ),
                    )
                  : Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ...List.generate(selectedImagePaths.length, (index) {
                          return SizedBox(
                            width: 62,
                            height: 62,
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: loqtaImagePreview(
                                      selectedImagePaths[index],
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 0,
                                  right: 0,
                                  child: InkWell(
                                    onTap: () => _removeImage(index),
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        color: Colors.red,
                                        shape: BoxShape.circle,
                                      ),
                                      padding: const EdgeInsets.all(2),
                                      child: const Icon(
                                        Icons.close,
                                        color: Colors.white,
                                        size: 14,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                        if (selectedImagePaths.length < 5)
                          InkWell(
                            onTap: _pickImages,
                            child: Container(
                              width: 62,
                              height: 62,
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey),
                                borderRadius: BorderRadius.circular(6),
                                color: Colors.grey[200],
                              ),
                              child: Icon(
                                Icons.add_photo_alternate,
                                color: Colors.grey[700],
                                size: 22,
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
            const SizedBox(height: 16),
            // Category Selection
            DropdownButtonFormField<String>(
              initialValue: selectedCategory,
              decoration: InputDecoration(
                labelText: _tr('الكتالوج', 'Catalog'),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              items: _categories.entries
                  .map(
                    (e) => DropdownMenuItem(value: e.key, child: Text(e.value)),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    selectedCategory = value;
                  });
                }
              },
            ),
            const SizedBox(height: 16),
            // Title
            TextField(
              controller: titleController,
              textDirection: _isArabic ? TextDirection.rtl : TextDirection.ltr,
              decoration: InputDecoration(
                labelText: _tr('اسم المنتج', 'Product Name'),
                hintText: _tr('مثال: لاب توب', 'Example: Laptop'),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: selectedCondition,
              decoration: InputDecoration(
                labelText: _tr('الحالة', 'Condition'),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              items: [
                DropdownMenuItem(
                  value: 'new',
                  child: Text(_tr('جديد', 'New')),
                ),
                DropdownMenuItem(
                  value: 'used',
                  child: Text(_tr('مستعمل', 'Used')),
                ),
                DropdownMenuItem(
                  value: 'needs_repair',
                  child: Text(_tr('يحتاج صيانة', 'Needs repair')),
                ),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  selectedCondition = value;
                });
              },
            ),
            const SizedBox(height: 16),
            _buildLabeledTextField(
              controller: cityController,
              label: _tr('المدينة', 'City'),
              hint: _tr('مثال: بغداد', 'Example: Baghdad'),
            ),
            const SizedBox(height: 16),
            // Description
            TextField(
              controller: descriptionController,
              textDirection: _isArabic ? TextDirection.rtl : TextDirection.ltr,
              decoration: InputDecoration(
                labelText: _tr('وصف المنتج', 'Product Description'),
                hintText: _tr('وصف تفصيلي...', 'Detailed description...'),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: selectedCurrency,
              decoration: InputDecoration(
                labelText: _tr('العملة', 'Currency'),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              items: const [
                DropdownMenuItem(value: 'USD', child: Text('USD (\$)')),
                DropdownMenuItem(value: 'IQD', child: Text('IQD (د.ع)')),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  selectedCurrency = value;
                });
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: selectedPriceType,
              decoration: InputDecoration(
                labelText: _tr('نوع السعر', 'Price Type'),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              items: [
                DropdownMenuItem(
                    value: 'paid', child: Text(_tr('مدفوع', 'Paid'))),
                DropdownMenuItem(
                    value: 'free', child: Text(_tr('مجاني', 'Free'))),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  selectedPriceType = value;
                  if (selectedPriceType == 'free') {
                    priceController.text = '0';
                  } else {
                    priceController.clear();
                  }
                });
              },
            ),
            const SizedBox(height: 8),
            // Price
            TextField(
              controller: priceController,
              enabled: selectedPriceType == 'paid',
              textDirection: _isArabic ? TextDirection.rtl : TextDirection.ltr,
              decoration: InputDecoration(
                labelText: selectedCurrency == 'IQD'
                    ? _tr('السعر (دينار)', 'Price (IQD)')
                    : _tr('السعر (دولار)', 'Price (USD)'),
                hintText: '0.00',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
            ),
            const SizedBox(height: 16),
            _buildDynamicFields(),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(_tr('إلغاء', 'Cancel')),
        ),
        ElevatedButton(
          onPressed: () {
            final isFree = selectedPriceType == 'free';
            final rawPrice = priceController.text.trim();
            final normalizedPrice = rawPrice.replaceAll(',', '.');
            final parsedPrice = double.tryParse(normalizedPrice);
            final isNumericPrice =
                parsedPrice != null && normalizedPrice.isNotEmpty;

            if (titleController.text.isNotEmpty &&
                descriptionController.text.isNotEmpty &&
                (isFree || isNumericPrice)) {
              final attributes = <String, dynamic>{
                'city': cityController.text.trim(),
                'brand': brandController.text.trim(),
                'color': colorController.text.trim(),
              };

              if (selectedCategory == 'cars') {
                attributes.addAll({
                  'km': carKmController.text.trim(),
                  'compatibleCars': compatibleCarsController.text.trim(),
                });
              } else if (selectedCategory == 'houses') {
                attributes.addAll({
                  'area': houseAreaController.text.trim(),
                  'rooms': houseRoomsController.text.trim(),
                  'bathrooms': houseBathroomsController.text.trim(),
                  'furnished': houseFurnished,
                });
              } else if (selectedCategory == 'clothes') {
                attributes.addAll({
                  'size': clothesSizeController.text.trim(),
                  'material': clothesMaterialController.text.trim(),
                  'sizes': clothesSizeController.text.trim().isNotEmpty
                      ? <String>[clothesSizeController.text.trim()]
                      : <String>[],
                });
              }

              Navigator.pop(context);
              widget.onAdd(
                titleController.text,
                descriptionController.text,
                isFree ? '0' : parsedPrice!.toStringAsFixed(2),
                selectedImagePaths.isNotEmpty ? selectedImagePaths : null,
                selectedCategory,
                selectedCondition,
                selectedCurrency,
                attributes,
              );
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(_tr('الرجاء إدخال سعر رقمي أو اختيار مجاني',
                      'Please enter a numeric price or choose free')),
                ),
              );
            }
          },
          child: Text(
            widget.submitText.isNotEmpty
                ? widget.submitText
                : _tr('إضافة', 'Add'),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    priceController.dispose();
    cityController.dispose();
    brandController.dispose();
    colorController.dispose();
    carKmController.dispose();
    compatibleCarsController.dispose();
    houseAreaController.dispose();
    houseRoomsController.dispose();
    houseBathroomsController.dispose();
    clothesSizeController.dispose();
    clothesMaterialController.dispose();
    super.dispose();
  }

  Widget _buildLabeledTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      textDirection: _isArabic ? TextDirection.rtl : TextDirection.ltr,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }

  Widget _buildDynamicFields() {
    if (selectedCategory == 'cars') {
      return Column(
        children: [
          _buildLabeledTextField(
            controller: brandController,
            label: _tr('ماركة السيارة', 'Car Brand'),
            hint: _tr('مثال: Toyota', 'Example: Toyota'),
          ),
          const SizedBox(height: 12),
          _buildLabeledTextField(
            controller: carKmController,
            label: _tr('كم (المسافة)', 'KM'),
            hint: _tr('مثال: 120000', 'Example: 120000'),
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 12),
          _buildLabeledTextField(
            controller: colorController,
            label: _tr('اللون', 'Color'),
            hint: _tr('مثال: أبيض', 'Example: White'),
          ),
          const SizedBox(height: 12),
          _buildLabeledTextField(
            controller: compatibleCarsController,
            label: _tr('مناسب لأي سيارة', 'Fits Which Cars'),
            hint: _tr('مثال: كامري/كورولا', 'Example: Camry/Corolla'),
          ),
        ],
      );
    }

    if (selectedCategory == 'houses') {
      return Column(
        children: [
          _buildLabeledTextField(
            controller: houseAreaController,
            label: _tr('المساحة (متر مربع)', 'Area (sqm)'),
            hint: _tr('مثال: 120', 'Example: 120'),
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 12),
          _buildLabeledTextField(
            controller: houseRoomsController,
            label: _tr('عدد الغرف', 'Rooms'),
            hint: _tr('مثال: 3', 'Example: 3'),
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 12),
          _buildLabeledTextField(
            controller: houseBathroomsController,
            label: _tr('عدد الحمامات', 'Bathrooms'),
            hint: _tr('مثال: 2', 'Example: 2'),
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            value: houseFurnished,
            onChanged: (value) {
              setState(() {
                houseFurnished = value;
              });
            },
            title: Text(_tr('مفروش', 'Furnished')),
            contentPadding: EdgeInsets.zero,
          ),
        ],
      );
    }

    if (selectedCategory == 'clothes') {
      return Column(
        children: [
          _buildLabeledTextField(
            controller: clothesSizeController,
            label: _tr('المقاس', 'Size'),
            hint: _tr('مثال: M', 'Example: M'),
          ),
          const SizedBox(height: 12),
          _buildLabeledTextField(
            controller: colorController,
            label: _tr('اللون', 'Color'),
            hint: _tr('مثال: أسود', 'Example: Black'),
          ),
          const SizedBox(height: 12),
          _buildLabeledTextField(
            controller: clothesMaterialController,
            label: _tr('الخامة', 'Material'),
            hint: _tr('مثال: قطن', 'Example: Cotton'),
          ),
        ],
      );
    }

    return Column(
      children: [
        _buildLabeledTextField(
          controller: brandController,
          label: _tr('العلامة/الماركة', 'Brand'),
          hint: _tr('اختياري', 'Optional'),
        ),
        const SizedBox(height: 12),
        _buildLabeledTextField(
          controller: colorController,
          label: _tr('اللون', 'Color'),
          hint: _tr('اختياري', 'Optional'),
        ),
      ],
    );
  }
}
