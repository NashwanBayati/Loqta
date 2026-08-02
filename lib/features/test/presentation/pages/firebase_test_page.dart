import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/providers/firebase_provider.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/widgets/custom_button.dart';

class FirebaseTestPage extends StatefulWidget {
  const FirebaseTestPage({Key? key}) : super(key: key);

  @override
  State<FirebaseTestPage> createState() => _FirebaseTestPageState();
}

class _FirebaseTestPageState extends State<FirebaseTestPage> {
  String _testResults = '';
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const CustomAppBar(
        title: 'Firebase Test',
      ),
      body: Consumer<FirebaseProvider>(
        builder: (context, firebaseProvider, child) {
          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Auth Status
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Authentication Status',
                          style: AppTextStyles.titleMedium.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Authenticated: ${firebaseProvider.isAuthenticated}',
                          style: AppTextStyles.bodyMedium,
                        ),
                        if (firebaseProvider.user != null) ...[
                          Text(
                            'User ID: ${firebaseProvider.user!.uid}',
                            style: AppTextStyles.bodySmall,
                          ),
                          Text(
                            'Email: ${firebaseProvider.user!.email}',
                            style: AppTextStyles.bodySmall,
                          ),
                          Text(
                            'Display Name: ${firebaseProvider.user!.displayName ?? 'Not set'}',
                            style: AppTextStyles.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Test Buttons
                CustomButton(
                  text: 'Test Categories',
                  onPressed: _isLoading
                      ? null
                      : () => _testCategories(firebaseProvider),
                ),
                const SizedBox(height: 8),
                CustomButton(
                  text: 'Test Products',
                  onPressed:
                      _isLoading ? null : () => _testProducts(firebaseProvider),
                ),
                const SizedBox(height: 8),
                CustomButton(
                  text: 'Test User Cart',
                  onPressed:
                      _isLoading ? null : () => _testUserCart(firebaseProvider),
                ),
                const SizedBox(height: 8),
                CustomButton(
                  text: 'Test User Favorites',
                  onPressed: _isLoading
                      ? null
                      : () => _testUserFavorites(firebaseProvider),
                ),
                const SizedBox(height: 8),
                CustomButton(
                  text: 'Test User Addresses',
                  onPressed: _isLoading
                      ? null
                      : () => _testUserAddresses(firebaseProvider),
                ),
                const SizedBox(height: 8),
                CustomButton(
                  text: 'Test User Profile',
                  onPressed: _isLoading
                      ? null
                      : () => _testUserProfile(firebaseProvider),
                ),
                const SizedBox(height: 8),
                CustomButton(
                  text: 'Test User Orders',
                  onPressed: _isLoading
                      ? null
                      : () => _testUserOrders(firebaseProvider),
                ),
                const SizedBox(height: 8),
                CustomButton(
                  text: 'Test Product Reviews',
                  onPressed: _isLoading
                      ? null
                      : () => _testProductReviews(firebaseProvider),
                ),
                const SizedBox(height: 8),
                CustomButton(
                  text: 'Test User Reviews',
                  onPressed: _isLoading
                      ? null
                      : () => _testUserReviews(firebaseProvider),
                ),

                const SizedBox(height: 16),

                // Results
                if (_testResults.isNotEmpty) ...[
                  Text(
                    'Test Results:',
                    style: AppTextStyles.titleMedium.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey[300]!),
                      ),
                      child: SingleChildScrollView(
                        child: Text(
                          _testResults,
                          style: AppTextStyles.bodySmall.copyWith(
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ),
                  ),
                ],

                if (_isLoading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16.0),
                      child: CircularProgressIndicator(),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _testCategories(FirebaseProvider firebaseProvider) async {
    setState(() {
      _isLoading = true;
      _testResults = 'Testing categories...\n';
    });

    try {
      final categories = await firebaseProvider.getCategories();
      setState(() {
        _testResults += '✅ Categories loaded successfully!\n';
        _testResults += 'Count: ${categories.length}\n';
        for (final category in categories.take(3)) {
          _testResults += '- ${category.name}\n';
        }
        if (categories.length > 3) {
          _testResults += '... and ${categories.length - 3} more\n';
        }
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _testResults += '❌ Error loading categories: $e\n';
        _isLoading = false;
      });
    }
  }

  Future<void> _testProductReviews(FirebaseProvider firebaseProvider) async {
    setState(() {
      _isLoading = true;
      _testResults = 'Testing product reviews...\n';
    });

    try {
      // Get first product to test reviews
      final products = await firebaseProvider.getProducts();
      if (products.isEmpty) {
        setState(() {
          _testResults += '❌ No products found to test reviews\n';
          _isLoading = false;
        });
        return;
      }

      final firstProduct = products.first;
      final reviews = await firebaseProvider.getProductReviews(firstProduct.id);

      setState(() {
        _testResults += '✅ Product reviews loaded successfully!\n';
        _testResults += 'Product: ${firstProduct.name}\n';
        _testResults += 'Reviews: ${reviews.length}\n';
        for (final review in reviews.take(3)) {
          _testResults +=
              '- ${review.userName}: ${review.rating} stars - ${review.title}\n';
        }
        if (reviews.length > 3) {
          _testResults += '... and ${reviews.length - 3} more\n';
        }
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _testResults += '❌ Error loading product reviews: $e\n';
        _isLoading = false;
      });
    }
  }

  Future<void> _testProducts(FirebaseProvider firebaseProvider) async {
    setState(() {
      _isLoading = true;
      _testResults = 'Testing products...\n';
    });

    try {
      final products = await firebaseProvider.getProducts();
      setState(() {
        _testResults += '✅ Products loaded successfully!\n';
        _testResults += 'Count: ${products.length}\n';
        for (final product in products.take(3)) {
          _testResults += '- ${product.name} (\$${product.price})\n';
        }
        if (products.length > 3) {
          _testResults += '... and ${products.length - 3} more\n';
        }
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _testResults += '❌ Error loading products: $e\n';
        _isLoading = false;
      });
    }
  }

  Future<void> _testUserAddresses(FirebaseProvider firebaseProvider) async {
    setState(() {
      _isLoading = true;
      _testResults = 'Testing user addresses...\n';
    });

    try {
      final addresses = await firebaseProvider.getUserAddresses();
      setState(() {
        _testResults += '✅ User addresses loaded successfully!\n';
        _testResults += 'Addresses: ${addresses.length}\n';
        for (final address in addresses.take(3)) {
          _testResults += '- ${address.title}: ${address.fullAddress}\n';
        }
        if (addresses.length > 3) {
          _testResults += '... and ${addresses.length - 3} more\n';
        }
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _testResults += '❌ Error loading user addresses: $e\n';
        _isLoading = false;
      });
    }
  }

  Future<void> _testUserCart(FirebaseProvider firebaseProvider) async {
    setState(() {
      _isLoading = true;
      _testResults = 'Testing user cart...\n';
    });

    try {
      final cart = await firebaseProvider.getUserCart();
      setState(() {
        _testResults += '✅ User cart loaded successfully!\n';
        _testResults += 'Items in cart: ${cart.length}\n';
        for (final entry in cart.entries) {
          _testResults += '- Product ${entry.key}: ${entry.value} qty\n';
        }
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _testResults += '❌ Error loading user cart: $e\n';
        _isLoading = false;
      });
    }
  }

  Future<void> _testUserFavorites(FirebaseProvider firebaseProvider) async {
    setState(() {
      _isLoading = true;
      _testResults = 'Testing user favorites...\n';
    });

    try {
      final favorites = await firebaseProvider.getUserFavorites();
      setState(() {
        _testResults += '✅ User favorites loaded successfully!\n';
        _testResults += 'Favorite items: ${favorites.length}\n';
        for (final productId in favorites.take(5)) {
          _testResults += '- Product ID: $productId\n';
        }
        if (favorites.length > 5) {
          _testResults += '... and ${favorites.length - 5} more\n';
        }
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _testResults += '❌ Error loading user favorites: $e\n';
        _isLoading = false;
      });
    }
  }

  Future<void> _testUserOrders(FirebaseProvider firebaseProvider) async {
    setState(() {
      _isLoading = true;
      _testResults = 'Testing user orders...\n';
    });

    try {
      final orders = await firebaseProvider.getUserOrders();
      setState(() {
        _testResults += '✅ User orders loaded successfully!\n';
        _testResults += 'Orders: ${orders.length}\n';
        for (final order in orders.take(3)) {
          _testResults +=
              '- Order ${order['id']}: ${order['status'] ?? 'Unknown status'}\n';
        }
        if (orders.length > 3) {
          _testResults += '... and ${orders.length - 3} more\n';
        }
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _testResults += '❌ Error loading user orders: $e\n';
        _isLoading = false;
      });
    }
  }

  Future<void> _testUserProfile(FirebaseProvider firebaseProvider) async {
    setState(() {
      _isLoading = true;
      _testResults = 'Testing user profile...\n';
    });

    try {
      final profile = await firebaseProvider.getUserProfileData();
      setState(() {
        _testResults += '✅ User profile loaded successfully!\n';
        if (profile != null) {
          _testResults += 'Profile data:\n';
          profile.forEach((key, value) {
            _testResults += '- $key: $value\n';
          });
        } else {
          _testResults +=
              'No profile data found (this is normal for new users)\n';
        }
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _testResults += '❌ Error loading user profile: $e\n';
        _isLoading = false;
      });
    }
  }

  Future<void> _testUserReviews(FirebaseProvider firebaseProvider) async {
    setState(() {
      _isLoading = true;
      _testResults = 'Testing user reviews...\n';
    });

    try {
      final reviews = await firebaseProvider.getUserReviews();
      setState(() {
        _testResults += '✅ User reviews loaded successfully!\n';
        _testResults += 'Reviews: ${reviews.length}\n';
        for (final review in reviews.take(3)) {
          _testResults += '- ${review.title}: ${review.rating} stars\n';
        }
        if (reviews.length > 3) {
          _testResults += '... and ${reviews.length - 3} more\n';
        }
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _testResults += '❌ Error loading user reviews: $e\n';
        _isLoading = false;
      });
    }
  }
}
