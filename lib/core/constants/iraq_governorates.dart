/// محافظات العراق - Iraqi Governorates
/// 18 محافظة عراقية مع الإحداثيات التقريبية
class IraqGovernorate {
  final String nameArabic;
  final String nameEnglish;
  final double centerLat;
  final double centerLng;

  const IraqGovernorate({
    required this.nameArabic,
    required this.nameEnglish,
    required this.centerLat,
    required this.centerLng,
  });
}

/// قائمة المحافظات العراقية الـ 18
class IraqGovernorates {
  static const List<IraqGovernorate> all = [
    IraqGovernorate(
      nameArabic: 'بغداد',
      nameEnglish: 'Baghdad',
      centerLat: 33.3152,
      centerLng: 44.3661,
    ),
    IraqGovernorate(
      nameArabic: 'نينوى',
      nameEnglish: 'Nineveh',
      centerLat: 36.3489,
      centerLng: 43.1450,
    ),
    IraqGovernorate(
      nameArabic: 'البصرة',
      nameEnglish: 'Basra',
      centerLat: 30.5085,
      centerLng: 47.7835,
    ),
    IraqGovernorate(
      nameArabic: 'ذي قار',
      nameEnglish: 'Dhi Qar',
      centerLat: 31.0500,
      centerLng: 46.2667,
    ),
    IraqGovernorate(
      nameArabic: 'الأنبار',
      nameEnglish: 'Al Anbar',
      centerLat: 33.4256,
      centerLng: 43.3075,
    ),
    IraqGovernorate(
      nameArabic: 'ديالى',
      nameEnglish: 'Diyala',
      centerLat: 33.7530,
      centerLng: 44.9317,
    ),
    IraqGovernorate(
      nameArabic: 'كركوك',
      nameEnglish: 'Kirkuk',
      centerLat: 35.4681,
      centerLng: 44.3922,
    ),
    IraqGovernorate(
      nameArabic: 'أربيل',
      nameEnglish: 'Erbil',
      centerLat: 36.1911,
      centerLng: 44.0091,
    ),
    IraqGovernorate(
      nameArabic: 'السليمانية',
      nameEnglish: 'Sulaymaniyah',
      centerLat: 35.5612,
      centerLng: 45.4373,
    ),
    IraqGovernorate(
      nameArabic: 'دهوك',
      nameEnglish: 'Dohuk',
      centerLat: 36.8675,
      centerLng: 42.9533,
    ),
    IraqGovernorate(
      nameArabic: 'بابل',
      nameEnglish: 'Babylon',
      centerLat: 32.4636,
      centerLng: 44.4203,
    ),
    IraqGovernorate(
      nameArabic: 'النجف',
      nameEnglish: 'Najaf',
      centerLat: 31.9966,
      centerLng: 44.3315,
    ),
    IraqGovernorate(
      nameArabic: 'كربلاء',
      nameEnglish: 'Karbala',
      centerLat: 32.6150,
      centerLng: 44.0244,
    ),
    IraqGovernorate(
      nameArabic: 'المثنى',
      nameEnglish: 'Al Muthanna',
      centerLat: 29.9097,
      centerLng: 45.2981,
    ),
    IraqGovernorate(
      nameArabic: 'القادسية',
      nameEnglish: 'Al-Qādisiyyah',
      centerLat: 32.0332,
      centerLng: 45.1320,
    ),
    IraqGovernorate(
      nameArabic: 'واسط',
      nameEnglish: 'Wasit',
      centerLat: 32.4893,
      centerLng: 45.8344,
    ),
    IraqGovernorate(
      nameArabic: 'صلاح الدين',
      nameEnglish: 'Salah ad-Din',
      centerLat: 34.1888,
      centerLng: 43.6793,
    ),
    IraqGovernorate(
      nameArabic: 'ميسان',
      nameEnglish: 'Maysan',
      centerLat: 31.8420,
      centerLng: 47.1459,
    ),
  ];

  /// الحصول على أقرب محافظة بناءً على الإحداثيات
  static IraqGovernorate getNearestGovernorate(double lat, double lng) {
    IraqGovernorate nearest = all[0];
    double minDistance = _calculateDistance(lat, lng, all[0].centerLat, all[0].centerLng);

    for (var governorate in all) {
      double distance = _calculateDistance(lat, lng, governorate.centerLat, governorate.centerLng);
      if (distance < minDistance) {
        minDistance = distance;
        nearest = governorate;
      }
    }

    return nearest;
  }

  /// حساب المسافة بين نقطتين (تقريبي - Haversine)
  static double _calculateDistance(double lat1, double lng1, double lat2, double lng2) {
    const double earthRadius = 6371; // km
    final dLat = _toRadians(lat2 - lat1);
    final dLng = _toRadians(lng2 - lng1);
    
    final a = 
      (dLat / 2).abs() * (dLat / 2).abs() +
      (lat1 * 3.14159 / 180) * (lat2 * 3.14159 / 180) *
      (dLng / 2).abs() * (dLng / 2).abs();
    
    final c = 2 * (a.abs() > 0 ? a.abs() : 0);
    return earthRadius * c;
  }

  static double _toRadians(double degrees) {
    return degrees * 3.14159 / 180;
  }

  /// الحصول على قائمة أسماء المحافظات بالعربية
  static List<String> get arabicNames => all.map((g) => g.nameArabic).toList();
  
  /// البحث عن محافظة بالاسم العربي
  static IraqGovernorate? findByArabicName(String name) {
    try {
      return all.firstWhere((g) => g.nameArabic == name);
    } catch (e) {
      return null;
    }
  }
}

/// يعرض اسم المحافظة بالعربية عند الحاجة، ويحوّل الأسماء الإنجليزية المخزنة.
String localizedIraqCity(String city, {required bool arabic}) {
  if (!arabic) return city;
  for (final g in IraqGovernorates.all) {
    if (g.nameEnglish.toLowerCase() == city.trim().toLowerCase()) {
      return g.nameArabic;
    }
  }
  return city;
}
