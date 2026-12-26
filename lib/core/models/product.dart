import 'package:cloud_firestore/cloud_firestore.dart';

class Product {
  final String? categoryId;
  final String id;
  final String name;
  final String description;
  final double price;
  final String imageUrl;
  final List<String> images;
  final String category;
  final String brand;
  final String city;
  final List<String> sizes;
  final List<String> colors;
  final double rating;
  final int reviewCount;
  final bool isInStock;
  bool isFavorite;
  bool isLiked;
  final List<String> tags;
  final List<String> savedBy;
  final List<String> likedBy;
  final int likeCount;
  final String? sellerId;
  final String? sellerName;
  final String? sellerAvatar;
  final DateTime? createdAt;
  final DateTime? expiresAt;
  final int viewCount;
  final String currency;
  final String condition;
  final String? locationSource;
  final double? locationLat;
  final double? locationLng;
  final Map<String, dynamic> attributes;
  final double relevanceScore;
  final double freshnessScore;
  final double qualityScore;
  final double engagementScore;
  final double ratingScore;
  final double discoverScore;
  final bool isBoosted;
  final DateTime? boostUntil;

  Product({
    this.categoryId,
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.imageUrl,
    required this.images,
    required this.category,
    required this.brand,
    required this.city,
    required this.sizes,
    required this.colors,
    required this.rating,
    required this.reviewCount,
    required this.isInStock,
    required this.isFavorite,
    this.isLiked = false,
    required this.tags,
    this.savedBy = const [],
    this.likedBy = const [],
    this.likeCount = 0,
    this.sellerId,
    this.sellerName,
    this.sellerAvatar,
    this.createdAt,
    this.expiresAt,
    this.viewCount = 0,
    this.currency = 'USD',
    this.condition = 'used',
    this.locationSource,
    this.locationLat,
    this.locationLng,
    this.attributes = const {},
    this.relevanceScore = 50,
    this.freshnessScore = 100,
    this.qualityScore = 0,
    this.engagementScore = 0,
    this.ratingScore = 0,
    this.discoverScore = 0,
    this.isBoosted = false,
    this.boostUntil,
  });

  Product copyWith({
    String? id,
    String? name,
    String? description,
    double? price,
    String? imageUrl,
    List<String>? images,
    String? category,
    String? brand,
    String? city,
    List<String>? sizes,
    List<String>? colors,
    double? rating,
    int? reviewCount,
    bool? isInStock,
    bool? isFavorite,
    bool? isLiked,
    List<String>? tags,
    List<String>? savedBy,
    List<String>? likedBy,
    int? likeCount,
    String? sellerId,
    String? sellerName,
    String? sellerAvatar,
    DateTime? createdAt,
    DateTime? expiresAt,
    int? viewCount,
    String? currency,
    String? condition,
    String? locationSource,
    double? locationLat,
    double? locationLng,
    Map<String, dynamic>? attributes,
    double? relevanceScore,
    double? freshnessScore,
    double? qualityScore,
    double? engagementScore,
    double? ratingScore,
    double? discoverScore,
    bool? isBoosted,
    DateTime? boostUntil,
  }) {
    return Product(
      categoryId: categoryId,
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      price: price ?? this.price,
      imageUrl: imageUrl ?? this.imageUrl,
      images: images ?? this.images,
      category: category ?? this.category,
      brand: brand ?? this.brand,
      city: city ?? this.city,
      sizes: sizes ?? this.sizes,
      colors: colors ?? this.colors,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      isInStock: isInStock ?? this.isInStock,
      isFavorite: isFavorite ?? this.isFavorite,
      isLiked: isLiked ?? this.isLiked,
      tags: tags ?? this.tags,
      savedBy: savedBy ?? this.savedBy,
      likedBy: likedBy ?? this.likedBy,
      likeCount: likeCount ?? this.likeCount,
      sellerId: sellerId ?? this.sellerId,
      sellerName: sellerName ?? this.sellerName,
      sellerAvatar: sellerAvatar ?? this.sellerAvatar,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      viewCount: viewCount ?? this.viewCount,
      currency: currency ?? this.currency,
      condition: condition ?? this.condition,
      locationSource: locationSource ?? this.locationSource,
      locationLat: locationLat ?? this.locationLat,
      locationLng: locationLng ?? this.locationLng,
      attributes: attributes ?? this.attributes,
      relevanceScore: relevanceScore ?? this.relevanceScore,
      freshnessScore: freshnessScore ?? this.freshnessScore,
      qualityScore: qualityScore ?? this.qualityScore,
      engagementScore: engagementScore ?? this.engagementScore,
      ratingScore: ratingScore ?? this.ratingScore,
      discoverScore: discoverScore ?? this.discoverScore,
      isBoosted: isBoosted ?? this.isBoosted,
      boostUntil: boostUntil ?? this.boostUntil,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'price': price,
      'imageUrl': imageUrl,
      'images': images,
      'category': category,
      'brand': brand,
      'city': city,
      'sizes': sizes,
      'colors': colors,
      'rating': rating,
      'reviewCount': reviewCount,
      'isInStock': isInStock,
      'tags': tags,
      'interactionVersion': 2,
      'saveCount': 0,
      'likeCount': 0,
      'sellerId': sellerId,
      'sellerName': sellerName,
      'sellerAvatar': sellerAvatar,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : null,
      'expiresAt': expiresAt != null ? Timestamp.fromDate(expiresAt!) : null,
      'viewCount': 0,
      'currency': currency,
      'condition': condition,
      'locationSource': locationSource,
      'locationLat': locationLat,
      'locationLng': locationLng,
      'attributes': attributes,
      'relevanceScore': relevanceScore,
      'freshnessScore': freshnessScore,
      'qualityScore': qualityScore,
      'engagementScore': engagementScore,
      'ratingScore': ratingScore,
      'discoverScore': discoverScore,
      'isBoosted': isBoosted,
      'boostUntil': boostUntil != null ? Timestamp.fromDate(boostUntil!) : null,
    };
  }

