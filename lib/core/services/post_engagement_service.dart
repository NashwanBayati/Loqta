import 'package:cloud_functions/cloud_functions.dart';

enum EngagementListingKind { product, service }

/// Authoritative state returned by the trusted server transaction.
class PostEngagementResult {
  const PostEngagementResult({
    required this.changed,
    required this.liked,
    required this.saved,
    required this.likeCount,
    required this.viewCount,
  });

  final bool changed;
  final bool liked;
  final bool saved;
  final int likeCount;
  final int viewCount;

  factory PostEngagementResult.fromJson(Map<dynamic, dynamic> data) {
    final likes = data['likeCount'];
    final views = data['viewCount'];
    if (data['changed'] is! bool ||
        data['liked'] is! bool ||
        data['saved'] is! bool ||
        likes is! num ||
        views is! num ||
        !likes.isFinite ||
        !views.isFinite ||
        likes < 0 ||
        views < 0 ||
        likes != likes.toInt() ||
        views != views.toInt()) {
      throw const FormatException('Invalid engagement response');
    }
    return PostEngagementResult(
      changed: data['changed'] as bool,
      liked: data['liked'] as bool,
      saved: data['saved'] as bool,
      likeCount: likes.toInt(),
      viewCount: views.toInt(),
    );
  }
}

/// Explicit desired-state requests prevent stale clients and retries from
/// inverting the user's intention. Never send a caller UID or counters.
class PostEngagementService {
  PostEngagementService({FirebaseFunctions? functions})
      : _functions = functions;
  final FirebaseFunctions? _functions;

  Future<PostEngagementResult> _mutate(
    EngagementListingKind kind,
    String id,
    String action, [
    bool? value,
  ]) async {
    final result = await (_functions ?? FirebaseFunctions.instance)
        .httpsCallable('mutatePostEngagement')
        .call(<String, dynamic>{
      'kind': kind.name,
      'id': id,
      'action': action,
      if (value != null) 'value': value,
    });
    final data = result.data;
    if (data is! Map)
      throw const FormatException('Invalid engagement response');
    return PostEngagementResult.fromJson(data);
  }

  Future<PostEngagementResult> setLiked(
    EngagementListingKind kind,
    String id,
    bool liked,
  ) =>
      _mutate(kind, id, 'like', liked);

  Future<PostEngagementResult> setSaved(
    EngagementListingKind kind,
    String id,
    bool saved,
  ) =>
      _mutate(kind, id, 'save', saved);

  Future<PostEngagementResult> recordView(
    EngagementListingKind kind,
    String id,
  ) =>
      _mutate(kind, id, 'view');

  Future<bool> setFollowing(String sellerId, bool following) async {
    final result = await (_functions ?? FirebaseFunctions.instance)
        .httpsCallable('mutateSellerEngagement')
        .call(<String, dynamic>{
      'sellerId': sellerId,
      'action': 'follow',
      'value': following,
    });
    final data = result.data;
    if (data is! Map ||
        data['following'] is! bool ||
        data['following'] != following) {
      throw const FormatException('Invalid follow response');
    }
    return data['following'] as bool;
  }

  Future<void> setRating(String sellerId, int rating) async {
    if (rating < 1 || rating > 5) throw ArgumentError.value(rating, 'rating');
    await (_functions ?? FirebaseFunctions.instance)
        .httpsCallable('mutateSellerEngagement')
        .call(<String, dynamic>{
      'sellerId': sellerId,
      'action': 'rate',
      'value': rating,
    });
  }
}
