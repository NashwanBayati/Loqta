class Category {
  final String id;
  final String name;
  final String imageUrl;
  final int productCount;
  final bool isSelected;

  const Category({
    required this.id,
    required this.name,
    required this.imageUrl,
    required this.productCount,
    required this.isSelected,
  });

  Category copyWith({
    String? id,
    String? name,
    String? imageUrl,
    int? productCount,
    bool? isSelected,
  }) {
    return Category(
      id: id ?? this.id,
      name: name ?? this.name,
      imageUrl: imageUrl ?? this.imageUrl,
      productCount: productCount ?? this.productCount,
      isSelected: isSelected ?? this.isSelected,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'imageUrl': imageUrl,
      'productCount': productCount,
      'isSelected': isSelected,
    };
  }

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      id: json['id'] as String,
      name: json['name'] as String,
      imageUrl: json['imageUrl'] as String,
      productCount: json['productCount'] as int,
      isSelected: json['isSelected'] as bool,
    );
  }
}
