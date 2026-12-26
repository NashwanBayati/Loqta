import 'package:flutter/material.dart';

import '../../../../core/models/category.dart';
import '../../../../core/models/product.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/category_chip.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/widgets/product_card.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../product/presentation/pages/product_details_page.dart';
import 'filters_page.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({Key? key}) : super(key: key);

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _searchController = TextEditingController();
  List<Product> _allProducts = [];
  List<Product> _filteredProducts = [];
  List<Category> _categories = [];
  bool _isSearching = false;
  bool _loading = false;
  bool _hasMore = true;
  String? _loadError;
  DocumentSnapshot<Map<String,dynamic>>? _cursor;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: CustomAppBar(
        title: Localizations.localeOf(context).languageCode == 'ar' ? 'البحث' : 'Search',
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: _openFilters,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Container(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: l10n.searchHint,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _onSearchChanged('');
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.primary, width: 2),
                ),
                filled: true,
                fillColor: Theme.of(context).cardColor,
              ),
            ),
          ),

          // Categories (only show when not searching)
          if (!_isSearching)
            Container(
              height: 50,
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _categories.length,
                itemBuilder: (context, index) {
                  final category = _categories[index];
                  return CategoryChip(
                    category: category,
                    onTap: () => _onCategorySelected(category.id),
                  );
                },
              ),
            ),

          // Results Header
          if (_isSearching || _filteredProducts.length != _allProducts.length)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${_filteredProducts.length} ${l10n.results} (loaded listings)',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (_isSearching ||
                      _filteredProducts.length != _allProducts.length)
                    TextButton(
                      onPressed: () {
                        _searchController.clear();
                        _onSearchChanged('');
                        _onCategorySelected('1');
                      },
                      child: Text(l10n.clearAll),
                    ),
                ],
              ),
            ),

          if (_loadError != null) TextButton(onPressed: _loadData, child: Text(_loadError!)),
          if (_loading) const LinearProgressIndicator(),
          if (_hasMore && !_loading) TextButton(onPressed: _loadData, child: const Text('تحميل نتائج إضافية / Load more listings')),
          // Products Grid
          Expanded(
            child: _filteredProducts.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.search_off,
                          size: 64,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _isSearching
                              ? l10n.noSearchResults
                              : l10n.noProductsFound,
                          style: AppTextStyles.titleMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _isSearching
                              ? l10n.tryDifferentKeywords
                              : l10n.tryDifferentFilters,
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          childAspectRatio: 0.7,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                        ),
                    itemCount: _filteredProducts.length,
                    itemBuilder: (context, index) {
                      final product = _filteredProducts[index];
                      return ProductCard(
                        product: product,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  ProductDetailsPage(product: product),
                            ),
                          );
                        },
                        onFavoriteToggle: () =>
                            _onProductFavoriteToggle(product),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _applyFilters(Map<String, dynamic> filters) {
    setState(() {
      _filteredProducts = _allProducts.where((product) {
        // Category filter
        if (filters['category'] != null && filters['category'] != 'All') {
          if (product.category != filters['category']) return false;
        }

        // Price range filter
        if (filters['minPrice'] != null && product.price < filters['minPrice'])
          return false;
        if (filters['maxPrice'] != null && product.price > filters['maxPrice'])
          return false;

        // Brand filter
        if (filters['brands'] != null && filters['brands'].isNotEmpty) {
          if (!filters['brands'].contains(product.brand)) return false;
        }

        // Size filter
        if (filters['sizes'] != null && filters['sizes'].isNotEmpty) {
          if (!product.sizes.any((size) => filters['sizes'].contains(size)))
            return false;
        }

        // Color filter
        if (filters['colors'] != null && filters['colors'].isNotEmpty) {
          if (!product.colors.any((color) => filters['colors'].contains(color)))
            return false;
        }

        return true;
      }).toList();
    });
  }

  Future<void> _loadData() async {
    if (_loading || !_hasMore) return;
    setState(() { _loading = true; _loadError = null; });
    try {
      var query = FirebaseFirestore.instance.collection('products').where('interactionVersion',isEqualTo:2).orderBy(FieldPath.documentId).limit(50);
      if (_cursor != null) query = query.startAfterDocument(_cursor!);
      final page = await query.get();
      final products = <Product>[];
      for (final doc in page.docs) {
        try { products.add(Product.fromJson(doc.data())); } catch (_) { /* malformed legacy item */ }
      }
      if (!mounted) return;
      setState(() {
        _cursor = page.docs.isEmpty ? _cursor : page.docs.last;
        _hasMore = page.docs.length == 50;
        _allProducts = [..._allProducts, ...products];
      });
      _onSearchChanged(_searchController.text);
    } catch (_) {
      if (mounted) setState(() => _loadError = 'تعذر تحميل الإعلانات. أعد المحاولة / Retry loading');
    } finally { if (mounted) setState(() => _loading = false); }
  }

  void _onCategorySelected(String categoryId) {
    setState(() {
      _categories = _categories.map((category) {
        return category.copyWith(isSelected: category.id == categoryId);
      }).toList();

      // Apply category filter
      if (categoryId == '1') {
        // All
        _filteredProducts = _isSearching ? _filteredProducts : _allProducts;
      } else {
        final categoryMap = {
          '2': 'Men',
          '3': 'Women',
          '4': 'Kids',
          '5': 'Electronics',
        };
        final categoryName = categoryMap[categoryId];
        if (categoryName != null) {
          _filteredProducts = _allProducts
              .where((product) => product.category == categoryName)
              .toList();
        }
      }
    });
  }

  void _onProductFavoriteToggle(Product product) {
    setState(() {
      final index = _filteredProducts.indexWhere((p) => p.id == product.id);
      if (index != -1) {
        _filteredProducts[index] = product.copyWith(
          isFavorite: !product.isFavorite,
        );
      }

      // Also update in all products
      final allIndex = _allProducts.indexWhere((p) => p.id == product.id);
      if (allIndex != -1) {
        _allProducts[allIndex] = product.copyWith(
          isFavorite: !product.isFavorite,
        );
      }
    });
  }

  void _onSearchChanged(String query) {
    setState(() {
      _isSearching = query.isNotEmpty;
      if (query.isEmpty) {
        _filteredProducts = _allProducts;
      } else {
        _filteredProducts = _allProducts.where((product) {
          return product.name.toLowerCase().contains(query.toLowerCase()) ||
              product.brand.toLowerCase().contains(query.toLowerCase()) ||
              product.category.toLowerCase().contains(query.toLowerCase()) ||
              product.tags.any(
                (tag) => tag.toLowerCase().contains(query.toLowerCase()),
              );
        }).toList();
      }
    });
  }

  Future<void> _openFilters() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const FiltersPage()),
    );

    if (result != null) {
      // Apply filters from result
      _applyFilters(result);
    }
  }
}
