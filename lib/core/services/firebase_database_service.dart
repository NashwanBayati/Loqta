import 'dart:async';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/widgets.dart';

import '../models/address.dart';
import '../models/category.dart' as models;
import '../models/product.dart';
import '../models/review.dart';
import 'mock_data_service.dart';

class FirebaseDatabaseService extends ChangeNotifier {
  // Lazily resolved: the Firebase options for this project carry no
  // databaseURL (the app's data lives in Firestore), so touching
  // FirebaseDatabase.instance in a field initializer throws during
  // construction. That made every Provider read of this service — and of
  // FirebaseProvider, which depends on it — throw, blanking the account
  // page and breaking logout. Only resolve the reference when a Realtime
  // Database operation is actually attempted.
  DatabaseReference? _databaseCache;
  Object? _databaseError;

  DatabaseReference get _database {
    final cached = _databaseCache;
    if (cached != null) return cached;
    final error = _databaseError;
    if (error != null) {
      throw StateError('Realtime Database is not available: $error');
    }
    try {
      return _databaseCache = FirebaseDatabase.instance.ref();
    } catch (e) {
      _databaseError = e;
      throw StateError('Realtime Database is not available: $e');
    }
  }

  bool _isLoading = false;

  bool get isLoading => _isLoading;

  // Address management
  Future<void> addAddress(String userId, Address address) async {
    try {
      _setLoading(true);
      await _database
          .child('users')
          .child(userId)
          .child('addresses')
          .child(address.id)
          .set(address.toJson());
    } catch (e) {
      throw Exception('Failed to add address: $e');
    } finally {
      _setLoading(false);
    }
  }

  // Orders management
  Future<void> addOrder(String userId, Map<String, dynamic> orderData) async {
    try {
      _setLoading(true);
      final orderId = DateTime.now().millisecondsSinceEpoch.toString();
      await _database
          .child('users')
          .child(userId)
          .child('orders')
          .child(orderId)
          .set(orderData);
    } catch (e) {
      throw Exception('Failed to add order: $e');
    } finally {
      _setLoading(false);
    }
  }

  // Reviews management
  Future<void> addReview(String userId, Review review) async {
    try {
      _setLoading(true);
      final reviewId = DateTime.now().millisecondsSinceEpoch.toString();
      final reviewData = review.copyWith(id: reviewId).toJson();

      // Add review to product reviews
      await _database
          .child('products')
          .child(review.productId)
          .child('reviews')
          .child(reviewId)
          .set(reviewData);

      // Add review to user's reviews
      await _database
          .child('users')
          .child(userId)
          .child('reviews')
          .child(reviewId)
          .set(reviewData);

      // Update product rating and review count
      await _updateProductRating(review.productId);
    } catch (e) {
      throw Exception('Failed to add review: $e');
    } finally {
      _setLoading(false);
    }
  }

