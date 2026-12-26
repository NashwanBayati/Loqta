import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/iraq_governorates.dart';
import '../../../../core/models/listing_publish_model.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/services/product_service.dart';
import '../../../../core/widgets/guided_listing_scaffold.dart';
import '../../../../core/widgets/listing_photos_editor.dart';

class ProductUploadPage extends StatefulWidget {
  const ProductUploadPage({super.key});
  @override
  State<ProductUploadPage> createState() => _ProductUploadPageState();
}

class _ProductUploadPageState extends State<ProductUploadPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _brand = TextEditingController();
  final _color = TextEditingController();
  final _km = TextEditingController();
  final _compatibleCars = TextEditingController();
  final _houseArea = TextEditingController();
  final _houseRooms = TextEditingController();
  final _houseBathrooms = TextEditingController();
  final _clothesSize = TextEditingController();
  final _clothesMaterial = TextEditingController();
  final _deliveryPrice = TextEditingController();
  List<ListingPhoto> _photos = [];
  bool _photosBusy = false;
  String? _category;
  String? _city;
  String? _condition;
  String _listingMode = 'sell';
  String _deliveryMode = 'no_delivery';
  bool _deliveryByAgreement = true;
  String _currency = 'IQD';
  String _deliveryCurrency = 'IQD';
  String? _draftId;
  String? _submittedFingerprint;

  bool get _ar => Localizations.localeOf(context).languageCode == 'ar';
  String _tr(String ar, String en) => _ar ? ar : en;
  Map<String, String> get _categories => {
    'cars': _tr('سيارات', 'Cars'),
    'houses': _tr('عقارات', 'Real estate'),
    'clothes': _tr('ملابس', 'Clothing'),
    'electronics': _tr('إلكترونيات', 'Electronics'),
    'home': _tr('منزل ومطبخ', 'Home & kitchen'),
    'other': _tr('أخرى', 'Other'),
  };
  Map<String, String> get _cities => {
    for (final gov in IraqGovernorates.all)
      gov.nameEnglish: _ar ? gov.nameArabic : gov.nameEnglish,
  };
  Map<String, String> get _conditions => {
    'new': _tr('جديد', 'New'),
    'used': _tr('مستعمل', 'Used'),
    'needs_repair': _tr('يحتاج صيانة', 'Needs repair'),
  };
  Map<String, String> get _modes => {
    'sell': _tr('للبيع', 'For sale'),
    'rent': _tr('للإيجار', 'For rent'),
    'both': _tr('للبيع أو للإيجار', 'Sale or rent'),
  };
  Map<String, String> get _currencies => {
    'IQD': _tr('دينار عراقي (IQD)', 'Iraqi dinar (IQD)'),
    'USD': _tr('دولار (USD)', 'US dollar (USD)'),
  };
  List<TextEditingController> get _controllers => [
    _name,
    _description,
    _price,
    _brand,
    _color,
    _km,
    _compatibleCars,
    _houseArea,
    _houseRooms,
    _houseBathrooms,
    _clothesSize,
    _clothesMaterial,
    _deliveryPrice,
  ];
  bool _hasChanges() =>
      _photos.isNotEmpty ||
      _category != null ||
      _city != null ||
      _condition != null ||
      _currency != 'IQD' ||
      _listingMode != 'sell' ||
      _deliveryMode != 'no_delivery' ||
      _controllers.any((c) => c.text.trim().isNotEmpty);
  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _message(String ar, String en) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_tr(ar, en))));
  bool _member(EnhancedAuthService auth) =>
      auth.user != null && !auth.user!.isAnonymous && !auth.isGuest;
  bool _validate() {
    if (_photosBusy) {
      _message(
        'انتظر حتى تكتمل معاينة الصور.',
        'Wait for the photo selection to finish.',
      );
      return false;
    }
    if (_photos.isEmpty) {
      _message('أضف صورة واحدة على الأقل.', 'Add at least one photo.');
      return false;
    }
    return _form.currentState?.validate() ?? false;
  }

  Map<String, dynamic> _attributes() {
    final attributes = <String, dynamic>{
      'city': _city!,
      'listingMode': _listingMode,
      'deliveryMode': _deliveryMode,
    };
    void add(String key, TextEditingController controller) {
      if (controller.text.trim().isNotEmpty)
        attributes[key] = controller.text.trim();
    }

    add('brand', _brand);
    add('color', _color);
    if (_category == 'cars') {
      add('km', _km);
      add('compatibleCars', _compatibleCars);
    }
    if (_category == 'houses') {
      add('area', _houseArea);
      add('rooms', _houseRooms);
      add('bathrooms', _houseBathrooms);
    }
    if (_category == 'clothes') {
      add('size', _clothesSize);
      add('material', _clothesMaterial);
      if (_clothesSize.text.trim().isNotEmpty)
        attributes['sizes'] = [_clothesSize.text.trim()];
    }
    if (_deliveryMode == 'delivery_available') {
      attributes['deliveryPriceByAgreement'] = _deliveryByAgreement;
      if (!_deliveryByAgreement) {
        attributes['deliveryPriceCurrency'] = _deliveryCurrency;
        attributes['deliveryPrice'] = listingPrice(
          _deliveryPrice.text,
          _deliveryCurrency,
          allowZero: true,
        )!;
      }
    }
    return attributes;
  }

  Future<bool> _publish() async {
    final auth = context.read<EnhancedAuthService>();
    if (!_member(auth)) {
      _message('سجل الدخول قبل نشر الإعلان.', 'Sign in before publishing.');
      return false;
    }
    final amount = listingPrice(_price.text, _currency);
    if (amount == null ||
        _category == null ||
        _city == null ||
        _condition == null ||
        _photos.isEmpty ||
        (_deliveryMode == 'delivery_available' &&
            !_deliveryByAgreement &&
            listingPrice(
                  _deliveryPrice.text,
                  _deliveryCurrency,
                  allowZero: true,
                ) ==
                null))
      return false;
    final fingerprint = jsonEncode([
      _name.text.trim(),
      _description.text.trim(),
      amount,
      _category,
      _city,
      _condition,
      _currency,
      _attributes(),
      _photos.map((p) => p.path).toList(),
    ]);
    if (_submittedFingerprint != null && _submittedFingerprint != fingerprint) {
      _message(
        'تعذر تأكيد نتيجة المحاولة السابقة. راجع إعلاناتك قبل تغيير المسودة أو بدء إعلان آخر.',
        'The previous attempt is unconfirmed. Check your listings before changing this draft or starting another.',
      );
      return false;
    }
    _submittedFingerprint = fingerprint;
    final service = context.read<ProductService>();
    _draftId ??= service.newListingDraftId();
    final uid = auth.user!.uid;
    final display = (auth.appUser?.name ?? auth.user?.displayName ?? '').trim();
    final success = await service.uploadProduct(
      draftId: _draftId,
      name: _name.text.trim(),
      description: _description.text.trim(),
      price: amount,
      imageUrl: _photos.first.path,
      images: _photos.map((p) => p.path).toList(),
      category: _category!,
      sellerId: uid,
      sellerName: display.isNotEmpty ? display : _tr('بائع', 'Seller'),
      sellerAvatar: auth.appUser?.profileImageUrl ?? '',
      city: _city!,
      brand: _brand.text.trim(),
      colors: _color.text.trim().isEmpty ? [] : [_color.text.trim()],
      currency: _currency,
      condition: _condition!,
      attributes: _attributes(),
    );
    if (mounted) {
      if (success)
        _message('تم تأكيد نشر إعلانك.', 'Your listing was published.');
      else
        _message(
          'لم يتأكد نشر الإعلان. راجع الاتصال وأعد المحاولة من هذه المسودة.',
          'Publishing was not confirmed. Check your connection and retry this draft.',
        );
    }
    return success;
  }

  Widget _field(
    TextEditingController c,
    String label, {
    String? hint,
    bool required = false,
    int max = 120,
    int lines = 1,
    TextInputType? keyboard,
    String? Function(String?)? validator,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: c,
      maxLength: max,
      maxLines: lines,
      keyboardType: keyboard,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        counterText: '',
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      validator:
          validator ??
          (v) => required && (v ?? '').trim().isEmpty
              ? _tr('هذا الحقل مطلوب', 'Required field')
              : null,
    ),
  );
  Widget _select(
    String label,
    String? value,
    Map<String, String> options,
    ValueChanged<String?> changed, {
    bool required = true,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      items: options.entries
          .map(
            (e) => DropdownMenuItem(
              value: e.key,
              child: Text(e.value, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: changed,
      validator: (v) =>
          required && v == null ? _tr('اختر قيمة', 'Choose an option') : null,
    ),
  );
  Widget _money(
    TextEditingController c,
    String label,
    String currency,
    ValueChanged<String?> onCurrency, {
    bool allowZero = false,
  }) => LayoutBuilder(
    builder: (context, constraints) {
      final price = _field(
        c,
        label,
        hint: _tr('مثال: 385000', 'e.g. 385000'),
        keyboard: const TextInputType.numberWithOptions(decimal: true),
        validator: (v) =>
            listingPrice(v ?? '', currency, allowZero: allowZero) == null
            ? _tr(
                'أدخل مبلغاً صحيحاً بالعملة المختارة',
                'Enter a valid amount in the selected currency',
              )
            : null,
        max: 32,
      );
      final unit = _select(
        _tr('العملة', 'Currency'),
        currency,
        _currencies,
        onCurrency,
      );
      if (constraints.maxWidth < 350) return Column(children: [price, unit]);
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 3, child: price),
          const SizedBox(width: 8),
          Expanded(flex: 2, child: unit),
        ],
      );
    },
  );
  Widget _editor() => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _typeChip(),
        const SizedBox(height: 14),
        ListingPhotosEditor(
          photos: _photos,
          onChanged: (value) => setState(() => _photos = value),
          onBusyChanged: (value) => _photosBusy = value,
          requiredPhoto: true,
        ),
        const SizedBox(height: 18),
        _field(
          _name,
          _tr('عنوان الإعلان *', 'Listing title *'),
          hint: _tr(
            'مثال: هاتف ذكي بحالة ممتازة',
            'e.g. Smartphone in excellent condition',
          ),
          required: true,
        ),
        _select(
          _tr('الفئة *', 'Category *'),
          _category,
          _categories,
          (v) => setState(() => _category = v),
        ),
        _money(_price, _tr('السعر *', 'Price *'), _currency, (v) {
          if (v != null) setState(() => _currency = v);
        }),
        _select(
          _tr('حالة المنتج *', 'Item condition *'),
          _condition,
          _conditions,
          (v) => setState(() => _condition = v),
        ),
        _select(
          _tr('المحافظة *', 'Governorate *'),
          _city,
          _cities,
          (v) => setState(() => _city = v),
        ),
        ListingInfoCard(
          title: _tr('موقع الإعلان العام', 'Public listing location'),
          body: _tr(
            'نعرض المحافظة فقط، ولا نستخدم عنوان المنزل أو GPS. لا تضع معلومات اتصال أو عنواناً خاصاً في الوصف أو الصور.',
            'Only the governorate is published; no home address or GPS. Keep personal contact and address information out of descriptions and photos.',
          ),
          icon: Icons.location_on_outlined,
        ),
        const SizedBox(height: 14),
        _select(_tr('نوع العرض', 'Listing type'), _listingMode, _modes, (v) {
          if (v != null) setState(() => _listingMode = v);
        }),
        _field(
          _description,
          _tr('الوصف *', 'Description *'),
          required: true,
          max: 2000,
          lines: 4,
          hint: _tr(
            'اذكر حالة المنتج والتفاصيل المهمة.',
            'Describe the condition and important details.',
          ),
        ),
        _select(
          _tr('التوصيل', 'Delivery'),
          _deliveryMode,
          {
            'no_delivery': _tr('لا يوجد توصيل', 'No delivery'),
            'delivery_available': _tr(
              'التوصيل متاح بالاتفاق مع البائع',
              'Delivery available by arrangement',
            ),
          },
          (v) {
            if (v != null) setState(() => _deliveryMode = v);
          },
        ),
        if (_deliveryMode == 'delivery_available') ...[
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              _tr('تكلفة التوصيل حسب الاتفاق', 'Delivery fee by agreement'),
            ),
            value: _deliveryByAgreement,
            onChanged: (v) => setState(() => _deliveryByAgreement = v ?? true),
          ),
          if (!_deliveryByAgreement)
            _money(
              _deliveryPrice,
              _tr('تكلفة التوصيل', 'Delivery fee'),
              _deliveryCurrency,
              (v) {
                if (v != null) setState(() => _deliveryCurrency = v);
              },
              allowZero: true,
            ),
        ],
        ExpansionTile(
          title: Text(
            _tr('تفاصيل إضافية (اختياري)', 'Extra details (optional)'),
          ),
          children: [
            _field(_brand, _tr('العلامة التجارية', 'Brand')),
            _field(_color, _tr('اللون', 'Color')),
            if (_category == 'cars') ...[
              _field(
                _km,
                _tr('المسافة (كم)', 'Mileage (km)'),
                keyboard: TextInputType.number,
              ),
              _field(
                _compatibleCars,
                _tr('متوافق مع السيارات', 'Compatible cars'),
              ),
            ],
            if (_category == 'houses') ...[
              _field(
                _houseArea,
                _tr('المساحة', 'Area'),
                keyboard: TextInputType.number,
              ),
              _field(
                _houseRooms,
                _tr('عدد الغرف', 'Rooms'),
                keyboard: TextInputType.number,
              ),
              _field(
                _houseBathrooms,
                _tr('الحمامات', 'Bathrooms'),
                keyboard: TextInputType.number,
              ),
            ],
            if (_category == 'clothes') ...[
              _field(_clothesSize, _tr('المقاس', 'Size')),
              _field(_clothesMaterial, _tr('الخامة', 'Material')),
            ],
          ],
        ),
        const SizedBox(height: 10),
        ListingInfoCard(
          title: _tr('الخطوة التالية: مراجعة الإعلان', 'Next: Review listing'),
          body: _tr(
            'لن ينشر شيء قبل أن تؤكد المعاينة.',
            'Nothing is published before you confirm the preview.',
          ),
          icon: Icons.check_circle_outline,
        ),
      ],
    ),
  );
  Widget _typeChip() => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        const Icon(Icons.inventory_2_outlined),
        const SizedBox(width: 10),
        Text(
          _tr('نوع الإعلان: منتج', 'Listing type: Product'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ],
    ),
  );
  Widget _review(BuildContext context) {
    final attributes = _attributes();
    final extras = {
      _tr('العلامة', 'Brand'): attributes['brand'],
      _tr('اللون', 'Color'): attributes['color'],
      _tr('المسافة', 'Mileage'): attributes['km'],
      _tr('متوافق مع', 'Compatible with'): attributes['compatibleCars'],
      _tr('المساحة', 'Area'): attributes['area'],
      _tr('الغرف', 'Rooms'): attributes['rooms'],
      _tr('الحمامات', 'Bathrooms'): attributes['bathrooms'],
      _tr('المقاس', 'Size'): attributes['size'],
      _tr('الخامة', 'Material'): attributes['material'],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListingReviewPhotos(photos: _photos),
        const SizedBox(height: 18),
        Text(
          _name.text.trim(),
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(
          listingPriceLabel(listingPrice(_price.text, _currency)!, _currency),
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            Chip(label: Text(_categories[_category] ?? '')),
            Chip(label: Text(_conditions[_condition] ?? '')),
            Chip(label: Text(_modes[_listingMode] ?? '')),
            Chip(
              avatar: const Icon(Icons.location_on_outlined),
              label: Text(_cities[_city] ?? ''),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          _tr('الوصف', 'Description'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text(_description.text.trim()),
        const SizedBox(height: 14),
        Text(
          _tr('التوصيل', 'Delivery'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text(
          _deliveryMode == 'no_delivery'
              ? _tr('لا يوجد توصيل', 'No delivery')
              : _deliveryByAgreement
              ? _tr('حسب الاتفاق مع البائع', 'By arrangement with seller')
              : listingPriceLabel(
                  listingPrice(
                    _deliveryPrice.text,
                    _deliveryCurrency,
                    allowZero: true,
                  )!,
                  _deliveryCurrency,
                ),
        ),
        for (final row in extras.entries)
          if (row.value != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(row.key),
              subtitle: Text('${row.value}'),
            ),
        const SizedBox(height: 12),
        ListingInfoCard(
          title: _tr('المعلومات العامة', 'Public information'),
          body: _tr(
            'سيظهر الإعلان وموقع المحافظة والصور والوصف فقط للجميع. التواصل يتم بالمراسلة داخل التطبيق.',
            'The listing, governorate, photos and description are public. Contact takes place through in-app messaging.',
          ),
          icon: Icons.shield_outlined,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<EnhancedAuthService>();
    if (!_member(auth))
      return Scaffold(
        appBar: AppBar(title: Text(_tr('إنشاء إعلان', 'Create listing'))),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _tr(
                    'سجل الدخول حتى تنشر إعلاناً.',
                    'Sign in to publish a listing.',
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.pushNamed(context, '/auth'),
                  child: Text(_tr('تسجيل الدخول', 'Sign in')),
                ),
              ],
            ),
          ),
        ),
      );
    return GuidedListingScaffold(
      title: _tr('إنشاء إعلان', 'Create listing'),
      editor: _editor(),
      reviewBuilder: _review,
      validate: _validate,
      onPublish: _publish,
      hasChanges: _hasChanges,
    );
  }
}
