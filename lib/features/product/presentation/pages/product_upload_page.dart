import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'dart:typed_data';

import '../../../../core/services/product_service.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/services/saved_location_store.dart';
import '../../../../core/utils/public_listing_location.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/services/coin_service.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/publish_wizard.dart';
import '../widgets/product_publish_validation.dart';
import '../../../../core/constants/iraq_governorates.dart';

class ProductUploadPage extends StatefulWidget {
  const ProductUploadPage({Key? key, this.pickGallery, this.pickCamera}) : super(key: key);

  // Optional test doubles; production keeps the same platform image picker.
  final Future<List<XFile>> Function()? pickGallery;
  final Future<XFile?> Function()? pickCamera;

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
  final _detailsFormKey = GlobalKey<FormState>();
  final _priceFormKey = GlobalKey<FormState>();
  int _step = 0;
  int _locationRequest = 0;
  bool _isPicking = false;
  bool _submitting = false;
  bool _committed = false;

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

  Future<void> _pickImageFromGallery() => _pickPhotos(camera: false);
  Future<void> _pickImageFromCamera() => _pickPhotos(camera: true);

  Future<void> _pickPhotos({required bool camera}) async {
    if (_isPicking || _submitting || _committed) return;
    if (_selectedImages.length >= 3) {
      _notify(_tr('الحد الأقصى 3 صور فقط', 'Maximum 3 photos'));
      return;
    }
    setState(() => _isPicking = true);
    try {
      final List<XFile> images;
      if (camera) {
        final photo = widget.pickCamera != null ? await widget.pickCamera!() : await _imagePicker.pickImage(
          source: ImageSource.camera, maxWidth: 1024, maxHeight: 1024, imageQuality: 80);
        images = photo == null ? [] : [photo];
      } else {
        images = widget.pickGallery != null ? await widget.pickGallery!() : await _imagePicker.pickMultiImage(
          maxWidth: 1024, maxHeight: 1024, imageQuality: 80);
      }
      if (!mounted) return;
      final remaining = 3 - _selectedImages.length;
      final picked = images.where((image) => image.path.trim().isNotEmpty).take(remaining).toList();
      final bytes = <Uint8List?>[];
      for (final image in picked) {
        try { bytes.add(await image.readAsBytes()); } catch (_) { bytes.add(null); }
      }
      if (!mounted) return;
      setState(() {
        _selectedImages.addAll(picked);
        _selectedImageBytes.addAll(bytes);
      });
      if (images.length > remaining) _notify(_tr('تم إضافة أول 3 صور فقط', 'Only the first 3 photos were added'));
    } catch (_) {
      if (mounted) _notify(_tr('تعذر فتح الصور، حاول مرة أخرى', 'Could not open photos. Try again.'));
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  void _removeImage(int index) {
    if (_submitting || _committed || _isPicking) return;
    setState(() {
      _selectedImages.removeAt(index);
      if (index < _selectedImageBytes.length) {
        _selectedImageBytes.removeAt(index);
      }
    });
  }

  void _notify(String message, {bool error = false}) {
    if (!mounted) return;
    showPublishNotice(context, message, error: error);
  }

  bool _authorized(EnhancedAuthService auth) => !auth.isGuest &&
      auth.user != null && auth.appUser?.userId == auth.user?.uid;

  Future<bool> _resolveListingLocation(EnhancedAuthService authService) async {
    final request = ++_locationRequest;
    final source = _locationSource;
    setState(() {
      _isResolvingLocation = true;
      _listingLat = null;
      _listingLng = null;
    });
    double? latitude, longitude;
    try {
      if (source == 'home1' || source == 'home2') {
        SavedLocation? selected;
        try {
          final uid = authService.user?.uid;
          if (uid != null) {
            final saved = await SavedLocationStore(uid).load();
            selected = source == 'home1' ? saved.home : saved.work;
          }
        } catch (_) {}
        latitude = selected?.latitude ?? (source == 'home1'
          ? authService.appUser?.homeAddress1Lat : authService.appUser?.homeAddress2Lat);
        longitude = selected?.longitude ?? (source == 'home1'
          ? authService.appUser?.homeAddress1Lng : authService.appUser?.homeAddress2Lng);
      } else if (source == 'current') {
        if (!await Geolocator.isLocationServiceEnabled()) {
          if (mounted && request == _locationRequest) _notify(_tr('يرجى تفعيل خدمة الموقع', 'Please enable location services'));
          return false;
        }
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
          if (mounted && request == _locationRequest) _notify(_tr('تم رفض إذن الموقع', 'Location permission denied'));
          return false;
        }
        final position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
        latitude = position.latitude;
        longitude = position.longitude;
      }
      if (!mounted || request != _locationRequest || source != _locationSource ||
          !validProductPublishLocation(latitude, longitude)) return false;
      setState(() { _listingLat = latitude; _listingLng = longitude; });
      return true;
    } catch (_) {
      if (mounted && request == _locationRequest) _notify(_tr('تعذر تحديد الموقع، حاول مرة أخرى', 'Could not resolve location; try again.'));
      return false;
    } finally {
      if (mounted && request == _locationRequest) setState(() => _isResolvingLocation = false);
    }
  }

  int? _firstInvalidStep() => invalidProductPublishStep(
      imagePaths: _selectedImages.map((image) => image.path).toList(),
      name: _nameController.text, description: _descriptionController.text, category: _category,
      price: _priceController.text, currency: _currency, city: _selectedCity,
      locationSource: _locationSource, deliveryMode: _deliveryMode,
      deliveryByAgreement: _deliveryPriceByAgreement, deliveryPrice: _deliveryPriceController.text,
      deliveryCurrency: _deliveryPriceCurrency);

  void _goTo(int step) {
    if (_submitting || _committed || _isPicking || _isResolvingLocation) return;
    FocusScope.of(context).unfocus();
    setState(() => _step = step);
  }

  void _back() {
    if (_step > 0) _goTo(_step - 1);
    else Navigator.of(context).maybePop();
  }

  void _invalid(int step) {
    FocusScope.of(context).unfocus();
    setState(() => _step = step);
    _notify(step == 0 ? _tr('اختر صورة واحدة على الأقل، حتى 3 صور', 'Choose 1–3 photos')
        : step == 1 ? _tr('أكمل عنوان المنتج ووصفه', 'Complete title and description')
        : _tr('تحقق من السعر والمدينة والموقع والتوصيل', 'Check price, city, location and delivery'), error: true);
  }

  Future<void> _next(ProductService productService, EnhancedAuthService authService) async {
    if (_submitting || _committed || _isPicking || _isResolvingLocation || productService.isLoading) return;
    if (!_authorized(authService)) {
      _notify(_tr('سجل الدخول أولاً لإضافة منتج', 'Sign in first to add a product'), error: true);
      return;
    }
    if (_step == 3) { await _uploadProduct(productService, authService); return; }
    final invalid = _firstInvalidStep();
    if (_step == 1 && !(_detailsFormKey.currentState?.validate() ?? false)) return;
    if (_step == 2 && !(_priceFormKey.currentState?.validate() ?? false)) return;
    if (invalid != null && invalid <= _step) { _invalid(invalid); return; }
    if (_step == 2) {
      FocusScope.of(context).unfocus();
      final valid = await _resolveListingLocation(authService);
      if (!mounted) return;
      if (!valid) { _notify(_tr('حدد الموقع من المنزل أو العمل أو الموقع الحالي', 'Select a valid home, work or current location'), error: true); return; }
    }
    _goTo(_step + 1);
  }

  Future<void> _uploadProduct(ProductService productService, EnhancedAuthService authService) async {
    if (_submitting || _committed || productService.isLoading) return;
    final invalid = _firstInvalidStep();
    if (invalid != null) { _invalid(invalid); return; }
    if (!_authorized(authService)) { _notify(_tr('سجل الدخول أولاً لإضافة منتج', 'Sign in first to add a product'), error: true); return; }
    final userId = authService.user!.uid;
    setState(() => _submitting = true);
    try {
      final valid = await _resolveListingLocation(authService);
      if (!mounted) return;
      if (!valid) { _invalid(2); return; }
      if (!_authorized(authService) || authService.user?.uid != userId) {
        _notify(_tr('تغير الحساب، سجل الدخول مجدداً', 'Account changed; sign in again'), error: true);
        return;
      }
      final name = _nameController.text.trim();
      final description = _descriptionController.text.trim();
      final price = parseProductPublishPrice(_priceController.text)!;
      // A category change preserves draft controllers, but inactive optional
      // fields are not attached invisibly to the newly selected category.
      final brand = _category == 'houses' || _category == 'clothes' ? '' : _brandController.text.trim();
      final color = _category == 'houses' ? '' : _colorController.text.trim();
      final publicLat = approximatePublicCoordinate(_listingLat, latitude: true);
      final publicLng = approximatePublicCoordinate(_listingLng, latitude: false);
      final attributes = <String, dynamic>{
        'city': _selectedCity,
        'brand': brand,
        'color': color,
        'listingMode': _listingMode,
        'deliveryMode': _deliveryMode,
        'locationSource': _locationSource,
        'locationLat': publicLat,
        'locationLng': publicLng,
      };

      if (_deliveryMode == 'delivery_available') {
        attributes['deliveryPriceByAgreement'] = _deliveryPriceByAgreement;
        attributes['deliveryPriceCurrency'] = _deliveryPriceCurrency;
        if (!_deliveryPriceByAgreement) {
          final deliveryPrice =
              parseProductPublishPrice(_deliveryPriceController.text);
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
        sellerId: userId,
        sellerName: authService.appUser?.name ?? 'Unknown',
        sellerAvatar: authService.appUser?.profileImageUrl ?? '',
        city: _selectedCity,
        locationSource: _locationSource,
        locationLat: publicLat,
        locationLng: publicLng,
        brand: brand,
        colors: color.isNotEmpty
            ? <String>[color]
            : const <String>[],
        currency: _currency,
        condition: _condition,
        attributes: attributes,
      );

      if (!mounted) return;
      if (success) {
        // A successful post is committed before the independent refresh/reward.
        // A failure in either post-success task must not create another listing.
        setState(() => _committed = true);
        try { await productService.fetchProducts(); } catch (_) { /* refresh can retry elsewhere */ }
        if (mounted && authService.user?.uid == userId) {
          try {
            final productId = DateTime.now().millisecondsSinceEpoch.toString();
            await context.read<CoinService>().awardPostProduct(userId, productId);
          } catch (_) { /* listing was already posted */ }
        }
        if (!mounted) return;
        _notify(_tr('تم رفع المنتج بنجاح!', 'Product posted successfully!'));
        Navigator.pop(context);
      } else {
        _notify(productService.errorMessage ?? _tr('خطأ في الرفع', 'Upload failed'), error: true);
      }
    } catch (_) {
      if (mounted && !_committed) _notify(_tr('تعذر رفع المنتج، حاول مرة أخرى', 'Could not post product; try again.'), error: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: _isArabic ? TextDirection.rtl : TextDirection.ltr,
    child: Consumer2<ProductService, EnhancedAuthService>(builder: (context, productService, authService, child) {
      final busy = _submitting || _committed || _isPicking || _isResolvingLocation || productService.isLoading;
      return PopScope(
        canPop: !busy && _step == 0,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop && !busy && _step > 0) _goTo(_step - 1);
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text(_tr('نشر إعلان', 'Publish listing')),
            leading: IconButton(tooltip: _tr('رجوع', 'Back'), onPressed: busy ? null : _back, icon: const Icon(Icons.arrow_back)),
          ),
          body: PublishWizardFrame(
            arabic: _isArabic, isService: false, step: _step,
            body: AbsorbPointer(absorbing: busy, child: _stepBody(authService)),
            onBack: _back,
            onNext: busy ? null : () => _next(productService, authService),
            busy: busy,
            nextLabel: _step == 3 ? _tr('نشر المنتج', 'Publish product') : null,
          ),
        ),
      );
    }),
  );

  Widget _stepBody(EnhancedAuthService auth) {
    switch (_step) {
      case 0: return PublishSection(title: _tr('صور المنتج', 'Product photos'),
          subtitle: _tr('صورة واحدة على الأقل، حتى 3 صور. الصورة الأولى هي الرئيسية.', 'At least one photo, up to three. The first is the cover.'),
          child: _photos(editable: true));
      case 1: return _detailsStep();
      case 2: return _pricingStep(auth);
      default: return _reviewStep();
    }
  }

  Widget _photos({required bool editable}) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(_tr('الصور المختارة', 'Selected photos'), style: theme.textTheme.titleSmall),
        Text('${_selectedImages.length}/3', textDirection: TextDirection.ltr),
      ]),
      const SizedBox(height: 10),
      LayoutBuilder(builder: (context, constraints) {
        final width = (constraints.maxWidth - 16) / 3;
        return Wrap(spacing: 8, runSpacing: 8, children: [
          for (int index = 0; index < _selectedImages.length; index++)
            SizedBox(width: width, height: width, child: Stack(fit: StackFit.expand, children: [
              ClipRRect(borderRadius: BorderRadius.circular(12), child:
                _selectedImageBytes[index] == null ? ColoredBox(color: theme.colorScheme.surfaceContainerHighest,
                    child: const Icon(Icons.broken_image_outlined))
                  : Image.memory(_selectedImageBytes[index]!, fit: BoxFit.contain,
                      errorBuilder: (context, error, stack) => const Center(child: Icon(Icons.broken_image_outlined)))),
              if (index == 0) PositionedDirectional(bottom: 4, start: 4, child: Container(
                decoration: BoxDecoration(color: theme.colorScheme.surface, borderRadius: BorderRadius.circular(5)),
                padding: const EdgeInsets.all(4), child: Text(_tr('الرئيسية', 'Cover'), style: theme.textTheme.labelSmall))),
              if (editable) PositionedDirectional(top: 0, end: 0, child: IconButton.filledTonal(
                tooltip: _tr('حذف الصورة ${index + 1}', 'Remove photo ${index + 1}'),
                onPressed: () => _removeImage(index), icon: const Icon(Icons.close, size: 18))),
            ])),
          if (editable && _selectedImages.length < 3) SizedBox(width: width, height: width,
            child: OutlinedButton(onPressed: _pickImageFromGallery,
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(5)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.add),
                Text(_tr('إضافة صورة', 'Add photo'), textAlign: TextAlign.center, style: theme.textTheme.labelSmall)]))),
        ]);
      }),
      if (editable) ...[
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(onPressed: _selectedImages.length < 3 ? _pickImageFromCamera : null,
            icon: const Icon(Icons.camera_alt_outlined), label: Text(_tr('الكاميرا', 'Camera'))),
          OutlinedButton.icon(onPressed: _selectedImages.length < 3 ? _pickImageFromGallery : null,
            icon: const Icon(Icons.photo_library_outlined), label: Text(_tr('المعرض', 'Gallery'))),
        ]),
      ],
    ]);
  }

  Widget _detailsStep() => Form(key: _detailsFormKey, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    PublishSection(title: _tr('البيانات الأساسية', 'Basic details'),
      subtitle: _tr('اكتب عنواناً واضحاً ووصفاً دقيقاً.', 'Enter a clear title and description.'),
      child: Column(children: [
        _buildInput(_nameController, _tr('عنوان المنتج *', 'Title *'), _tr('مثال: سماعات سوني أصلية', 'Example: Original Sony Headphones')),
        const SizedBox(height: 12),
        _buildDropdown(label: _tr('القسم', 'Category'), value: _category,
          items: _categories.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
          onChanged: (v) { if (v != null) setState(() => _category = v); }),
        const SizedBox(height: 12),
        _buildDropdown(label: _tr('الحالة', 'Condition'), value: _condition,
          items: [
            DropdownMenuItem(value: _isArabic ? 'جديد' : 'new', child: Text(_tr('جديد', 'New'))),
            DropdownMenuItem(value: _isArabic ? 'مستعمل' : 'used', child: Text(_tr('مستعمل', 'Used'))),
            DropdownMenuItem(value: _isArabic ? 'يحتاج صيانة' : 'needs_repair', child: Text(_tr('يحتاج صيانة', 'Needs repair'))),
          ], onChanged: (v) { if (v != null) setState(() => _condition = v); }),
        const SizedBox(height: 12),
        _buildInput(_descriptionController, _tr('الوصف *', 'Description *'),
          _tr('مثال: منتج نظيف واستعمال خفيف', 'Example: Clean and lightly used'), maxLines: 4),
      ])),
    const SizedBox(height: 12),
    PublishSection(title: _tr('مواصفات المنتج', 'Product specifications'),
      subtitle: _tr('اختيارية، حسب القسم الذي اخترته.', 'Optional, depending on the category.'), child: _buildCategorySpecificFields()),
  ]));

  Widget _pricingStep(EnhancedAuthService auth) => Form(key: _priceFormKey, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    PublishSection(title: _tr('السعر وطريقة العرض', 'Price and listing type'), child: Column(children: [
      _buildDropdown(label: _tr('نوع العرض', 'Listing type'), value: _listingMode,
        items: [DropdownMenuItem(value: 'sell', child: Text(_tr('للبيع', 'For sale'))),
          DropdownMenuItem(value: 'rent', child: Text(_tr('للإيجار', 'For rent'))),
          DropdownMenuItem(value: 'both', child: Text(_tr('للبيع أو للإيجار', 'For sale or rent')))],
        onChanged: (v) { if (v != null) setState(() => _listingMode = v); }),
      const SizedBox(height: 12),
      _buildDropdown(label: _tr('العملة', 'Currency'), value: _currency, items: _currencyItems(),
        onChanged: (v) { if (v != null) setState(() => _currency = v); }),
      const SizedBox(height: 12),
      _buildInput(_priceController, _tr('السعر *', 'Price *') + ' ($_currency)', '0.00',
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))]),
    ])),
    const SizedBox(height: 12),
    PublishSection(title: _tr('التوصيل', 'Delivery'), child: Column(children: [
      _buildDropdown(label: _tr('خدمة التوصيل', 'Delivery service'), value: _deliveryMode,
        items: [DropdownMenuItem(value: 'no_delivery', child: Text(_tr('لا توجد خدمة توصيل', 'No delivery service'))),
          DropdownMenuItem(value: 'delivery_available', child: Text(_tr('متوفرة خدمة توصيل', 'Delivery service available')))],
        onChanged: (v) { if (v != null) setState(() => _deliveryMode = v); }),
      if (_deliveryMode == 'delivery_available') ...[
        CheckboxListTile(contentPadding: EdgeInsets.zero, value: _deliveryPriceByAgreement,
          onChanged: (v) => setState(() => _deliveryPriceByAgreement = v ?? false), title: Text(_tr('بعد الاتفاق', 'By agreement'))),
        if (!_deliveryPriceByAgreement) ...[
          _buildInput(_deliveryPriceController, _tr('سعر التوصيل (اختياري)', 'Delivery price (optional)'), '0',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))]),
          const SizedBox(height: 12),
          _buildDropdown(label: _tr('عملة التوصيل', 'Delivery currency'), value: _deliveryPriceCurrency,
            items: _currencyItems(), onChanged: (v) { if (v != null) setState(() => _deliveryPriceCurrency = v); }),
        ],
      ],
    ])),
    const SizedBox(height: 12),
    PublishSection(title: _tr('المدينة والموقع', 'City and location'), subtitle: _tr('حدد الموقع الحقيقي للمنتج.', 'Choose the actual product location.'), child: Column(children: [
      _buildDropdown(label: _tr('المدينة *', 'City *'), value: _selectedCity,
        items: _cities.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
        onChanged: (v) { if (v != null) setState(() => _selectedCity = v); }),
      const SizedBox(height: 12),
      _buildDropdown(label: _tr('مصدر الموقع *', 'Location source *'), value: _locationSource,
        items: [DropdownMenuItem(value: 'home1', child: Text(_tr('المنزل', 'Home'))),
          DropdownMenuItem(value: 'home2', child: Text(_tr('العمل', 'Work'))),
          DropdownMenuItem(value: 'current', child: Text(_tr('الموقع الحالي', 'Current location')))],
        onChanged: (v) async { if (v == null) return; setState(() => _locationSource = v); await _resolveListingLocation(auth); }),
      const SizedBox(height: 8),
      Row(children: [
        Icon(validProductPublishLocation(_listingLat, _listingLng) ? Icons.check_circle_outline : Icons.location_off_outlined,
          size: 18, color: validProductPublishLocation(_listingLat, _listingLng) ? Colors.green : Colors.orange),
        const SizedBox(width: 8), Expanded(child: Text(_isResolvingLocation ? _tr('جاري تحديد الموقع', 'Resolving location')
          : validProductPublishLocation(_listingLat, _listingLng) ? _tr('الموقع جاهز للنشر', 'Location ready for publish')
          : _tr('اضغط تحديث للتحقق من الموقع', 'Refresh to verify location'), style: AppTextStyles.bodySmall)),
        TextButton(onPressed: _isResolvingLocation ? null : () => _resolveListingLocation(auth), child: Text(_tr('تحديث', 'Refresh'))),
      ]),
    ])),
  ]));

  List<DropdownMenuItem<String>> _currencyItems() => [
    DropdownMenuItem(value: 'USD', child: Text(_tr('دولار (USD)', 'Dollar (USD)'))),
    DropdownMenuItem(value: 'IQD', child: Text(_tr('دينار (IQD)', 'Dinar (IQD)'))),
  ];

  String get _listingLabel => _listingMode == 'rent' ? _tr('للإيجار', 'For rent')
    : _listingMode == 'both' ? _tr('للبيع أو للإيجار', 'For sale or rent') : _tr('للبيع', 'For sale');
  String get _locationLabel => _locationSource == 'home2' ? _tr('العمل', 'Work')
    : _locationSource == 'current' ? _tr('الموقع الحالي', 'Current location') : _tr('المنزل', 'Home');
  String get _deliveryLabel => _deliveryMode == 'no_delivery' ? _tr('لا توجد خدمة توصيل', 'No delivery service')
    : _deliveryPriceByAgreement ? _tr('بعد الاتفاق', 'By agreement')
    : _deliveryPriceController.text.trim().isEmpty ? _tr('متوفرة، السعر غير محدد', 'Available, price not specified')
    : '${parseProductPublishPrice(_deliveryPriceController.text)} $_deliveryPriceCurrency';
  Widget _reviewValue(String label, TextEditingController controller) => PublishReviewRow(label: label,
      value: controller.text.trim().isEmpty ? _tr('غير محدد', 'Not provided') : controller.text.trim());

  Widget _reviewStep() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    PublishReviewSection(title: _tr('الصور', 'Photos'), arabic: _isArabic, onEdit: () => _goTo(0), child: _photos(editable: false)),
    const SizedBox(height: 12),
    PublishReviewSection(title: _tr('البيانات والمواصفات', 'Details and specifications'), arabic: _isArabic, onEdit: () => _goTo(1),
      child: Column(children: [
        _reviewValue(_tr('عنوان المنتج', 'Title'), _nameController),
        PublishReviewRow(label: _tr('القسم', 'Category'), value: _categories[_category] ?? _category),
        PublishReviewRow(label: _tr('الحالة', 'Condition'), value: _condition),
        _reviewValue(_tr('الوصف', 'Description'), _descriptionController),
        if (_category == 'cars') ...[
          _reviewValue(_tr('ماركة السيارة', 'Car brand'), _brandController),
          _reviewValue(_tr('كم (المسافة)', 'Mileage'), _kmController),
          _reviewValue(_tr('اللون', 'Color'), _colorController),
          _reviewValue(_tr('مناسب لأي سيارات', 'Compatible cars'), _compatibleCarsController),
        ] else if (_category == 'houses') ...[
          _reviewValue(_tr('المساحة (متر)', 'Area (sqm)'), _houseAreaController),
          _reviewValue(_tr('عدد الغرف', 'Rooms'), _houseRoomsController),
          _reviewValue(_tr('عدد الحمامات', 'Bathrooms'), _houseBathroomsController),
        ] else if (_category == 'clothes') ...[
          _reviewValue(_tr('المقاس', 'Size'), _clothesSizeController),
          _reviewValue(_tr('اللون', 'Color'), _colorController),
          _reviewValue(_tr('الخامة', 'Material'), _clothesMaterialController),
        ] else ...[
          _reviewValue(_tr('العلامة', 'Brand'), _brandController),
          _reviewValue(_tr('اللون', 'Color'), _colorController),
        ],
      ])),
    const SizedBox(height: 12),
    PublishReviewSection(title: _tr('السعر والموقع', 'Price and location'), arabic: _isArabic, onEdit: () => _goTo(2), child: Column(children: [
      PublishReviewRow(label: _tr('السعر', 'Price'), value: '${parseProductPublishPrice(_priceController.text)} $_currency'),
      PublishReviewRow(label: _tr('نوع العرض', 'Listing type'), value: _listingLabel),
      PublishReviewRow(label: _tr('التوصيل', 'Delivery'), value: _deliveryLabel),
      PublishReviewRow(label: _tr('المدينة', 'City'), value: _cities[_selectedCity] ?? _selectedCity),
      PublishReviewRow(label: _tr('مصدر الموقع', 'Location source'), value: _locationLabel),
      PublishReviewRow(label: _tr('الموقع', 'Location'), value: validProductPublishLocation(_listingLat, _listingLng)
        ? _tr('موقع تقريبي للعامة', 'Approximate public location') : _tr('يحتاج التحقق', 'Needs verification')),
    ])),
  ]);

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
          final parsed = parseProductPublishPrice(value ?? '');
          if (parsed == null) {
            return _tr('أدخل سعرا صحيحا', 'Enter valid price');
          }
        }
        if (controller == _deliveryPriceController && (value ?? '').trim().isNotEmpty && parseProductPublishPrice(value!) == null) {
          return _tr('أدخل سعراً صحيحاً', 'Enter valid price');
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
      isExpanded: true,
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
