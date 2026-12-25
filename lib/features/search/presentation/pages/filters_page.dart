import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../l10n/app_localizations.dart';

class FiltersPage extends StatefulWidget {
  const FiltersPage({Key? key}) : super(key: key);

  @override
  State<FiltersPage> createState() => _FiltersPageState();
}

class _FiltersPageState extends State<FiltersPage> {
  String _selectedCategory = 'All';
  RangeValues _priceRange = const RangeValues(0, 5000);
  final List<String> _selectedBrands = [];
  final List<String> _selectedSizes = [];
  final List<String> _selectedColors = [];

  final List<String> _brands = [
    'Nike',
    'Adidas',
    'Zara',
    'H&M',
    'Levi\'s',
    'Sony'
  ];
  final List<String> _sizes = [
    'XS',
    'S',
    'M',
    'L',
    'XL',
    'XXL',
    '4Y',
    '6Y',
    '8Y',
    '10Y',
    '7',
    '8',
    '9',
    '10',
    '11',
    '12'
  ];
  final List<String> _colors = [
    'Black',
    'White',
    'Blue',
    'Red',
    'Green',
    'Yellow',
    'Pink'
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: CustomAppBar(
        title: l10n.filters,
        actions: [
          TextButton(
            onPressed: _clearAllFilters,
            child: Text(
              l10n.clearAll,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Category Filter
                  _buildSection(
                    title: l10n.category,
                    child: _buildCategoryFilter(),
                  ),

                  const SizedBox(height: 24),

                  // Price Range Filter
                  _buildSection(
                    title: l10n.priceRange,
                    child: _buildPriceRangeFilter(),
                  ),

                  const SizedBox(height: 24),

                  // Brand Filter
                  _buildSection(
                    title: l10n.brand,
                    child: _buildMultiSelectFilter(_brands, _selectedBrands,
                        (brand) {
                      setState(() {
                        if (_selectedBrands.contains(brand)) {
                          _selectedBrands.remove(brand);
                        } else {
                          _selectedBrands.add(brand);
                        }
                      });
                    }),
                  ),

                  const SizedBox(height: 24),

                  // Size Filter
                  _buildSection(
                    title: l10n.size,
                    child:
                        _buildMultiSelectFilter(_sizes, _selectedSizes, (size) {
                      setState(() {
                        if (_selectedSizes.contains(size)) {
                          _selectedSizes.remove(size);
                        } else {
                          _selectedSizes.add(size);
                        }
                      });
                    }),
                  ),

                  const SizedBox(height: 24),

                  // Color Filter
                  _buildSection(
                    title: l10n.color,
                    child: _buildColorFilter(),
                  ),
                ],
              ),
            ),
          ),

          // Apply Filters Button
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              border: const Border(
                top: BorderSide(color: AppColors.border),
              ),
            ),
            child: CustomButton(
              text: l10n.applyFilters,
              onPressed: _applyFilters,
              width: double.infinity,
            ),
          ),
        ],
      ),
    );
  }

  void _applyFilters() {
    final filters = {
      'category': _selectedCategory,
      'minPrice': _priceRange.start,
      'maxPrice': _priceRange.end,
      'brands': _selectedBrands,
      'sizes': _selectedSizes,
      'colors': _selectedColors,
    };

    Navigator.pop(context, filters);
  }

  Widget _buildCategoryFilter() {
    final categories = ['All', 'Men', 'Women', 'Kids', 'Electronics'];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: categories.map((category) {
        final isSelected = _selectedCategory == category;
        return GestureDetector(
          onTap: () {
            setState(() {
              _selectedCategory = category;
            });
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color:
                  isSelected ? AppColors.primary : Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected ? AppColors.primary : AppColors.border,
              ),
            ),
            child: Text(
              category,
              style: AppTextStyles.bodyMedium.copyWith(
                color: isSelected
                    ? Colors.white
                    : Theme.of(context).textTheme.bodyMedium?.color,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildColorFilter() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _colors.map((color) {
        final isSelected = _selectedColors.contains(color);
        return GestureDetector(
          onTap: () {
            setState(() {
              if (_selectedColors.contains(color)) {
                _selectedColors.remove(color);
              } else {
                _selectedColors.add(color);
              }
            });
          },
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _getColorFromName(color),
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected ? AppColors.primary : AppColors.border,
                width: isSelected ? 3 : 1,
              ),
            ),
            child: isSelected
                ? Icon(
                    Icons.check,
                    color: Theme.of(context).textTheme.bodyMedium?.color,
                    size: 20,
                  )
                : null,
          ),
        );
      }).toList(),
    );
  }

  Widget _buildMultiSelectFilter(
    List<String> options,
    List<String> selectedOptions,
    Function(String) onTap,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((option) {
        final isSelected = selectedOptions.contains(option);
        return GestureDetector(
          onTap: () => onTap(option),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color:
                  isSelected ? AppColors.primary : Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected ? AppColors.primary : AppColors.border,
              ),
            ),
            child: Text(
              option,
              style: AppTextStyles.bodySmall.copyWith(
                color: isSelected
                    ? Colors.white
                    : Theme.of(context).textTheme.bodyMedium?.color,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPriceRangeFilter() {
    return Column(
      children: [
        RangeSlider(
          values: _priceRange,
          min: 0,
          max: 5000,
          divisions: 50,
          activeColor: AppColors.primary,
          onChanged: (values) {
            setState(() {
              _priceRange = values;
            });
          },
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '\$${_priceRange.start.round()}',
              style: AppTextStyles.bodyMedium.copyWith(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).textTheme.bodyMedium?.color,
              ),
            ),
            Text(
              '\$${_priceRange.end.round()}',
              style: AppTextStyles.bodyMedium.copyWith(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).textTheme.bodyMedium?.color,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSection({required String title, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTextStyles.titleMedium.copyWith(
            fontWeight: FontWeight.w600,
            color: Theme.of(context).textTheme.bodyMedium?.color,
          ),
        ),
        const SizedBox(height: 12),
        child,
      ],
    );
  }

  void _clearAllFilters() {
    setState(() {
      _selectedCategory = 'All';
      _priceRange = const RangeValues(0, 5000);
      _selectedBrands.clear();
      _selectedSizes.clear();
      _selectedColors.clear();
    });
  }

  Color _getColorFromName(String colorName) {
    switch (colorName.toLowerCase()) {
      case 'black':
        return Colors.black;
      case 'white':
        return Colors.white;
      case 'blue':
        return Colors.blue;
      case 'red':
        return Colors.red;
      case 'green':
        return Colors.green;
      case 'yellow':
        return Colors.yellow;
      case 'pink':
        return Colors.pink;
      default:
        return Colors.grey;
    }
  }
}
