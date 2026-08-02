import '../models/category.dart';
import '../models/product.dart';

class MockDataService {
  static List<Category> getCategories() {
    return [
      Category(
        id: '1',
        name: 'All',
        imageUrl: 'https://via.placeholder.com/100',
        productCount: 6,
        isSelected: true,
      ),
      Category(
        id: '2',
        name: 'Men',
        imageUrl: 'https://via.placeholder.com/100',
        productCount: 2,
        isSelected: false,
      ),
      Category(
        id: '3',
        name: 'Women',
        imageUrl: 'https://via.placeholder.com/100',
        productCount: 2,
        isSelected: false,
      ),
      Category(
        id: '4',
        name: 'Kids',
        imageUrl: 'https://via.placeholder.com/100',
        productCount: 1,
        isSelected: false,
      ),
      Category(
        id: '5',
        name: 'Electronics',
        imageUrl: 'https://via.placeholder.com/100',
        productCount: 1,
        isSelected: false,
      ),
    ];
  }

  static List<Product> getProducts() {
    return [
      Product(
        categoryId: '2',
        id: '1',
        name: 'Classic T-Shirt',
        description: 'Comfortable cotton t-shirt for everyday wear',
        price: 29.99,
        imageUrl: 'https://via.placeholder.com/300x400',
        images: ['https://via.placeholder.com/300x400'],
        category: '2',
        brand: 'Fashion Brand',
        city: 'New York',
        sizes: ['S', 'M', 'L', 'XL'],
        colors: ['Black', 'White', 'Blue'],
        rating: 4.5,
        reviewCount: 128,
        isInStock: true,
        isFavorite: false,
        tags: ['casual', 'cotton', 'basic'],
        sellerId: 'seller_001',
        sellerName: 'فاديا',
        sellerAvatar: 'https://via.placeholder.com/50x50',
      ),
      Product(
        categoryId: '3',
        id: '2',
        name: 'Elegant Dress',
        description: 'Beautiful dress perfect for special occasions',
        price: 89.99,
        imageUrl: 'https://via.placeholder.com/300x400',
        images: ['https://via.placeholder.com/300x400'],
        category: '3',
        brand: 'Style Co',
        city: 'Paris',
        sizes: ['XS', 'S', 'M', 'L'],
        colors: ['Red', 'Black', 'Navy'],
        rating: 4.8,
        reviewCount: 95,
        isInStock: true,
        isFavorite: false,
        tags: ['elegant', 'formal', 'dress'],
        sellerId: 'seller_002',
        sellerName: 'أمل',
        sellerAvatar: 'https://via.placeholder.com/50x50',
      ),
      Product(
        categoryId: '4',
        id: '3',
        name: 'Kids Play Set',
        description: 'Fun and colorful play set for kids',
        price: 45.99,
        imageUrl: 'https://via.placeholder.com/300x400',
        images: ['https://via.placeholder.com/300x400'],
        category: '4',
        brand: 'Kids World',
        city: 'Berlin',
        sizes: ['2T', '3T', '4T', '5T'],
        colors: ['Blue', 'Pink', 'Green'],
        rating: 4.3,
        reviewCount: 67,
        isInStock: true,
        isFavorite: false,
        tags: ['kids', 'play', 'colorful'],
        sellerId: 'seller_003',
        sellerName: 'سلام',
        sellerAvatar: 'https://via.placeholder.com/50x50',
      ),
      Product(
        categoryId: '5',
        id: '4',
        name: 'Wireless Headphones',
        description: 'High-quality wireless headphones with noise cancellation',
        price: 199.99,
        imageUrl: 'https://via.placeholder.com/300x400',
        images: ['https://via.placeholder.com/300x400'],
        category: '5',
        brand: 'TechPro',
        city: 'Tokyo',
        sizes: ['One Size'],
        colors: ['Black', 'White', 'Silver'],
        rating: 4.7,
        reviewCount: 234,
        isInStock: true,
        isFavorite: false,
        tags: ['wireless', 'headphones', 'tech'],
        sellerId: 'seller_004',
        sellerName: 'علي',
        sellerAvatar: 'https://via.placeholder.com/50x50',
      ),
      Product(
        categoryId: '2',
        id: '5',
        name: 'Denim Jeans',
        description: 'Classic denim jeans with perfect fit',
        price: 59.99,
        imageUrl: 'https://via.placeholder.com/300x400',
        images: ['https://via.placeholder.com/300x400'],
        category: '2',
        brand: 'Denim Co',
        city: 'Dubai',
        sizes: ['28', '30', '32', '34', '36'],
        colors: ['Blue', 'Black', 'Light Blue'],
        rating: 4.4,
        reviewCount: 156,
        isInStock: true,
        isFavorite: false,
        tags: ['denim', 'jeans', 'casual'],
        sellerId: 'seller_005',
        sellerName: 'نور',
        sellerAvatar: 'https://via.placeholder.com/50x50',
      ),
      Product(
        categoryId: '3',
        id: '6',
        name: 'Summer Blouse',
        description: 'Light and airy blouse perfect for summer',
        price: 39.99,
        imageUrl: 'https://via.placeholder.com/300x400',
        images: ['https://via.placeholder.com/300x400'],
        category: '3',
        brand: 'Summer Style',
        city: 'Cairo',
        sizes: ['XS', 'S', 'M', 'L'],
        colors: ['White', 'Yellow', 'Coral'],
        rating: 4.6,
        reviewCount: 89,
        isInStock: true,
        isFavorite: false,
        tags: ['summer', 'blouse', 'light'],
        sellerId: 'seller_006',
        sellerName: 'الهام',
        sellerAvatar: 'https://via.placeholder.com/50x50',
      ),
    ];
  }

  static List<Product> getProductsByCategory(String categoryId) {
    final allProducts = getProducts();
    if (allProducts.isEmpty) return [];
    if (categoryId == '1') {
      // All
      return allProducts;
    }

    return allProducts
        .where((product) => product.category == categoryId)
        .toList();
  }
}
