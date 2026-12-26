import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../constants/iraq_governorates.dart';

/// Only enable after the canonical link site's real listing routes are
/// deployed and verified. Do not generate links to the old demo homepage.
const publicListingLinksEnabled =
    bool.fromEnvironment('LOQTA_PUBLIC_LISTING_LINKS', defaultValue: false);

/// The only externally supported listing paths. IDs never contain separators.
class ListingLink {
  const ListingLink._(this.collection, this.id);
  static const host = 'loqta-site.pages.dev';
  static final _idPattern = RegExp(r'^[A-Za-z0-9_-]{1,128}$');
  final String collection, id;

  static ListingLink? fromCollection(String collection, String id) {
    if ((collection != 'products' && collection != 'services') ||
        !_idPattern.hasMatch(id)) {
      return null;
    }
    return ListingLink._(collection, id);
  }

  static ListingLink? parse(Uri uri) {
    if (uri.userInfo.isNotEmpty || uri.hasPort || uri.hasFragment) return null;
    if (uri.scheme == 'https' && uri.host == host) {
      // Comparing the encoded path as well rejects ambiguous escaped IDs,
      // additional path separators and noncanonical route names.
      final segments = uri.pathSegments;
      if (segments.length != 2) return null;
      final collection = switch (segments.first) {
        'p' => 'products',
        's' => 'services',
        _ => null,
      };
      if (collection == null) return null;
      final link = fromCollection(collection, segments.last);
      return link != null && uri.path == link.uri.path ? link : null;
    }
    // Preserve existing legacy links and add a service equivalent for the
    // website's explicit "Open app" button. Never use these for sharing.
    if (uri.scheme == 'nbamarkt' && !uri.hasQuery) {
      if (uri.pathSegments.length != 1) return null;
      final collection = switch (uri.host) {
        'product' => 'products',
        'service' => 'services',
        _ => null,
      };
      if (collection == null) return null;
      final link = fromCollection(collection, uri.pathSegments.single);
      return link != null && uri.path == '/${link.id}' ? link : null;
    }
    return null;
  }

  bool get isService => collection == 'services';
  String get routeName => isService ? '/service' : '/product';
  Uri get uri => Uri.https(host, '/${isService ? 's' : 'p'}/$id');
}

/// Current original app stores active public listings in products/services,
/// including legacy listings whose date is a String, not the V2 marker.
DateTime? listingExpiry(dynamic expiry) {
  if (expiry is Timestamp) return expiry.toDate();
  if (expiry is DateTime) return expiry;
  if (expiry is String && expiry.trim().isNotEmpty) {
    final date = DateTime.tryParse(expiry.trim());
    return date;
  }
  return null;
}

bool isPublicListing(ListingLink link, Map<String, dynamic> raw,
    {DateTime? now}) {
  final id = raw['id'];
  final title = raw[link.isService ? 'title' : 'name'];
  if ((id != null && id != link.id) ||
      title is! String ||
      title.trim().isEmpty ||
      raw['isInStock'] == false) return false;
  final expiry = raw['expiresAt'];
  if (expiry == null) return true;
  final date = listingExpiry(expiry);
  return date != null && date.isAfter(now ?? DateTime.now());
}

/// Share exact amount, not the Discover card's rounded amount or a fixed USD suffix.
String productSharePrice(num amount, String currency, {required bool arabic}) {
  final unit = switch (currency.trim().toUpperCase()) {
    'IQD' => arabic ? 'د.ع' : 'IQD',
    'USD' => arabic ? 'دولار' : 'USD',
    _ => arabic ? '(العملة غير محددة)' : '(currency unspecified)',
  };
  if (!amount.isFinite || amount < 0)
    return arabic ? 'غير محدد' : 'Not specified';
  return '${NumberFormat('#,##0.##', 'en').format(amount)} $unit';
}

