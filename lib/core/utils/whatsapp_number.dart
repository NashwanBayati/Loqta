part 'whatsapp_regions.dart';

class PhoneRegion {
  final String iso, code, arabicName, englishName, trunk, pattern;
  final List<int> lengths;
  const PhoneRegion(this.iso, this.code, this.arabicName, this.englishName,
      this.trunk, this.pattern, this.lengths);

  String label(bool arabic) => '${arabic ? arabicName : englishName} (+$code)';
  bool accepts(String national) =>
      lengths.contains(national.length) &&
      RegExp('^(?:$pattern)\$').hasMatch(national);
}

PhoneRegion phoneRegion(String iso) => phoneRegions.firstWhere(
      (c) => c.iso == iso,
      orElse: () => phoneRegions.firstWhere((c) => c.iso == 'IQ'),
    );

class WhatsAppNumber {
  final PhoneRegion region;
  final String national;
  const WhatsAppNumber(this.region, this.national);
  String get digits => '${region.code}$national';
  String get e164 => '+$digits';
  String get link => 'https://wa.me/$digits';

  static String asciiDigits(String text) => text.runes.map((r) {
    if (r >= 0x660 && r <= 0x669) return String.fromCharCode(48 + r - 0x660);
    if (r >= 0x6f0 && r <= 0x6f9) return String.fromCharCode(48 + r - 0x6f0);
    return String.fromCharCode(r);
  }).join();

  static WhatsAppNumber? parse(String input, {String regionIso = 'IQ'}) {
    var text = asciiDigits(input).trim().replaceAll(RegExp(r'[\s().\-]'), '');
    if (text.startsWith('00')) text = '+${text.substring(2)}';
    if (!RegExp(r'^\+?[0-9]+$').hasMatch(text)) return null;
    final preferred = phoneRegion(regionIso);
    final international = text.startsWith('+');
    final digits = international ? text.substring(1) : text;
    if (digits.length > 15) return null;
    WhatsAppNumber? validate(PhoneRegion region, String national,
        {required bool allowTrunk}) {
      bool valid(String n) => n.isNotEmpty &&
          region.code.length + n.length <= 15 && region.accepts(n);
      // A trunk prefix is not part of an international number, except where
      // national metadata treats the zero as significant (e.g. Italy).
      if (valid(national)) return WhatsAppNumber(region, national);
      if (allowTrunk && region.trunk.isNotEmpty &&
          national.startsWith(region.trunk)) {
        final stripped = national.substring(region.trunk.length);
        if (valid(stripped)) return WhatsAppNumber(region, stripped);
      }
      return null;
    }
    if (!international) {
      final local = validate(preferred, digits, allowTrunk: true);
      if (local != null) return local;
      // Also accept a pasted international number without '+', but only when
      // the country code is the selected country's code.
      if (digits.startsWith(preferred.code)) {
        return validate(preferred, digits.substring(preferred.code.length), allowTrunk: false);
      }
      return null;
    }
    final candidates = [
      preferred,
      ...phoneRegions.where((c) => c.iso != preferred.iso)
    ];
    for (final region in candidates) {
      if (!digits.startsWith(region.code)) continue;
      final value = validate(region, digits.substring(region.code.length), allowTrunk: false);
      if (value != null) return value;
    }
    return null;
  }
}
