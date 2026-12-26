import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/constants/iraq_governorates.dart';

/// Keys match the existing product upload form; Services is the listing type.
enum DiscoverShortcut {
  all(null, Icons.grid_view_rounded, 'الكل', 'All'),
  electronics('electronics', Icons.devices_outlined, 'إلكترونيات', 'Electronics'),
  cars('cars', Icons.directions_car_outlined, 'سيارات', 'Cars'),
  home('home', Icons.chair_outlined, 'منزل', 'Home'),
  services(null, Icons.build_outlined, 'خدمات', 'Services'),
  clothes('clothes', Icons.checkroom_outlined, 'ملابس', 'Clothes'),
  houses('houses', Icons.apartment_outlined, 'عقارات', 'Real Estate'),
  other('other', Icons.category_outlined, 'أخرى', 'Other');

  const DiscoverShortcut(this.productCategory, this.icon, this.arabic, this.english);
  final String? productCategory;
  final IconData icon;
  final String arabic, english;

  bool matches({required bool product, String? category}) {
    if (this == all) return true;
    if (this == services) return !product;
    return product && category?.trim().toLowerCase() == productCategory;
  }
}

/// Compare complete valid coordinates only. Do not invent a GPS position from
/// governorate centers, mix fields belonging to two addresses, or show 0,0.
class DiscoverLocation {
  const DiscoverLocation(this.lat, this.lng);
  final double lat, lng;

  static DiscoverLocation? valid(double? lat, double? lng) {
    if (lat == null || lng == null || !lat.isFinite || !lng.isFinite ||
        lat.abs() > 90 || lng.abs() > 180 || (lat == 0 && lng == 0)) {
      return null;
    }
    return DiscoverLocation(lat, lng);
  }

  double? distanceTo(double? toLat, double? toLng) {
    final other = valid(toLat, toLng);
    if (other == null) return null;
    double radians(double value) => value * math.pi / 180;
    final dLat = radians(other.lat - lat);
    final dLng = radians(other.lng - lng);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(radians(lat)) * math.cos(radians(other.lat)) *
            math.sin(dLng / 2) * math.sin(dLng / 2);
    final clamped = a.clamp(0.0, 1.0).toDouble();
    return 6371 * 2 * math.atan2(math.sqrt(clamped), math.sqrt(1 - clamped));
  }
}

/// Real known distances first; unknown distances stay in existing rank order.
/// Promotions always precede organic results, even in nearby mode.
int compareDiscoverPriority({
  required bool boostedA,
  required bool boostedB,
  required bool nearby,
  required double? distanceA,
  required double? distanceB,
  required double scoreA,
  required double scoreB,
}) {
  if (boostedA != boostedB) return boostedB ? 1 : -1;
  if (nearby) {
    if (distanceA != null && distanceB == null) return -1;
    if (distanceB != null && distanceA == null) return 1;
    if (distanceA != null && distanceB != null) {
      final comparison = distanceA.compareTo(distanceB);
      if (comparison != 0) return comparison;
    }
  }
  return scoreB.compareTo(scoreA);
}

String canonicalDiscoverCity(String raw) {
  final key = raw.trim().toLowerCase();
  const aliases = {
    'anbar': 'al anbar',
    'irbil': 'erbil',
    'misan': 'maysan',
    'mosul': 'nineveh',
    'al-najaf': 'najaf',
    'al najaf': 'najaf',
    'qadisiyyah': 'al-qādisiyyah',
    'al-qadisiyyah': 'al-qādisiyyah',
    'al qadisiyyah': 'al-qādisiyyah',
    'saladin': 'salah ad-din',
    'salah al-din': 'salah ad-din',
    'sulaimani': 'sulaymaniyah',
  };
  final normalized = aliases[key] ?? key;
  for (final city in IraqGovernorates.all) {
    if (normalized == city.nameArabic || normalized == city.nameEnglish.toLowerCase()) {
      return city.nameEnglish.toLowerCase();
    }
  }
  return normalized;
}

class DiscoverQuickControls extends StatelessWidget {
  const DiscoverQuickControls({
    super.key,
    required this.selected,
    required this.onCategory,
    required this.nearby,
    required this.hasSavedLocation,
    required this.city,
    required this.onNearby,
    required this.onCity,
  });

  final DiscoverShortcut selected;
  final ValueChanged<DiscoverShortcut> onCategory;
  final bool nearby, hasSavedLocation;
  final String? city;
  final VoidCallback onNearby, onCity;

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    String tr(String a, String e) => ar ? a : e;
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final teal = dark ? const Color(0xFF80DEEA) : const Color(0xFF116C7A);
    final tealSurface = dark ? const Color(0xFF16383D) : const Color(0xFFE7F5F7);
    final orange = dark ? const Color(0xFFFFB871) : const Color(0xFFBA4A08);
    final orangeSurface = dark ? const Color(0xFF493125) : const Color(0xFFFFF0E3);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 96,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
            itemCount: DiscoverShortcut.values.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, index) {
              final category = DiscoverShortcut.values[index];
              final active = selected == category;
              final label = ar ? category.arabic : category.english;
              return Semantics(
                selected: active,
                button: true,
                label: label,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => onCategory(category),
                  child: SizedBox(
                    width: 68,
                    child: Column(
                      children: [
                        Container(
                          width: 48, height: 48,
                          decoration: BoxDecoration(
                            color: active ? orangeSurface : tealSurface,
                            borderRadius: BorderRadius.circular(14),
                            border: active ? Border.all(color: orange, width: 1.5) : null,
                          ),
                          child: Icon(category.icon, size: 25, color: active ? orange : teal),
                        ),
                        const SizedBox(height: 4),
                        Text(label, maxLines: 2, overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11, height: 1.15,
                            fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                            color: active ? orange : colors.onSurface)),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: DecoratedBox(
            decoration: BoxDecoration(color: tealSurface, borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.location_on_outlined, color: teal, size: 26),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(tr('كل شي قريب عليك', 'Everything nearby'),
                              style: TextStyle(fontWeight: FontWeight.w800, color: teal, fontSize: 17)),
                            if (city != null)
                              Text(city!, style: TextStyle(fontSize: 12, color: teal))
                            else
                              Text(nearby && hasSavedLocation
                                  ? tr('حسب عنوانك المحفوظ', 'Using your saved address')
                                  : tr('اختر موقع العرض أو مدينتك', 'Choose nearby or your city'),
                                style: TextStyle(fontSize: 12, color: teal)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8, runSpacing: 6,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: onNearby,
                        icon: Icon(nearby ? Icons.check : Icons.near_me_outlined, size: 18),
                        label: Text(nearby
                            ? tr('الترتيب الافتراضي', 'Default order')
                            : tr('الأقرب إليك', 'Nearest first')),
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 36)),
                      ),
                      OutlinedButton(
                        onPressed: onCity,
                        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36)),
                        child: Text(city == null
                            ? tr('اختر المدينة', 'Choose city')
                            : tr('تغيير المدينة', 'Change city')),
                      ),
                    ],
                  ),
                  if (nearby)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(hasSavedLocation
                          ? tr('المسافة تقريبية؛ الإعلانات المروّجة تظهر أولاً.', 'Approximate distance; promoted listings appear first.')
                          : tr('حسب المدينة المختارة؛ لن نعرض مسافة غير معروفة.', 'Using the selected city; unknown distances are not shown.'),
                        style: TextStyle(color: teal, fontSize: 11)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
