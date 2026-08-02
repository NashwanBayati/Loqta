import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../models/product.dart';

class UserProductsProvider extends ChangeNotifier {
  List<Product> _userProducts = [];

  List<Product> get userProducts => _userProducts;

  UserProductsProvider() {
    _loadUserProducts();
  }

  /// Load user products from local storage
  Future<void> _loadUserProducts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final productsJson = prefs.getString('user_products');

      if (productsJson != null) {
        final List<dynamic> decoded = jsonDecode(productsJson);
        _userProducts = decoded.map((e) => _productFromJson(e)).toList();
        notifyListeners();
      }
    } catch (e) {
      print('Error loading user products: $e');
    }
  }

  /// Save user products to local storage
  Future<void> _saveUserProducts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final productsJson = jsonEncode(
        _userProducts.map(_productToJson).toList(),
      );
      await prefs.setString('user_products', productsJson);
    } catch (e) {
      print('Error saving user products: $e');
    }
  }

  /// Add a new product created by user
  Future<void> addProduct(Product product) async {
    _userProducts.add(product);
    await _saveUserProducts();
    notifyListeners();
  }

  /// Remove a product by id
  Future<void> removeProduct(String productId) async {
    _userProducts.removeWhere((p) => p.id == productId);
    await _saveUserProducts();
    notifyListeners();
  }

  /// Update a product
  Future<void> updateProduct(Product product) async {
    final index = _userProducts.indexWhere((p) => p.id == product.id);
    if (index != -1) {
      _userProducts[index] = product;
      await _saveUserProducts();
      notifyListeners();
    }
  }

  /// Clear all user products
  Future<void> clearAllProducts() async {
    _userProducts.clear();
    await _saveUserProducts();
    notifyListeners();
  }

  /// Convert Product to JSON
  Map<String, dynamic> _productToJson(Product product) {
    return {
      'id': product.id,
      'name': product.name,
      'description': product.description,
      'price': product.price,
      'imageUrl': product.imageUrl,
      'images': product.images,
      'category': product.category,
      'brand': product.brand,
      'sizes': product.sizes,
      'colors': product.colors,
      'rating': product.rating,
      'reviewCount': product.reviewCount,
      'isInStock': product.isInStock,
      'isFavorite': product.isFavorite,
      'tags': product.tags,
    };
  }

  /// Convert JSON to Product
  Product _productFromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String,
      price: (json['price'] as num).toDouble(),
      imageUrl: json['imageUrl'] as String,
      images: List<String>.from(json['images'] as List),
      category: json['category'] as String? ?? 'User Products',
      brand: json['brand'] as String? ?? 'My Store',
      city: json['city'] as String? ?? 'Unknown',
      sizes: List<String>.from(json['sizes'] as List? ?? []),
      colors: List<String>.from(json['colors'] as List? ?? []),
      rating: (json['rating'] as num? ?? 0.0).toDouble(),
      reviewCount: json['reviewCount'] as int? ?? 0,
      isInStock: json['isInStock'] as bool? ?? true,
      isFavorite: json['isFavorite'] as bool? ?? false,
      tags: List<String>.from(json['tags'] as List? ?? []),
      sellerId: json['sellerId'] as String?,
      sellerName: json['sellerName'] as String?,
      sellerAvatar: json['sellerAvatar'] as String?,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : null,
      expiresAt: json['expiresAt'] != null
          ? DateTime.parse(json['expiresAt'] as String)
          : null,
    );
  }
}
