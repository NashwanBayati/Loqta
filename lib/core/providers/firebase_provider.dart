import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/address.dart';
import '../models/category.dart' as models;
import '../models/product.dart';
import '../models/review.dart';
import '../services/auth_service_base.dart';
import '../services/firebase_database_service.dart';

class FirebaseProvider extends ChangeNotifier {
  final AuthServiceBase _authService;
  final FirebaseDatabaseService _databaseService;

  FirebaseProvider({
    required AuthServiceBase authService,
    required FirebaseDatabaseService databaseService,
  })  : _authService = authService,
        _databaseService = databaseService {
    _authService.addListener(_onAuthStateChanged);
  }

  bool get isAuthenticated => _authService.isAuthenticated;
  bool get isAuthLoading => _authService.isLoading;
  // Database getters
  bool get isDatabaseLoading => _databaseService.isLoading;

  // Auth getters
  User? get user => _authService.user;

  // Address management
  Future<void> addAddress(Address address) async {
    if (user != null) {
      await _databaseService.addAddress(user!.uid, address);
      notifyListeners();
    }
  }

  // Orders management
  Future<void> addOrder(Map<String, dynamic> orderData) async {
    if (user != null) {
      await _databaseService.addOrder(user!.uid, orderData);
      notifyListeners();
    }
  }

  // Reviews management
  Future<void> addReview(Review review) async {
    if (user != null) {
      await _databaseService.addReview(user!.uid, review);
      notifyListeners();
    }
  }

  // Cart operations
  Future<void> addToCart(String productId, int quantity) async {
    if (user != null) {
      await _databaseService.addToCart(user!.uid, productId, quantity);
      notifyListeners();
    }
  }

  Future<void> deleteAddress(String addressId) async {
    if (user != null) {
      await _databaseService.deleteAddress(user!.uid, addressId);
      notifyListeners();
    }
  }

  Future<void> deleteReview(String reviewId, String productId) async {
    if (user != null) {
      await _databaseService.deleteReview(user!.uid, reviewId, productId);
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _authService.removeListener(_onAuthStateChanged);
    super.dispose();
  }

  Future<List<models.Category>> getCategories() async {
    return await _databaseService.getCategories();
  }

  // Database methods
  Stream<List<models.Category>> getCategoriesStream() {
    return _databaseService.getCategoriesStream();
  }

  // Database status methods
  Future<Map<String, dynamic>> getDatabaseStatus() async {
    try {
      final categories = await _databaseService.getCategories();
      final products = await _databaseService.getProducts();

      return {
        'categories': {
          'count': categories.length,
          'hasData': categories.isNotEmpty,
        },
        'products': {
          'count': products.length,
          'hasData': products.isNotEmpty,
        },
        'lastChecked': DateTime.now().toIso8601String(),
        'isConnected': true,
      };
    } catch (e) {
      return {
        'categories': {
          'count': 0,
          'hasData': false,
        },
        'products': {
          'count': 0,
          'hasData': false,
        },
        'lastChecked': DateTime.now().toIso8601String(),
        'isConnected': false,
        'error': e.toString(),
      };
    }
  }

  Future<Product?> getProductById(String productId) async {
    return await _databaseService.getProductById(productId);
  }

  Future<List<Review>> getProductReviews(String productId) async {
    return await _databaseService.getProductReviews(productId);
  }

  Future<List<Product>> getProducts() async {
    return await _databaseService.getProducts();
  }

  Future<List<Product>> getProductsByCategory(String categoryId) async {
    return await _databaseService.getProductsByCategory(categoryId);
  }

  Stream<List<Product>> getProductsByCategoryStream(String categoryId) {
    return _databaseService.getProductsByCategoryStream(categoryId);
  }

  Stream<List<Product>> getProductsStream() {
    return _databaseService.getProductsStream();
  }

  Future<List<Address>> getUserAddresses() async {
    if (user != null) {
      return await _databaseService.getUserAddresses(user!.uid);
    }
    return [];
  }

  Future<Map<String, int>> getUserCart() async {
    if (user != null) {
      return await _databaseService.getUserCart(user!.uid);
    }
    return {};
  }

  Future<List<String>> getUserFavorites() async {
    if (user != null) {
      return await _databaseService.getUserFavorites(user!.uid);
    }
    return [];
  }

  Future<List<Map<String, dynamic>>> getUserOrders() async {
    if (user != null) {
      return await _databaseService.getUserOrders(user!.uid);
    }
    return [];
  }

  Future<Map<String, dynamic>?> getUserProfileData() async {
    if (user != null) {
      return await _databaseService.getUserProfile(user!.uid);
    }
    return null;
  }

  Future<List<Review>> getUserReviews() async {
    if (user != null) {
      return await _databaseService.getUserReviews(user!.uid);
    }
    return [];
  }

  Future<void> removeFromCart(String productId) async {
    if (user != null) {
      await _databaseService.removeFromCart(user!.uid, productId);
      notifyListeners();
    }
  }

  Future<void> resetPassword(String email) async {
    await _authService.resetPassword(email);
  }

  Future<List<Product>> searchProducts(String query) async {
    return await _databaseService.searchProducts(query);
  }

  Future<UserCredential?> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    return await _authService.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  Future<void> signOut() async {
    await _authService.signOut();
  }

  // Auth methods
  Future<UserCredential?> signUpWithEmailAndPassword({
    required String email,
    required String password,
    String? displayName,
  }) async {
    return await _authService.signUpWithEmailAndPassword(
      email: email,
      password: password,
      displayName: displayName,
    );
  }

  // User favorites
  Future<void> toggleFavorite(String productId, bool isFavorite) async {
    if (user != null) {
      await _databaseService.toggleFavorite(user!.uid, productId, isFavorite);
      notifyListeners();
    }
  }

  Future<void> updateAddress(Address address) async {
    if (user != null) {
      await _databaseService.updateAddress(user!.uid, address);
      notifyListeners();
    }
  }

  Future<void> updateOrderStatus(String orderId, String status) async {
    if (user != null) {
      await _databaseService.updateOrderStatus(user!.uid, orderId, status);
      notifyListeners();
    }
  }

  Future<void> updateReview(String reviewId, Review updatedReview) async {
    if (user != null) {
      await _databaseService.updateReview(user!.uid, reviewId, updatedReview);
      notifyListeners();
    }
  }

  Future<void> updateUserProfileData(Map<String, dynamic> profileData) async {
    if (user != null) {
      await _databaseService.updateUserProfile(user!.uid, profileData);
      notifyListeners();
    }
  }

  void _onAuthStateChanged() {
    notifyListeners();
  }
}
