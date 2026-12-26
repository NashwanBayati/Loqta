import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The only externally supported listing paths. IDs never contain separators.
class ListingLink {
  const ListingLink._(this.collection, this.id);
  static const host = 'loqta-site.pages.dev';
  static final _idPattern = RegExp(r'^[A-Za-z0-9_-]{1,150}$');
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

/// Public data in marketplace v2 is marked by interactionVersion==2.
/// Do not expose out-of-stock products through public listing URLs. Services
/// currently have no expiry field; honor one if it is provided in future.
bool isPublicListing(Map<String, dynamic> raw, {DateTime? now}) {
  if (raw['interactionVersion'] != 2 || raw['isInStock'] == false) return false;
  final expiry = raw['expiresAt'];
  if (expiry == null) return true;
  final DateTime? date = switch (expiry) {
    Timestamp value => value.toDate(),
    DateTime value => value,
    String value => DateTime.tryParse(value),
    _ => null,
  };
  return date != null && date.isAfter(now ?? DateTime.now());
}

String listingShareText({
  required ListingLink link,
  required String title,
  required String price,
  required String city,
  required bool arabic,
}) {
  // Put the canonical URL on its own final line for share receivers and
  // avoid allowing embedded multiline text to obscure its destination.
  String singleLine(String value) => value.replaceAll(RegExp(r'\s+'), ' ').trim();
  String fallback(String value, String replacement) =>
      singleLine(value).isEmpty ? replacement : singleLine(value);
  return [
    fallback(title, arabic ? 'إعلان على لگطة' : 'Listing on LOQTA'),
    '${arabic ? 'السعر' : 'Price'}: ${fallback(price, arabic ? 'غير محدد' : 'Not specified')}',
    '${arabic ? 'المحافظة' : 'Governorate'}: ${fallback(city, arabic ? 'غير محددة' : 'Not specified')}',
    link.uri.toString(),
  ].join('\n');
}

/// A native platform share sheet on Android/iOS; a clear copy fallback on
/// web/desktop. No direct social posting, external redirects or extra SDKs.
class ListingShare {
  static const channel = MethodChannel('com.loqta.nba_markt/listing_share');

  /// Returns true only if text was copied instead of opening the share sheet.
  static Future<bool> share(String text) async {
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      try {
        await channel.invokeMethod<void>('share', {'text': text});
        return false;
      } on MissingPluginException {
        // Desktop debug/test builds without native registration.
      } on PlatformException {
        // OS share sheet unavailable; the user can still paste the link.
      }
    }
    await Clipboard.setData(ClipboardData(text: text));
    return true;
  }
}
