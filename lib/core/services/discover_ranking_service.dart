import 'dart:math' as math;

class DiscoverRankingService {
  static const double _wRelevance = 0.35;
  static const double _wFreshness = 0.25;
  static const double _wQuality = 0.15;
  static const double _wEngagement = 0.15;
  static const double _wRating = 0.10;

  static double clampScore(double value) {
    if (value.isNaN || value.isInfinite) return 0;
    return value.clamp(0, 100).toDouble();
  }

  static double freshnessScore(DateTime createdAt, {int ttlDays = 30}) {
    final ageDays = DateTime.now().difference(createdAt).inDays;
    final normalized = 1 - (ageDays / ttlDays);
    return clampScore(normalized * 100);
  }

  static double qualityScore({
    required int imageCount,
    required String description,
    required bool hasCity,
    required bool hasBrandOrName,
    int filledAttributes = 0,
  }) {
    final imgScore = math.min(imageCount, 4) / 4 * 40;
    final descScore = math.min(description.trim().length, 200) / 200 * 30;
    final cityScore = hasCity ? 10.0 : 0.0;
    final brandScore = hasBrandOrName ? 10.0 : 0.0;
    final attrScore = math.min(filledAttributes, 5) / 5 * 10;
    return clampScore(imgScore + descScore + cityScore + brandScore + attrScore);
  }

  static double engagementScore({
    required int viewCount,
    required int likeCount,
    int savedCount = 0,
    int chatCount = 0,
  }) {
    final views = math.log(viewCount + 1) / math.log(10) * 25;
    final likes = math.log(likeCount + 1) / math.log(10) * 35;
    final saved = math.log(savedCount + 1) / math.log(10) * 25;
    final chats = math.log(chatCount + 1) / math.log(10) * 15;
    return clampScore(views + likes + saved + chats);
  }

  // Bayesian-style trust to avoid 5.0 with only 1 review dominating.
  static double ratingScore({
    required double ratingAvg,
    required int reviewCount,
    double priorMean = 3.8,
    int confidenceReviews = 5,
  }) {
    final clampedRating = ratingAvg.clamp(0, 5).toDouble();
    final trusted = ((reviewCount * clampedRating) +
            (confidenceReviews * priorMean)) /
        (reviewCount + confidenceReviews);
    return clampScore((trusted / 5) * 100);
  }

  static double discoverScore({
    required double relevance,
    required double freshness,
    required double quality,
    required double engagement,
    required double rating,
  }) {
    return clampScore(
      relevance * _wRelevance +
          freshness * _wFreshness +
          quality * _wQuality +
          engagement * _wEngagement +
          rating * _wRating,
    );
  }

  static int countFilledAttributes(Map<String, dynamic>? attributes) {
    if (attributes == null || attributes.isEmpty) return 0;
    int count = 0;
    for (final value in attributes.values) {
      if (value == null) continue;
      if (value is String && value.trim().isEmpty) continue;
      if (value is List && value.isEmpty) continue;
      count++;
    }
    return count;
  }
}
