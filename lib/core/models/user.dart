import 'package:cloud_firestore/cloud_firestore.dart';

/// User model representing authenticated user data stored in Firestore
class AppUser {
  final String userId;
  final String? name;
  final String? email;
  final String? phoneNumber;
  final bool showPhoneNumber;
  final bool hasWhatsApp;
  final String authProvider; // 'email', 'phone', 'google', 'facebook'
  final String? profileImageUrl;
  final DateTime createdAt;
  final DateTime? updatedAt;
  // Home 1: Governorate, optional area, and GPS coordinates
  final String? homeGovernorate1; // المحافظة (e.g., "بغداد")
  final String? homeArea1; // المنطقة/الحي (optional, e.g., "الكاظمية")
  final double? homeAddress1Lat;
  final double? homeAddress1Lng;
  // Home 2: Governorate, optional area, and GPS coordinates
  final String? homeGovernorate2;
  final String? homeArea2;
  final double? homeAddress2Lat;
  final double? homeAddress2Lng;
  // Coins reward system
  final int coins;
  final String? referralCode;
  final String? referredBy;
  final bool isAdmin;

  AppUser({
    required this.userId,
    this.name,
    this.email,
    this.phoneNumber,
    this.showPhoneNumber = false,
    this.hasWhatsApp = false,
    required this.authProvider,
    this.profileImageUrl,
    required this.createdAt,
    this.updatedAt,
    this.homeGovernorate1,
    this.homeArea1,
    this.homeAddress1Lat,
    this.homeAddress1Lng,
    this.homeGovernorate2,
    this.homeArea2,
    this.homeAddress2Lat,
    this.homeAddress2Lng,
    this.coins = 0,
    this.referralCode,
    this.referredBy,
    this.isAdmin = false,
  });

  /// Convert AppUser to Firestore document JSON
  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'name': name,
      'email': email,
      'phoneNumber': phoneNumber,
      'showPhoneNumber': showPhoneNumber,
      'hasWhatsApp': hasWhatsApp,
      'authProvider': authProvider,
      'profileImageUrl': profileImageUrl,
      'createdAt': createdAt,
      'updatedAt': updatedAt ?? DateTime.now(),
      'homeGovernorate1': homeGovernorate1,
      'homeArea1': homeArea1,
      'homeAddress1Lat': homeAddress1Lat,
      'homeAddress1Lng': homeAddress1Lng,
      'homeGovernorate2': homeGovernorate2,
      'homeArea2': homeArea2,
      'homeAddress2Lat': homeAddress2Lat,
      'homeAddress2Lng': homeAddress2Lng,
      'coins': coins,
      'referralCode': referralCode,
      'referredBy': referredBy,
      'isAdmin': isAdmin,
    };
  }

  static DateTime? _date(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  /// Create AppUser from Firestore document
  factory AppUser.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return AppUser(
      userId: doc.id,
      name: data['name'],
      email: data['email'],
      phoneNumber: data['phoneNumber'],
      showPhoneNumber: data['showPhoneNumber'] ?? false,
      hasWhatsApp: data['hasWhatsApp'] ?? false,
      authProvider: data['authProvider'] ?? 'email',
      profileImageUrl: data['profileImageUrl'],
      createdAt: _date(data['createdAt']) ?? DateTime.now(),
      updatedAt: _date(data['updatedAt']),
      homeGovernorate1: data['homeGovernorate1'],
      homeArea1: data['homeArea1'],
      homeAddress1Lat: data['homeAddress1Lat']?.toDouble(),
      homeAddress1Lng: data['homeAddress1Lng']?.toDouble(),
      homeGovernorate2: data['homeGovernorate2'],
      homeArea2: data['homeArea2'],
      homeAddress2Lat: data['homeAddress2Lat']?.toDouble(),
      homeAddress2Lng: data['homeAddress2Lng']?.toDouble(),
      coins: (data['coins'] as num?)?.toInt() ?? 0,
      referralCode: data['referralCode'],
      referredBy: data['referredBy'],
      isAdmin: data['isAdmin'] == true,
    );
  }

  /// Create AppUser from JSON (e.g., from API)
  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      userId: json['userId'] ?? '',
      name: json['name'],
      email: json['email'],
      phoneNumber: json['phoneNumber'],
      showPhoneNumber: json['showPhoneNumber'] ?? false,
      hasWhatsApp: json['hasWhatsApp'] ?? false,
      authProvider: json['authProvider'] ?? 'email',
      profileImageUrl: json['profileImageUrl'],
      createdAt: json['createdAt'] is DateTime
          ? json['createdAt']
          : DateTime.parse(json['createdAt'] ?? DateTime.now().toString()),
      updatedAt: json['updatedAt'] is DateTime
          ? json['updatedAt']
          : json['updatedAt'] != null
              ? DateTime.parse(json['updatedAt'])
              : null,
    );
  }

  /// Copy with method for immutability
  AppUser copyWith({
    String? userId,
    String? name,
    String? email,
    String? phoneNumber,
    String? authProvider,
    String? profileImageUrl,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? homeGovernorate1,
    String? homeArea1,
    double? homeAddress1Lat,
    double? homeAddress1Lng,
    String? homeGovernorate2,
    String? homeArea2,
    double? homeAddress2Lat,
    double? homeAddress2Lng,
    int? coins,
    String? referralCode,
    String? referredBy,
    bool? hasWhatsApp,
    bool? showPhoneNumber,
    bool? isAdmin,
  }) {
    return AppUser(
      userId: userId ?? this.userId,
      name: name ?? this.name,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      authProvider: authProvider ?? this.authProvider,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      homeGovernorate1: homeGovernorate1 ?? this.homeGovernorate1,
      homeArea1: homeArea1 ?? this.homeArea1,
      homeAddress1Lat: homeAddress1Lat ?? this.homeAddress1Lat,
      homeAddress1Lng: homeAddress1Lng ?? this.homeAddress1Lng,
      homeGovernorate2: homeGovernorate2 ?? this.homeGovernorate2,
      homeArea2: homeArea2 ?? this.homeArea2,
      homeAddress2Lat: homeAddress2Lat ?? this.homeAddress2Lat,
      homeAddress2Lng: homeAddress2Lng ?? this.homeAddress2Lng,
      coins: coins ?? this.coins,
      referralCode: referralCode ?? this.referralCode,
      referredBy: referredBy ?? this.referredBy,
      hasWhatsApp: hasWhatsApp ?? this.hasWhatsApp,
      showPhoneNumber: showPhoneNumber ?? this.showPhoneNumber,
      isAdmin: isAdmin ?? this.isAdmin,
    );
  }

  @override
  String toString() =>
      'AppUser(userId: $userId, provider: $authProvider)';
}