  // Cart operations
  Future<void> addToCart(String userId, String productId, int quantity) async {
    try {
      _setLoading(true);
      await _database
          .child('users')
          .child(userId)
          .child('cart')
          .child(productId)
          .set(quantity);
    } catch (e) {
      throw Exception('Failed to add to cart: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<void> deleteAddress(String userId, String addressId) async {
    try {
      _setLoading(true);
      await _database
          .child('users')
          .child(userId)
          .child('addresses')
          .child(addressId)
          .remove();
    } catch (e) {
      throw Exception('Failed to delete address: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<void> deleteReview(
      String userId, String reviewId, String productId) async {
    try {
      _setLoading(true);

      // Remove review from product reviews
      await _database
          .child('products')
          .child(productId)
          .child('reviews')
          .child(reviewId)
          .remove();

      // Remove review from user's reviews
      await _database
          .child('users')
          .child(userId)
          .child('reviews')
          .child(reviewId)
          .remove();

      // Update product rating and review count
      await _updateProductRating(productId);
    } catch (e) {
      throw Exception('Failed to delete review: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<List<models.Category>> getCategories() async {
    try {
      _setLoading(true);
      final snapshot = await _database.child('categories').get();

      if (snapshot.value == null) {
        // Return static fallback data if database is empty
        return MockDataService.getCategories();
      }

      final Map<dynamic, dynamic> data =
          Map<dynamic, dynamic>.from(snapshot.value as Map);

      if (data.isEmpty) {
        // Return static fallback data if database is empty
        return MockDataService.getCategories();
      }

      return data.entries.map((entry) {
        final categoryData = Map<String, dynamic>.from(entry.value as Map);
        categoryData['id'] = entry.key;

        // Handle nested name structure from Firebase
        if (categoryData['name'] is Map) {
          final nameMap = categoryData['name'] as Map<dynamic, dynamic>;
          // Use English name by default, fallback to Arabic if English not available
          categoryData['name'] = nameMap['en'] ?? nameMap['ar'] ?? 'Unknown';
        }

        // Set default values for missing fields
        categoryData['imageUrl'] =
            categoryData['imageUrl'] ?? 'https://via.placeholder.com/100';
        categoryData['productCount'] = categoryData['productCount'] ?? 0;
        categoryData['isSelected'] = categoryData['isSelected'] ?? false;

        return models.Category.fromJson(categoryData);
      }).toList();
    } catch (e) {
      // Return static fallback data if there's an error
      return MockDataService.getCategories();
    } finally {
      _setLoading(false);
    }
  }

  // Categories
  Stream<List<models.Category>> getCategoriesStream() {
    final DatabaseReference database;
    try {
      database = _database;
    } catch (e) {
      print('Categories stream unavailable: $e');
      return Stream.value(MockDataService.getCategories());
    }
    return database.child('categories').onValue.map((event) {
      try {
        if (event.snapshot.value == null) {
          // Return static fallback data if database is empty
          print('Categories stream: Database is empty, using mock data');
          return MockDataService.getCategories();
        }

        final Map<dynamic, dynamic> data =
            Map<dynamic, dynamic>.from(event.snapshot.value as Map);

        if (data.isEmpty) {
          // Return static fallback data if database is empty
          print('Categories stream: Data is empty, using mock data');
          return MockDataService.getCategories();
        }

        print('Categories stream: Found ${data.length} categories');
        return data.entries.map((entry) {
          final categoryData = Map<String, dynamic>.from(entry.value as Map);
          categoryData['id'] = entry.key;

          // Handle nested name structure from Firebase
          if (categoryData['name'] is Map) {
            final nameMap = categoryData['name'] as Map<String, dynamic>;
            // Use English name by default, fallback to Arabic if English not available
            categoryData['name'] = nameMap['en'] ?? nameMap['ar'] ?? 'Unknown';
          }

          // Set default values for missing fields
          categoryData['imageUrl'] =
              categoryData['imageUrl'] ?? 'https://via.placeholder.com/100';
          categoryData['productCount'] = categoryData['productCount'] ?? 0;
          categoryData['isSelected'] = categoryData['isSelected'] ?? false;

          return models.Category.fromJson(categoryData);
        }).toList();
      } catch (e) {
        print('Categories stream error: $e');
        return MockDataService.getCategories();
      }
    }).handleError((error) {
      print('Categories stream error: $error');
      return MockDataService.getCategories();
    });
  }

  Future<Product?> getProductById(String productId) async {
    try {
      _setLoading(true);
      final snapshot = await _database.child('products').child(productId).get();

      if (snapshot.value == null) return null;

      final productData = Map<String, dynamic>.from(snapshot.value as Map);
      productData['id'] = productId;
      return Product.fromJson(productData);
    } catch (e) {
      throw Exception('Failed to fetch product: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<List<Review>> getProductReviews(String productId) async {
    try {
      // Defer loading state update to avoid setState during build
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _setLoading(true);
      });
      final snapshot = await _database
          .child('products')
          .child(productId)
          .child('reviews')
          .get();

      if (snapshot.value == null) return [];

      final Map<dynamic, dynamic> data =
          Map<dynamic, dynamic>.from(snapshot.value as Map);

      return data.entries.map((entry) {
        final reviewData = Map<String, dynamic>.from(entry.value as Map);
        reviewData['id'] = entry.key;
        return Review.fromJson(reviewData);
      }).toList();
    } catch (e) {
      throw Exception('Failed to fetch product reviews: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<List<Product>> getProducts() async {
    try {
      // Defer loading state update to avoid setState during build
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _setLoading(true);
      });
      final snapshot = await _database.child('products').get();

      if (snapshot.value == null) {
        // Return static fallback data if database is empty
        return MockDataService.getProducts();
      }

      final Map<dynamic, dynamic> data =
          Map<dynamic, dynamic>.from(snapshot.value as Map);

      if (data.isEmpty) {
        // Return static fallback data if database is empty
        return MockDataService.getProducts();
      }

      return data.entries.map((entry) {
        final productData = Map<String, dynamic>.from(entry.value as Map);
        productData['id'] = entry.key;
        return Product.fromJson(productData);
      }).toList();
    } catch (e) {
      // Return static fallback data if there's an error
      return MockDataService.getProducts();
    } finally {
      _setLoading(false);
    }
  }

  Future<List<Product>> getProductsByCategory(String categoryId) async {
    try {
      _setLoading(true);
      final allProducts = await getProducts();

      if (categoryId == '1' || categoryId == 'all') {
        return allProducts;
      }

      final filteredProducts = allProducts
          .where((product) => product.category == categoryId)
          .toList();

      print('Filtering products for category ID: $categoryId');
      print('Total products: ${allProducts.length}');
      print('Filtered products: ${filteredProducts.length}');
      print(
          'Product categories: ${allProducts.map((p) => p.category).toList()}');

      return filteredProducts;
    } catch (e) {
      // Return static fallback data if there's an error
      return MockDataService.getProductsByCategory(categoryId);
    } finally {
      _setLoading(false);
    }
  }

  Stream<List<Product>> getProductsByCategoryStream(String categoryId) {
    final DatabaseReference database;
    try {
      database = _database;
    } catch (e) {
      print('Products stream unavailable: $e');
      return Stream.value(
          MockDataService.getProductsByCategory(categoryId));
    }
    return database.child('products').onValue.map((event) {
      try {
        List<Product> allProducts;

        if (event.snapshot.value == null) {
          // Return static fallback data if database is empty
          print('Products stream: Database is empty, using mock data');
          allProducts = MockDataService.getProducts();
        } else {
          final Map<dynamic, dynamic> data =
              Map<dynamic, dynamic>.from(event.snapshot.value as Map);

          if (data.isEmpty) {
            // Return static fallback data if database is empty
            print('Products stream: Data is empty, using mock data');
            allProducts = MockDataService.getProducts();
          } else {
            print('Products stream: Found ${data.length} products');
            allProducts = data.entries.map((entry) {
              final productData = Map<String, dynamic>.from(entry.value as Map);
              productData['id'] = entry.key;
              return Product.fromJson(productData);
            }).toList();
          }
        }

        if (categoryId == '1' || categoryId == 'all') {
          print(
              'Products stream: Returning all ${allProducts.length} products for category $categoryId');
          return allProducts;
        }

        final filteredProducts = allProducts
            .where((product) =>
                product.category == categoryId || product.category == '1')
            .toList();

        print('Products stream: Filtering for category ID: $categoryId');
        print('Products stream: Total products: ${allProducts.length}');
        print('Products stream: Filtered products: ${filteredProducts.length}');
        print(
            'Products stream: Product categories: ${allProducts.map((p) => p.category).toList()}');

        return filteredProducts;
      } catch (e) {
        print('Products stream error: $e');
        return MockDataService.getProducts();
      }
    }).handleError((error) {
      print('Products stream error: $error');
      return MockDataService.getProducts();
    });
  }

  // Products
  Stream<List<Product>> getProductsStream() {
    final DatabaseReference database;
    try {
      database = _database;
    } catch (e) {
      print('Products stream unavailable: $e');
      return Stream.value(MockDataService.getProducts());
    }
    return database.child('products').onValue.map((event) {
      if (event.snapshot.value == null) {
        // Return static fallback data if database is empty
        return MockDataService.getProducts();
      }

      final Map<dynamic, dynamic> data =
          Map<dynamic, dynamic>.from(event.snapshot.value as Map);

      if (data.isEmpty) {
        // Return static fallback data if database is empty
        return MockDataService.getProducts();
      }

      return data.entries.map((entry) {
        final productData = Map<String, dynamic>.from(entry.value as Map);
        productData['id'] = entry.key;
        return Product.fromJson(productData);
      }).toList();
    });
  }

  Future<List<Address>> getUserAddresses(String userId) async {
    try {
      // Defer loading state update to avoid setState during build
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _setLoading(true);
      });
      final snapshot =
          await _database.child('users').child(userId).child('addresses').get();

      if (snapshot.value == null) return [];

      final Map<dynamic, dynamic> data =
          Map<dynamic, dynamic>.from(snapshot.value as Map);

      return data.entries.map((entry) {
        final addressData = Map<String, dynamic>.from(entry.value as Map);
        addressData['id'] = entry.key;
        return Address.fromJson(addressData);
      }).toList();
    } catch (e) {
      throw Exception('Failed to fetch user addresses: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<Map<String, int>> getUserCart(String userId) async {
    try {
      // Defer loading state update to avoid setState during build
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _setLoading(true);
      });
      final snapshot =
          await _database.child('users').child(userId).child('cart').get();

      if (snapshot.value == null) return {};

      final Map<dynamic, dynamic> data =
          Map<dynamic, dynamic>.from(snapshot.value as Map);

      return data.map((key, value) => MapEntry(key.toString(), value as int));
    } catch (e) {
      throw Exception('Failed to fetch user cart: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<List<String>> getUserFavorites(String userId) async {
    try {
      // Defer loading state update to avoid setState during build
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _setLoading(true);
      });
      final snapshot =
          await _database.child('users').child(userId).child('favorites').get();

      if (snapshot.value == null) return [];

      final Map<dynamic, dynamic> data =
          Map<dynamic, dynamic>.from(snapshot.value as Map);

      return data.entries
          .where((entry) => entry.value == true)
          .map((entry) => entry.key.toString())
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch user favorites: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<List<Map<String, dynamic>>> getUserOrders(String userId) async {
    try {
      // Defer loading state update to avoid setState during build
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _setLoading(true);
      });
      final snapshot =
          await _database.child('users').child(userId).child('orders').get();

      if (snapshot.value == null) return [];

      final Map<dynamic, dynamic> data =
          Map<dynamic, dynamic>.from(snapshot.value as Map);

      return data.entries.map((entry) {
        final orderData = Map<String, dynamic>.from(entry.value as Map);
        orderData['id'] = entry.key;
        return orderData;
      }).toList();
    } catch (e) {
      throw Exception('Failed to fetch user orders: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<Map<String, dynamic>?> getUserProfile(String userId) async {
    try {
      _setLoading(true);
      final snapshot =
          await _database.child('users').child(userId).child('profile').get();

      if (snapshot.value == null) return null;

      return Map<String, dynamic>.from(snapshot.value as Map);
    } catch (e) {
      throw Exception('Failed to fetch user profile: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<List<Review>> getUserReviews(String userId) async {
    try {
      _setLoading(true);
      final snapshot =
          await _database.child('users').child(userId).child('reviews').get();

      if (snapshot.value == null) return [];

      final Map<dynamic, dynamic> data =
          Map<dynamic, dynamic>.from(snapshot.value as Map);

      return data.entries.map((entry) {
        final reviewData = Map<String, dynamic>.from(entry.value as Map);
        reviewData['id'] = entry.key;
        return Review.fromJson(reviewData);
      }).toList();
    } catch (e) {
      throw Exception('Failed to fetch user reviews: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<void> removeFromCart(String userId, String productId) async {
    try {
      _setLoading(true);
      await _database
          .child('users')
          .child(userId)
          .child('cart')
          .child(productId)
          .remove();
    } catch (e) {
      throw Exception('Failed to remove from cart: $e');
    } finally {
      _setLoading(false);
    }
  }

  // Search products
  Future<List<Product>> searchProducts(String query) async {
    try {
      _setLoading(true);
      final allProducts = await getProducts();

      if (query.isEmpty) return allProducts;

      final lowercaseQuery = query.toLowerCase();
      return allProducts
          .where((product) =>
              product.name.toLowerCase().contains(lowercaseQuery) ||
              product.description.toLowerCase().contains(lowercaseQuery) ||
              product.brand.toLowerCase().contains(lowercaseQuery) ||
              product.tags
                  .any((tag) => tag.toLowerCase().contains(lowercaseQuery)))
          .toList();
    } catch (e) {
      // Return static fallback data if there's an error
      return MockDataService.getProducts();
    } finally {
      _setLoading(false);
    }
  }

  // User favorites
  Future<void> toggleFavorite(
      String userId, String productId, bool isFavorite) async {
    try {
      _setLoading(true);
      await _database
          .child('users')
          .child(userId)
          .child('favorites')
          .child(productId)
          .set(isFavorite);
    } catch (e) {
      throw Exception('Failed to toggle favorite: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<void> updateAddress(String userId, Address address) async {
    try {
      _setLoading(true);
      await _database
          .child('users')
          .child(userId)
          .child('addresses')
          .child(address.id)
          .update(address.toJson());
    } catch (e) {
      throw Exception('Failed to update address: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<void> updateOrderStatus(
      String userId, String orderId, String status) async {
    try {
      _setLoading(true);
      await _database
          .child('users')
          .child(userId)
          .child('orders')
          .child(orderId)
          .child('status')
          .set(status);
    } catch (e) {
      throw Exception('Failed to update order status: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<void> updateReview(
      String userId, String reviewId, Review updatedReview) async {
    try {
      _setLoading(true);
      final reviewData = updatedReview.toJson();

      // Update review in product reviews
      await _database
          .child('products')
          .child(updatedReview.productId)
          .child('reviews')
          .child(reviewId)
          .update(reviewData);

      // Update review in user's reviews
      await _database
          .child('users')
          .child(userId)
          .child('reviews')
          .child(reviewId)
          .update(reviewData);

      // Update product rating and review count
      await _updateProductRating(updatedReview.productId);
    } catch (e) {
      throw Exception('Failed to update review: $e');
    } finally {
      _setLoading(false);
    }
  }

  // User profile management
  Future<void> updateUserProfile(
      String userId, Map<String, dynamic> profileData) async {
    try {
      _setLoading(true);
      await _database
          .child('users')
          .child(userId)
          .child('profile')
          .update(profileData);
    } catch (e) {
      throw Exception('Failed to update user profile: $e');
    } finally {
      _setLoading(false);
    }
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  Future<void> _updateProductRating(String productId) async {
    try {
      final reviews = await getProductReviews(productId);

      if (reviews.isEmpty) {
        // No reviews, set default values
        await _database.child('products').child(productId).update({
          'rating': 0.0,
          'reviewCount': 0,
        });
        return;
      }

      // Calculate average rating
      final totalRating =
          reviews.fold<double>(0, (sum, review) => sum + review.rating);
      final averageRating = totalRating / reviews.length;

      // Update product with new rating and review count
      await _database.child('products').child(productId).update({
        'rating': averageRating,
        'reviewCount': reviews.length,
      });
    } catch (e) {
      print('Error updating product rating: $e');
    }
  }
}