  Map<String,dynamic> toEditableJson() {
    final data = toJson();
    return {for (final key in const ['name','description','price','imageUrl','images','category','brand','city','sizes','colors','isInStock','tags','currency','condition','attributes','locationSource','locationLat','locationLng']) key: data[key]};
  }

  factory Product.fromJson(Map<String, dynamic> json) {
    double parsePrice(dynamic value) {
      if (value is num) return value.toDouble();
      if (value is String) {
        return double.tryParse(value.replaceAll(',', '.')) ?? 0;
      }
      return 0;
    }

    DateTime? parseNullableDate(dynamic value) {
      if (value == null) return null;
      if (value is Timestamp) return value.toDate();
      if (value is DateTime) return value;
      if (value is String && value.isNotEmpty) {
        return DateTime.tryParse(value);
      }
      return null;
    }

    return Product(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String,
      price: parsePrice(json['price']),
      imageUrl: json['imageUrl'] as String,
      images: List<String>.from(json['images'] as List),
      category: json['category'] as String? ?? '',
      brand: json['brand'] as String,
      city: json['city'] as String? ?? 'Unknown',
      sizes: List<String>.from(json['sizes'] as List),
      colors: List<String>.from(json['colors'] as List),
      rating: (json['rating'] as num).toDouble(),
      reviewCount: json['reviewCount'] as int,
      isInStock: json['isInStock'] as bool,
      isFavorite: json['isFavorite'] as bool? ?? false,
      isLiked: json['isLiked'] as bool? ?? false,
      tags: List<String>.from(json['tags'] as List),
      savedBy: (json['savedBy'] as List<dynamic>?)?.cast<String>() ??
          (json['likedBy'] as List<dynamic>?)?.cast<String>() ??
          const [],
      likedBy: (json['likedBy'] as List<dynamic>?)?.cast<String>() ?? const [],
      likeCount: (json['likeCount'] as num?)?.toInt() ??
          ((json['likedBy'] as List<dynamic>?)?.length ?? 0),
      sellerId: json['sellerId'] as String?,
      sellerName: json['sellerName'] as String?,
      sellerAvatar: json['sellerAvatar'] as String?,
      createdAt: parseNullableDate(json['createdAt']),
      expiresAt: parseNullableDate(json['expiresAt']),
      viewCount: json['viewCount'] as int? ?? 0,
      currency: (json['currency'] as String?) ?? 'USD',
      condition: (json['condition'] as String?) ?? 'used',
      locationSource: json['locationSource'] as String?,
      locationLat: (json['locationLat'] as num?)?.toDouble(),
      locationLng: (json['locationLng'] as num?)?.toDouble(),
      attributes:
          Map<String, dynamic>.from(json['attributes'] as Map? ?? const {}),
      relevanceScore: (json['relevanceScore'] as num?)?.toDouble() ?? 50,
      freshnessScore: (json['freshnessScore'] as num?)?.toDouble() ?? 100,
      qualityScore: (json['qualityScore'] as num?)?.toDouble() ?? 0,
      engagementScore: (json['engagementScore'] as num?)?.toDouble() ?? 0,
      ratingScore: (json['ratingScore'] as num?)?.toDouble() ?? 0,
      discoverScore: (json['discoverScore'] as num?)?.toDouble() ?? 0,
      isBoosted: json['isBoosted'] as bool? ?? false,
      boostUntil: parseNullableDate(json['boostUntil']),
    );
  }
}
