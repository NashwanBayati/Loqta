import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'dart:typed_data';

import '../../../../core/services/product_service.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/services/coin_service.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/constants/iraq_governorates.dart';

class ProductUploadPage extends StatefulWidget {
  const ProductUploadPage({Key? key}) : super(key: key);

  @override
  State<ProductUploadPage> createState() => _ProductUploadPageState();
}

class _ProductUploadPageState extends State<ProductUploadPage> {
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _brandController = TextEditingController();
  final _colorController = TextEditingController();
  final _kmController = TextEditingController();
  final _compatibleCarsController = TextEditingController();
  final _houseAreaController = TextEditingController();
  final _houseRoomsController = TextEditingController();
  final _houseBathroomsController = TextEditingController();
  final _clothesSizeController = TextEditingController();
  final _clothesMaterialController = TextEditingController();
  final _deliveryPriceController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  final List<XFile> _selectedImages = [];
  // Bytes for preview on web and native alike.
  final List<Uint8List?> _selectedImageBytes = [];
  final ImagePicker _imagePicker = ImagePicker();
  String _category = 'cars';
  String _condition = 'used';
  String _listingMode = 'sell';
  String _deliveryMode = 'no_delivery';
  String _deliveryPriceCurrency = 'IQD';
  bool _deliveryPriceByAgreement = false;
  String _currency = 'USD';
  String _selectedCity = 'Baghdad';
  String _locationSource = 'home1';

