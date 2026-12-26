import 'package:cloud_firestore/cloud_firestore.dart';

class Service {
  final String? categoryId;
  final String id;
  final String ownerId;
  final List<String> images; // Up to 3 images
  final String title;
  final String description;
  final String name; // Service provider name
  final String city;
  final int age;
  final int experienceYears; // Years of experience
  final String contact; // Phone number
  final bool hasTeam; // Has a team for work
  final bool hasCar; // Has a car
  final String salary; // Salary amount or "حسب الاتفاق" (by agreement)
  final String? locationSource;
  final double? locationLat;
  final double? locationLng;
  final String? discoverThumbUrl;
  final DateTime postedAt;
  bool isFavorite;
  bool isLiked;
  final List<String> savedBy;
  final List<String> likedBy;
  final int likeCount;
  final int viewCount;
  final double relevanceScore;
  final double freshnessScore;
  final double qualityScore;
  final double engagementScore;
  final double ratingScore;
  final double discoverScore;
  final bool isBoosted;
  final DateTime? boostUntil;

  Service({
    this.categoryId,
    required this.id,
    required this.ownerId,
    required this.images,
    required this.title,
    required this.description,
    required this.name,
    required this.city,
    required this.age,
    required this.experienceYears,
    required this.contact,
    required this.hasTeam,
    required this.hasCar,
    required this.salary,
    this.locationSource,
    this.locationLat,
    this.locationLng,
    this.discoverThumbUrl,
    required this.postedAt,
    this.isFavorite = false,
    this.isLiked = false,
    this.savedBy = const [],
    this.likedBy = const [],
    this.likeCount = 0,
    this.viewCount = 0,
    this.relevanceScore = 50,
    this.freshnessScore = 100,
    this.qualityScore = 0,
    this.engagementScore = 0,
    this.ratingScore = 0,
    this.discoverScore = 0,
    this.isBoosted = false,
    this.boostUntil,
  });

  factory Service.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(dynamic value, {DateTime? fallback}) {
      if (value == null) return fallback ?? DateTime.now();
      if (value is Timestamp) return value.toDate();
      if (value is DateTime) return value;
      if (value is String && value.isNotEmpty) {
        return DateTime.tryParse(value) ?? (fallback ?? DateTime.now());
      }
      return fallback ?? DateTime.now();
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

    return Service(
      id: json['id'] as String,
      categoryId: json['categoryId'] as String?,
      ownerId: json['ownerId'] as String? ?? '',
      images: (json['images'] as List<dynamic>?)?.cast<String>() ?? [],
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      name: json['name'] as String? ?? '',
      city: json['city'] as String? ?? '',
      age: (json['age'] as num?)?.toInt() ?? 0,
      experienceYears: (json['experienceYears'] as num?)?.toInt() ?? 0,
      contact: json['contact'] as String? ?? '',
      hasTeam: json['hasTeam'] as bool? ?? false,
      hasCar: json['hasCar'] as bool? ?? false,
      salary: json['salary'] as String? ?? '',
      locationSource: json['locationSource'] as String?,
      locationLat: (json['locationLat'] as num?)?.toDouble(),
      locationLng: (json['locationLng'] as num?)?.toDouble(),
      discoverThumbUrl: json['discoverThumbUrl'] as String?,
      postedAt: parseDate(json['postedAt']),
      isFavorite: json['isFavorite'] as bool? ?? false,
      isLiked: json['isLiked'] as bool? ?? false,
      savedBy:
          (json['savedBy'] as List<dynamic>?)?.cast<String>() ??
          (json['likedBy'] as List<dynamic>?)?.cast<String>() ??
          const [],
      likedBy: (json['likedBy'] as List<dynamic>?)?.cast<String>() ?? const [],
      likeCount:
          (json['likeCount'] as num?)?.toInt() ??
          ((json['likedBy'] as List<dynamic>?)?.length ?? 0),
      viewCount: json['viewCount'] as int? ?? 0,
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

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'categoryId': categoryId,
      'ownerId': ownerId,
      'images': images,
      'title': title,
      'description': description,
      'name': name,
      'city': city,
      'age': age,
      'experienceYears': experienceYears,
      'contact': contact,
      'hasTeam': hasTeam,
      'hasCar': hasCar,
      'salary': salary,
      'locationSource': locationSource,
      'locationLat': locationLat,
      'locationLng': locationLng,
      'discoverThumbUrl': discoverThumbUrl,
      'postedAt': postedAt.toIso8601String(),
      'isFavorite': isFavorite,
      'isLiked': isLiked,
      'savedBy': savedBy,
      'likedBy': likedBy,
      'likeCount': likeCount,
      'viewCount': viewCount,
      'relevanceScore': relevanceScore,
      'freshnessScore': freshnessScore,
      'qualityScore': qualityScore,
      'engagementScore': engagementScore,
      'ratingScore': ratingScore,
      'discoverScore': discoverScore,
      'isBoosted': isBoosted,
      'boostUntil': boostUntil?.toIso8601String(),
    };
  }

  Service copyWith({
    String? categoryId,
    String? id,
    String? ownerId,
    List<String>? images,
    String? title,
    String? description,
    String? name,
    String? city,
    int? age,
    int? experienceYears,
    String? contact,
    bool? hasTeam,
    bool? hasCar,
    String? salary,
    String? locationSource,
    double? locationLat,
    double? locationLng,
    String? discoverThumbUrl,
    DateTime? postedAt,
    bool? isFavorite,
    bool? isLiked,
    List<String>? savedBy,
    List<String>? likedBy,
    int? likeCount,
    int? viewCount,
    double? relevanceScore,
    double? freshnessScore,
    double? qualityScore,
    double? engagementScore,
    double? ratingScore,
    double? discoverScore,
    bool? isBoosted,
    DateTime? boostUntil,
  }) {
    return Service(
      categoryId: categoryId ?? this.categoryId,
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      images: images ?? this.images,
      title: title ?? this.title,
      description: description ?? this.description,
      name: name ?? this.name,
      city: city ?? this.city,
      age: age ?? this.age,
      experienceYears: experienceYears ?? this.experienceYears,
      contact: contact ?? this.contact,
      hasTeam: hasTeam ?? this.hasTeam,
      hasCar: hasCar ?? this.hasCar,
      salary: salary ?? this.salary,
      locationSource: locationSource ?? this.locationSource,
      locationLat: locationLat ?? this.locationLat,
      locationLng: locationLng ?? this.locationLng,
      discoverThumbUrl: discoverThumbUrl ?? this.discoverThumbUrl,
      postedAt: postedAt ?? this.postedAt,
      isFavorite: isFavorite ?? this.isFavorite,
      isLiked: isLiked ?? this.isLiked,
      savedBy: savedBy ?? this.savedBy,
      likedBy: likedBy ?? this.likedBy,
      likeCount: likeCount ?? this.likeCount,
      viewCount: viewCount ?? this.viewCount,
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
}
