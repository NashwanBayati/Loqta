import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/models/product.dart';

void main() {
  group('Product date serialization', () {
    test('stores expiresAt as Timestamp for Firestore compatibility', () {
      final expiresAt = DateTime.utc(2026, 8, 2, 12, 30);
      final product = Product(
        id: 'p1',
        name: 'Test',
        description: 'desc',
        price: 10,
        imageUrl: '',
        images: const [],
        category: 'other',
        brand: 'Test',
        city: 'Baghdad',
        sizes: const [],
        colors: const [],
        rating: 0,
        reviewCount: 0,
        isInStock: true,
        isFavorite: false,
        tags: const [],
        createdAt: DateTime.utc(2026, 8, 1),
        expiresAt: expiresAt,
      );

      final json = product.toJson();

      expect(json['createdAt'], isA<Timestamp>());
      expect(json['expiresAt'], isA<Timestamp>());
      expect(
          (json['expiresAt'] as Timestamp).toDate().toUtc(), expiresAt.toUtc());
    });
  });
}