  void _syncConditionWithLocale() {
    if (_isArabic) {
      if (_condition == 'new' || _condition == 'جديد') {
        _condition = 'جديد';
      } else if (_condition == 'used' || _condition == 'مستعمل') {
        _condition = 'مستعمل';
      } else {
        _condition = 'يحتاج صيانة';
      }
    } else {
      if (_condition == 'جديد' || _condition == 'new') {
        _condition = 'new';
      } else if (_condition == 'مستعمل' || _condition == 'used') {
        _condition = 'used';
      } else {
        _condition = 'needs_repair';
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncConditionWithLocale();
  }

  double? _listingLat;
  double? _listingLng;
  bool _isResolvingLocation = false;

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';
  String _tr(String ar, String en) => _isArabic ? ar : en;

  Map<String, String> get _categories => {
        'cars': _tr('سيارات', 'Cars'),
        'houses': _tr('عقارات', 'Real Estate'),
        'clothes': _tr('ملابس', 'Clothes'),
        'electronics': _tr('إلكترونيات', 'Electronics'),
        'home': _tr('منزل ومطبخ', 'Home & Kitchen'),
        'other': _tr('أخرى', 'Other'),
      };

  Map<String, String> get _cities {
    Map<String, String> cities = {};
    for (var gov in IraqGovernorates.all) {
      cities[gov.nameEnglish] = _isArabic ? gov.nameArabic : gov.nameEnglish;
    }
    return cities;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _brandController.dispose();
    _colorController.dispose();
    _kmController.dispose();
    _compatibleCarsController.dispose();
    _houseAreaController.dispose();
    _houseRoomsController.dispose();
    _houseBathroomsController.dispose();
    _clothesSizeController.dispose();
    _clothesMaterialController.dispose();
    _deliveryPriceController.dispose();
    super.dispose();
  }

  Future<void> _pickImageFromGallery() async {
    try {
      if (_selectedImages.length >= 3) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('الحد الأقصى 3 صور فقط')),
        );
        return;
      }
      final remaining = 3 - _selectedImages.length;
      final List<XFile> images = await _imagePicker.pickMultiImage(
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );

      if (images.isNotEmpty) {
        final picked = images.take(remaining).toList();
        final pickedBytes = <Uint8List?>[];
        for (final img in picked) {
          try {
            pickedBytes.add(await img.readAsBytes());
          } catch (_) {
            pickedBytes.add(null);
          }
        }
        if (!mounted) return;
        setState(() {
          _selectedImages.addAll(picked);
          _selectedImageBytes.addAll(pickedBytes);
        });

        if (images.length > remaining) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم إضافة أول 3 صور فقط')),
          );
        }
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
  }

  Future<void> _pickImageFromCamera() async {
    try {
      if (_selectedImages.length >= 3) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('الحد الأقصى 3 صور فقط')),
        );
        return;
      }
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (image != null) {
        Uint8List? bytes;
        try {
          bytes = await image.readAsBytes();
        } catch (_) {
          bytes = null;
        }
        if (!mounted) return;
        setState(() {
          _selectedImages.add(image);
          _selectedImageBytes.add(bytes);
        });
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
  }

  void _removeImage(int index) {
    setState(() {
      _selectedImages.removeAt(index);
      if (index < _selectedImageBytes.length) {
        _selectedImageBytes.removeAt(index);
      }
    });
  }

  Future<void> _resolveListingLocation(EnhancedAuthService authService) async {
    setState(() {
      _isResolvingLocation = true;
    });

    try {
      if (_locationSource == 'home1') {
        _listingLat = authService.appUser?.homeAddress1Lat;
        _listingLng = authService.appUser?.homeAddress1Lng;
      } else if (_locationSource == 'home2') {
        _listingLat = authService.appUser?.homeAddress2Lat;
        _listingLng = authService.appUser?.homeAddress2Lng;
      } else {
        final serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (!serviceEnabled) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_tr(
                'يرجى تفعيل خدمة الموقع',
                'Please enable location services',
              )),
            ),
          );
          return;
        }

        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _tr('تم رفض إذن الموقع', 'Location permission denied'),
              ),
            ),
          );
          return;
        }

        final position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );
        _listingLat = position.latitude;
        _listingLng = position.longitude;
      }
    } finally {
      if (mounted) {
        setState(() {
          _isResolvingLocation = false;
        });
      }
    }
  }

  Future<void> _uploadProduct(
    ProductService productService,
    EnhancedAuthService authService,
  ) async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('اختر صورة واحدة على الأقل'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final name = _nameController.text.trim();
    final description = _descriptionController.text.trim();
    final price =
        double.tryParse(_priceController.text.replaceAll(',', '.')) ?? 0;

    await _resolveListingLocation(authService);
    if (_listingLat == null || _listingLng == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _tr(
              'حدد الموقع من المنزل أو العمل أو الموقع الحالي',
              'Please select a valid location source (Home 1, Home 2, or current location)',
            ),
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final attributes = <String, dynamic>{
      'city': _selectedCity,
      'brand': _brandController.text.trim(),
      'color': _colorController.text.trim(),
      'listingMode': _listingMode,
      'deliveryMode': _deliveryMode,
      'locationSource': _locationSource,
      'locationLat': _listingLat,
      'locationLng': _listingLng,
    };

    if (_deliveryMode == 'delivery_available') {
      attributes['deliveryPriceByAgreement'] = _deliveryPriceByAgreement;
      attributes['deliveryPriceCurrency'] = _deliveryPriceCurrency;
      if (!_deliveryPriceByAgreement) {
        final deliveryPrice =
            double.tryParse(_deliveryPriceController.text.replaceAll(',', '.'));
        if (deliveryPrice != null && deliveryPrice > 0) {
          attributes['deliveryPrice'] = deliveryPrice;
        }
      }
    }

    if (_category == 'cars') {
      attributes['km'] = _kmController.text.trim();
      attributes['compatibleCars'] = _compatibleCarsController.text.trim();
    } else if (_category == 'houses') {
      attributes['area'] = _houseAreaController.text.trim();
      attributes['rooms'] = _houseRoomsController.text.trim();
      attributes['bathrooms'] = _houseBathroomsController.text.trim();
    } else if (_category == 'clothes') {
      attributes['size'] = _clothesSizeController.text.trim();
      attributes['material'] = _clothesMaterialController.text.trim();
      attributes['sizes'] = _clothesSizeController.text.trim().isNotEmpty
          ? <String>[_clothesSizeController.text.trim()]
          : <String>[];
    }

    final imageUrl = _selectedImages.isNotEmpty ? _selectedImages[0].path : '';

    final success = await productService.uploadProduct(
      name: name,
      description: description,
      price: price,
      imageUrl: imageUrl,
      images: _selectedImages.map((f) => f.path).toList(),
      category: _category,
      sellerId: authService.appUser?.userId ?? 'unknown',
      sellerName: authService.appUser?.name ?? 'Unknown',
      sellerAvatar: authService.appUser?.profileImageUrl ?? '',
      city: _selectedCity,
      locationSource: _locationSource,
      locationLat: _listingLat,
      locationLng: _listingLng,
      brand: _brandController.text.trim(),
      colors: _colorController.text.trim().isNotEmpty
          ? <String>[_colorController.text.trim()]
          : const <String>[],
      currency: _currency,
      condition: _condition,
      attributes: attributes,
    );

    if (!mounted) return;

    if (success) {
      // Refresh products list
      await productService.fetchProducts();
      // Award coins for posting a product
      final userId = authService.appUser?.userId;
      if (userId != null && mounted) {
        final productId = DateTime.now().millisecondsSinceEpoch.toString();
        await context.read<CoinService>().awardPostProduct(userId, productId);
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم رفع المنتج بنجاح!'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(productService.errorMessage ?? 'خطأ في الرفع'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: _isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_tr('رفع منتج جديد', 'Share New Product')),
          elevation: 0,
          backgroundColor: Theme.of(context).colorScheme.primary,
        ),
        body: Consumer2<ProductService, EnhancedAuthService>(
          builder: (context, productService, authService, child) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Bilderbereich wie Dienst
                    const Text(
                      'الصور (مطلوبة - صورة واحدة على الأقل، حتى 3 صور)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          if (_selectedImages.isNotEmpty)
                            SizedBox(
                              height: 100,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                itemCount: _selectedImages.length,
                                itemBuilder: (context, index) {
                                  final imgBytes =
                                      index < _selectedImageBytes.length
                                          ? _selectedImageBytes[index]
                                          : null;
                                  return Stack(
                                    children: [
                                      Container(
                                        margin: const EdgeInsets.only(right: 8),
                                        width: 100,
                                        height: 100,
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          child: imgBytes != null
                                              ? Image.memory(
                                                  imgBytes,
                                                  fit: BoxFit.cover,
                                                )
                                              : const ColoredBox(
                                                  color: Colors.white,
                                                  child: Icon(
                                                    Icons
                                                        .broken_image_outlined,
                                                  ),
                                                ),
                                        ),
                                      ),
                                      Positioned(
                                        top: 0,
                                        right: 4,
                                        child: IconButton(
                                          icon: const Icon(Icons.cancel,
                                              color: Colors.red),
                                          onPressed: () => _removeImage(index),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  icon: const Icon(Icons.camera_alt),
                                  label: const Text('الكاميرا'),
                                  onPressed: _pickImageFromCamera,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton.icon(
                                  icon: const Icon(Icons.add_photo_alternate),
                                  label: const Text('المعرض'),
                                  onPressed: _pickImageFromGallery,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildDropdown(
                      label: _tr('الكتالوج', 'Catalog'),
                      value: _category,
                      items: _categories.entries
                          .map((e) => DropdownMenuItem(
                              value: e.key, child: Text(e.value)))
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          _category = v;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    _buildInput(
                      _nameController,
                      _tr('عنوان المنتج', 'Title'),
                      _tr('مثال: سماعات سوني اصلية',
                          'Example: Original Sony Headphones'),
                    ),
                    const SizedBox(height: 12),
                    _buildDropdown(
                      label: _tr('المدينة', 'City'),
                      value: _selectedCity,
                      items: _cities.entries
                          .map((e) => DropdownMenuItem(
                              value: e.key, child: Text(e.value)))
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          _selectedCity = v;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    _buildDropdown(
                      label: _tr('مصدر الموقع', 'Location source'),
                      value: _locationSource,
                      items: [
                        DropdownMenuItem(
                          value: 'home1',
                          child: Text(_tr('المنزل', 'Home')),
                        ),
                        DropdownMenuItem(
                          value: 'home2',
                          child: Text(_tr('العمل', 'Work')),
                        ),
                        DropdownMenuItem(
                          value: 'current',
                          child: Text(_tr('الموقع الحالي', 'Current location')),
                        ),
                      ],
                      onChanged: (v) async {
                        if (v == null) return;
                        setState(() {
                          _locationSource = v;
                        });
                        await _resolveListingLocation(authService);
                      },
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (_isResolvingLocation)
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else
                          Icon(
                            _listingLat != null && _listingLng != null
                                ? Icons.check_circle_outline
                                : Icons.location_off_outlined,
                            size: 16,
                            color: _listingLat != null && _listingLng != null
                                ? Colors.green
                                : Colors.orange,
                          ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _listingLat != null && _listingLng != null
                                ? _tr('الموقع جاهز للنشر',
                                    'Location ready for publish')
                                : _tr(
                                    'لم يتم العثور على موقع لهذا الخيار',
                                    'No location found for this option',
                                  ),
                            style: AppTextStyles.bodySmall,
                          ),
                        ),
                        TextButton(
                          onPressed: () => _resolveListingLocation(authService),
                          child: Text(_tr('تحديث', 'Refresh')),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildDropdown(
                      label: _tr('الحالة', 'Condition'),
                      value: _condition,
                      items: [
                        DropdownMenuItem(
                            value: _isArabic ? 'جديد' : 'new',
                            child: Text(_tr('جديد', 'New'))),
                        DropdownMenuItem(
                            value: _isArabic ? 'مستعمل' : 'used',
                            child: Text(_tr('مستعمل', 'Used'))),
                        DropdownMenuItem(
                          value: _isArabic ? 'يحتاج صيانة' : 'needs_repair',
                          child: Text(_tr('يحتاج صيانة', 'Needs repair')),
                        ),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          _condition = v;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    _buildDropdown(
                      label: _tr('نوع العرض', 'Listing type'),
                      value: _listingMode,
                      items: [
                        DropdownMenuItem(
                          value: 'sell',
                          child: Text(_tr('للبيع', 'For sale')),
                        ),
                        DropdownMenuItem(
                          value: 'rent',
                          child: Text(_tr('للإيجار', 'For rent')),
                        ),
                        DropdownMenuItem(
                          value: 'both',
                          child:
                              Text(_tr('للبيع أو للإيجار', 'For sale or rent')),
                        ),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          _listingMode = v;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    _buildDropdown(
                      label: _tr('التوصيل', 'Delivery'),
                      value: _deliveryMode,
                      items: [
                        DropdownMenuItem(
                          value: 'no_delivery',
                          child: Text(
                            _tr('لا توجد خدمة توصيل', 'No delivery service'),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'delivery_available',
                          child: Text(
                            _tr('متوفرة خدمة توصيل',
                                'Delivery service available'),
                          ),
                        ),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          _deliveryMode = v;
                        });
                      },
                    ),
                    if (_deliveryMode == 'delivery_available') ...[
                      const SizedBox(height: 12),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _deliveryPriceByAgreement,
                        onChanged: (v) {
                          setState(() {
                            _deliveryPriceByAgreement = v ?? false;
                          });
                        },
                        title: Text(_tr('بعد الاتفاق', 'By agreement')),
                      ),
                      if (!_deliveryPriceByAgreement) ...[
                        const SizedBox(height: 8),
                        _buildInput(
                          _deliveryPriceController,
                          _tr('سعر التوصيل', 'Delivery price'),
                          '0',
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9.,]'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _buildDropdown(
                          label: _tr('عملة التوصيل', 'Delivery currency'),
                          value: _deliveryPriceCurrency,
                          items: [
                            DropdownMenuItem(
                              value: 'IQD',
                              child: Text(_tr('دينار', 'Dinar')),
                            ),
                            DropdownMenuItem(
                              value: 'USD',
                              child: Text(_tr('دولار', 'Dollar')),
                            ),
                          ],
                          onChanged: (v) {
                            if (v == null) return;
                            setState(() {
                              _deliveryPriceCurrency = v;
                            });
                          },
                        ),
                      ],
                    ],
                    const SizedBox(height: 12),
                    _buildDropdown(
                      label: _tr('العملة', 'Currency'),
                      value: _currency,
                      items: [
                        DropdownMenuItem(
                          value: 'USD',
                          child: Text(_tr('دولار', 'Dollar')),
                        ),
                        DropdownMenuItem(
                          value: 'IQD',
                          child: Text(_tr('دينار', 'Dinar')),
                        ),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          _currency = v;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    _buildInput(
                      _priceController,
                      _currency == 'IQD'
                          ? _tr('السعر (IQD)', 'Price (IQD)')
                          : _tr('السعر (USD)', 'Price (USD)'),
                      '0.00',
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildInput(
                      _descriptionController,
                      _tr('الوصف', 'Description'),
                      _tr(
                        'مثال: منتج نظيف، استعمال خفيف، بدون خدوش، مع الكرتون الاصلي',
                        'Example: Clean item, lightly used, no scratches, comes with original box',
                      ),
                      maxLines: 4,
                    ),
                    const SizedBox(height: 12),
                    _buildCategorySpecificFields(),
                    const SizedBox(height: 20),
                    CustomButton(
                      text: _tr('رفع المنتج', 'Share Product'),
                      isLoading: productService.isLoading,
                      onPressed: () =>
                          _uploadProduct(productService, authService),
                      isFullWidth: true,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildInput(
    TextEditingController controller,
    String label,
    String hint, {
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
      validator: (value) {
        if (controller == _nameController ||
            controller == _descriptionController ||
            controller == _priceController) {
          if ((value ?? '').trim().isEmpty) {
            return _tr('هذا الحقل مطلوب', 'This field is required');
          }
        }
        if (controller == _priceController) {
          final parsed = double.tryParse((value ?? '').replaceAll(',', '.'));
          if (parsed == null || parsed <= 0) {
            return _tr('أدخل سعرا صحيحا', 'Enter valid price');
          }
        }
        return null;
      },
    );
  }

  Widget _buildDropdown({
    required String label,
    required String value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      value: value,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
      items: items,
      onChanged: onChanged,
    );
  }

  Widget _buildCategorySpecificFields() {
    if (_category == 'cars') {
      return Column(
        children: [
          _buildInput(
              _brandController, _tr('ماركة السيارة', 'Car Brand'), 'Toyota'),
          const SizedBox(height: 12),
          _buildInput(
            _kmController,
            _tr('كم (المسافة)', 'KM'),
            '120000',
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 12),
          _buildInput(
              _colorController, _tr('اللون', 'Color'), _tr('أبيض', 'White')),
          const SizedBox(height: 12),
          _buildInput(
            _compatibleCarsController,
            _tr('مناسب لأي سيارات', 'Fits Which Cars'),
            _tr('كامري، كورولا...', 'Camry, Corolla...'),
          ),
        ],
      );
    }

    if (_category == 'houses') {
      return Column(
        children: [
          _buildInput(
            _houseAreaController,
            _tr('المساحة (متر)', 'Area (sqm)'),
            '120',
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 12),
          _buildInput(
            _houseRoomsController,
            _tr('عدد الغرف', 'Rooms'),
            '3',
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 12),
          _buildInput(
            _houseBathroomsController,
            _tr('عدد الحمامات', 'Bathrooms'),
            '2',
            keyboardType: TextInputType.number,
          ),
        ],
      );
    }

    if (_category == 'clothes') {
      return Column(
        children: [
          _buildInput(_clothesSizeController, _tr('المقاس', 'Size'), 'M'),
          const SizedBox(height: 12),
          _buildInput(
              _colorController, _tr('اللون', 'Color'), _tr('أسود', 'Black')),
          const SizedBox(height: 12),
          _buildInput(_clothesMaterialController, _tr('الخامة', 'Material'),
              _tr('قطن', 'Cotton')),
        ],
      );
    }

    return Column(
      children: [
        _buildInput(_brandController, _tr('العلامة', 'Brand'),
            _tr('اختياري', 'Optional')),
        const SizedBox(height: 12),
        _buildInput(_colorController, _tr('اللون', 'Color'),
            _tr('اختياري', 'Optional')),
      ],
    );
  }
}