/// The original service publish form's salary box explicitly uses IQD.
/// Honor an explicit legacy currency suffix/prefix instead of relabeling USD.
String serviceSharePrice(String salary, {required bool arabic}) {
  final raw = salary
      .trim()
      .replaceAllMapped(RegExp('[٠-٩۰-۹]'), (m) {
        final code = m[0]!.codeUnitAt(0);
        return (code - (code <= 0x669 ? 0x660 : 0x6f0)).toString();
      })
      .replaceAll('٬', ',')
      .replaceAll('٫', '.');
  if (RegExp(r'^(حسب الاتفاق|negotiable|by agreement)$', caseSensitive: false)
      .hasMatch(raw)) {
    return arabic ? 'حسب الاتفاق' : 'By agreement';
  }
  final number = r'(?:\d+|\d{1,3}(?:,\d{3})+)(?:\.\d+)?';
  final units = r'IQD|USD|\$|د\.?\s*ع\.?|دينار(?: عراقي)?|دولار(?: أمريكي)?';
  final a = RegExp('^($number)(?:\\s*($units))?\$', caseSensitive: false)
      .firstMatch(raw);
  final b =
      RegExp('^($units)\\s*($number)\$', caseSensitive: false).firstMatch(raw);
  final numeric = a?.group(1) ?? b?.group(2);
  if (numeric == null) return arabic ? 'غير محدد' : 'Not specified';
  final value = double.tryParse(numeric.replaceAll(',', ''));
  final unit = a?.group(2) ?? b?.group(1) ?? 'IQD';
  if (value == null || !value.isFinite || value < 0)
    return arabic ? 'غير محدد' : 'Not specified';
  final currency =
      RegExp(r'^(USD|\$|دولار)', caseSensitive: false).hasMatch(unit)
          ? 'USD'
          : 'IQD';
  return productSharePrice(value, currency, arabic: arabic);
}

/// Prepare external share payloads only. The user explicitly performs the
/// actual Facebook/WhatsApp post in that app/site.
Uri listingFacebookUrl(ListingLink link) => Uri.https(
    'www.facebook.com', '/sharer/sharer.php', {'u': link.uri.toString()});
Uri listingWhatsAppUrl(String text) => Uri.https('wa.me', '/', {'text': text});

String shareGovernorate(String city, {required bool arabic}) {
  final raw = city.trim().toLowerCase();
  for (final g in IraqGovernorates.all) {
    if (g.nameEnglish.toLowerCase() == raw || g.nameArabic == raw) {
      return arabic ? g.nameArabic : g.nameEnglish;
    }
  }
  if (raw == 'mosul' || raw == 'الموصل') return arabic ? 'الموصل' : 'Mosul';
  if (raw == 'iraq' || raw == 'العراق') return arabic ? 'العراق' : 'Iraq';
  return arabic ? 'غير محددة' : 'Not specified';
}

String listingShareText({
  required ListingLink link,
  required String title,
  required String price,
  required String city,
  required bool arabic,
  bool includeLink = true,
}) {
  // Put the canonical URL on its own final line for share receivers and
  // avoid allowing embedded multiline text to obscure its destination.
  String singleLine(String value) => value
      .replaceAll(
          RegExp(r'[\u0000-\u001f\u007f\u202a-\u202e\u2066-\u2069]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  String safePublic(String value) => singleLine(value)
      .replaceAll(RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'),
          arabic ? '[بيانات اتصال]' : '[contact details]')
      .replaceAll(RegExp(r'\+?[0-9٠-٩۰-۹](?:[\s().-]*[0-9٠-٩۰-۹]){8,}'),
          arabic ? '[بيانات اتصال]' : '[contact details]');
  String fallback(String value, String replacement) =>
      singleLine(value).isEmpty ? replacement : singleLine(value);
  return [
    fallback(safePublic(title), arabic ? 'إعلان على لگطة' : 'Listing on LOQTA'),
    '${arabic ? 'السعر' : 'Price'}: ${fallback(price, arabic ? 'غير محدد' : 'Not specified')}',
    '${arabic ? 'المحافظة' : 'Governorate'}: ${fallback(shareGovernorate(city, arabic: arabic), arabic ? 'غير محددة' : 'Not specified')}',
    if (includeLink) link.uri.toString(),
  ].join('\n');
}
