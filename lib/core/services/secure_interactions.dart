import 'package:cloud_functions/cloud_functions.dart';

/// Secure endpoint derives identity from Firebase Auth; no caller-provided uid.
class SecureInteractions {
  static Future<Map<String, dynamic>> listing(String collection, String id,
      String action, {bool? active}) async {
    final result = await FirebaseFunctions.instance.httpsCallable('listingInteraction').call({
      'collection': collection, 'id': id, 'action': action,
      if (active != null) 'active': active,
    });
    return Map<String, dynamic>.from(result.data as Map);
  }
  static Future<void> seller(String sellerId, String action, {bool? active, double? rating}) async {
    await FirebaseFunctions.instance.httpsCallable('sellerInteraction').call({
      'sellerId': sellerId, 'action': action,
      if (active != null) 'active': active,
      if (rating != null) 'rating': rating.round(),
    });
  }
}
