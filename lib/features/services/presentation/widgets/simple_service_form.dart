import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/service.dart';
import '../../../../core/models/service_cv_data.dart';
import '../../../../core/models/listing_publish_model.dart';
import '../../../../core/constants/iraq_governorates.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/widgets/guided_listing_scaffold.dart';
import '../../../../core/widgets/listing_photos_editor.dart';

class SimpleServiceForm extends StatefulWidget {
  const SimpleServiceForm({
    super.key,
    required this.onSubmit,
    this.initialService,
    this.draftId,
  });
  final Future<bool> Function(Service) onSubmit;
  final Service? initialService;
  final String? draftId;
  @override
  State<SimpleServiceForm> createState() => _SimpleServiceFormState();
}

class _SimpleServiceFormState extends State<SimpleServiceForm> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _name = TextEditingController();
  final _experience = TextEditingController();
  final _salary = TextEditingController();
  List<ListingPhoto> _photos = [];
  bool _photosBusy = false,
      _byAgreement = true,
      _hasTeam = false,
      _hasCar = false,
      _suggestedName = false;
  String? _city, _category;
  String? _currency = 'IQD';
  late final String _draftId;
  String? _submittedFingerprint;
  bool get _editing => widget.initialService != null;
  bool get _ar => Localizations.localeOf(context).languageCode == 'ar';
  String _tr(String ar, String en) => _ar ? ar : en;
  Map<String, String> get _cities => {
    for (final g in IraqGovernorates.all)
      g.nameEnglish: _ar ? g.nameArabic : g.nameEnglish,
  };
  Map<String, String> get _categories {
    const english = {
      'الحرفية': 'Crafts',
      'الكهرباء': 'Electrical',
      'السباحة': 'Plumbing',
      'النقل': 'Transport',
      'التنظيف': 'Cleaning',
      'خدمات تقنية': 'Technology',
      'التصميم': 'Design',
      'الإصلاح': 'Repairs',
      'أعمال البناء': 'Construction',
      'أعمال الحدائق': 'Gardening',
    };
    return {
      for (final key in serviceCategories.keys)
        key: (_ar
            ? (key == 'السباحة' ? 'السباكة' : key)
            : (english[key] ?? key)),
      if (_category != null && !serviceCategories.containsKey(_category))
        _category!: _category!,
    };
  }

  @override
  void initState() {
    super.initState();
    final existing = widget.initialService;
    _draftId = existing?.id ?? widget.draftId ?? '';
    if (existing == null) return;
    _title.text = existing.title;
    _description.text = existing.description;
    _name.text = existing.name;
    _experience.text = existing.experienceYears > 0
        ? existing.experienceYears.toString()
        : '';
    _category = existing.categoryId;
    _city = IraqGovernorates.all
        .where(
          (g) =>
              g.nameEnglish.toLowerCase() == existing.city.toLowerCase() ||
              g.nameArabic == existing.city,
        )
        .firstOrNull
        ?.nameEnglish;
    final parsed = parseServiceSalary(existing.salary);
    _salary.text = parsed.amount;
    _currency = parsed.currency;
    _byAgreement = parsed.negotiated;
    _hasTeam = existing.hasTeam;
    _hasCar = existing.hasCar;
    _photos = existing.images
        .take(3)
        .where((url) => url.startsWith('http'))
        .map((url) => ListingPhoto(url))
        .toList();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_editing && !_suggestedName) {
      final auth = context.read<EnhancedAuthService>();
      final display = (auth.appUser?.name ?? auth.user?.displayName ?? '')
          .trim();
      if (_name.text.isEmpty && display.isNotEmpty) _name.text = display;
      _suggestedName = true;
    }
  }

  @override
  void dispose() {
    for (final c in [_title, _description, _name, _experience, _salary]) {
      c.dispose();
    }
    super.dispose();
  }

  bool _hasChanges() =>
      _editing ||
      _title.text.trim().isNotEmpty ||
      _description.text.trim().isNotEmpty ||
      _experience.text.trim().isNotEmpty ||
      _salary.text.trim().isNotEmpty ||
      _photos.isNotEmpty ||
      _city != null ||
      _category != null ||
      _hasTeam ||
      _hasCar ||
      !_byAgreement;
  void _message(String ar, String en) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_tr(ar, en))));
  bool _validate() {
    if (_photosBusy) {
      _message(
        'انتظر حتى تكتمل معاينة الصور.',
        'Wait for the photo selection.',
      );
      return false;
    }
    return _form.currentState?.validate() ?? false;
  }

  String _salaryValue() => _byAgreement
      ? 'حسب الاتفاق'
      : listingPriceLabel(
          listingPrice(_salary.text, _currency ?? '')!,
          _currency!,
        );
  int _years() =>
      int.tryParse(normalizeListingDigits(_experience.text.trim())) ?? 0;
  Future<bool> _publish() async {
    final auth = context.read<EnhancedAuthService>();
    final user = auth.user;
    if (user == null ||
        user.isAnonymous ||
        auth.isGuest ||
        (_editing && widget.initialService!.ownerId != user.uid)) {
      _message(
        'لا يمكن نشر هذا الإعلان دون تسجيل الدخول بصاحب الحساب.',
        'Sign in as the listing owner to publish.',
      );
      return false;
    }
    if (_draftId.isEmpty ||
        _city == null ||
        _category == null ||
        (!_byAgreement && listingPrice(_salary.text, _currency ?? '') == null))
      return false;
    final salary = _salaryValue();
    final signature = jsonEncode([
      _title.text.trim(),
      _description.text.trim(),
      _name.text.trim(),
      _city,
      _category,
      salary,
      _years(),
      _hasTeam,
      _hasCar,
      _photos.map((p) => p.path).toList(),
    ]);
    if (!_editing &&
        _submittedFingerprint != null &&
        signature != _submittedFingerprint) {
      _message(
        'نتيجة المحاولة السابقة غير مؤكدة. راجع إعلاناتك قبل تغيير مسودة النشر.',
        'The previous attempt is unconfirmed. Check your listings before changing this draft.',
      );
      return false;
    }
    _submittedFingerprint = signature;
    final existing = widget.initialService;
    final service = Service(
      categoryId: _category,
      id: _draftId,
      ownerId: user.uid,
      images: _photos.map((p) => p.path).toList(),
      title: _title.text.trim(),
      description: _description.text.trim(),
      name: _name.text.trim(),
      city: _city!,
      age: 0,
      experienceYears: _years(),
      contact: '',
      hasTeam: _hasTeam,
      hasCar: _hasCar,
      salary: salary,
      postedAt: existing?.postedAt ?? DateTime.now(),
      isFavorite: existing?.isFavorite ?? false,
      isLiked: existing?.isLiked ?? false,
      savedBy: existing?.savedBy ?? const [],
      likedBy: existing?.likedBy ?? const [],
      likeCount: existing?.likeCount ?? 0,
      viewCount: existing?.viewCount ?? 0,
      relevanceScore: existing?.relevanceScore ?? 50,
      freshnessScore: existing?.freshnessScore ?? 100,
      qualityScore: existing?.qualityScore ?? 0,
      engagementScore: existing?.engagementScore ?? 0,
      ratingScore: existing?.ratingScore ?? 0,
      discoverScore: existing?.discoverScore ?? 0,
      isBoosted: existing?.isBoosted ?? false,
      boostUntil: existing?.boostUntil,
    );
    final result = await widget.onSubmit(service);
    if (!result && mounted)
      _message(
        'لم يتأكد نشر الإعلان. بقيت المسودة كما هي.',
        'Publishing was not confirmed. Your draft is preserved.',
      );
    return result;
  }

  Widget _field(
    TextEditingController c,
    String label, {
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
    ValueChanged<String?> changed,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DropdownButtonFormField<String>(
      initialValue: options.containsKey(value) ? value : null,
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
      validator: (v) => v == null ? _tr('اختر قيمة', 'Choose an option') : null,
    ),
  );
  Widget _editor() => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.handyman_outlined),
            const SizedBox(width: 8),
            Text(
              _tr('نوع الإعلان: خدمة', 'Listing type: Service'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ListingPhotosEditor(
          photos: _photos,
          onChanged: (value) => setState(() => _photos = value),
          onBusyChanged: (value) => _photosBusy = value,
          requiredPhoto: false,
        ),
        const SizedBox(height: 18),
        _field(
          _title,
          _tr('عنوان الخدمة *', 'Service title *'),
          required: true,
        ),
        _select(
          _tr('الفئة *', 'Category *'),
          _category,
          _categories,
          (v) => setState(() => _category = v),
        ),
        _field(
          _description,
          _tr('الوصف *', 'Description *'),
          required: true,
          max: 2000,
          lines: 4,
        ),
        _field(
          _name,
          _tr('اسم الجهة الظاهر في الإعلان *', 'Public provider name *'),
          required: true,
        ),
        _select(
          _tr('المحافظة *', 'Governorate *'),
          _city,
          _cities,
          (v) => setState(() => _city = v),
        ),
        ListingInfoCard(
          title: _tr('تواصل من داخل التطبيق', 'Contact in the app'),
          body: _tr(
            'لا نطلب رقم الهاتف أو العمر ولا نشارك عنوان المنزل أو إحداثياته. اسم الجهة والوصف والموقع العام يظهرون للجميع. لا تضع بيانات خاصة في الوصف أو الصور.',
            'No phone number, age, home address or coordinates are collected in this form. Your provider name, description and governorate are public. Keep personal details out of descriptions and photos.',
          ),
          icon: Icons.shield_outlined,
        ),
        const SizedBox(height: 14),
        Text(
          _tr('تكلفة الخدمة', 'Service price'),
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              selected: _byAgreement,
              label: Text(_tr('حسب الاتفاق', 'By agreement')),
              onSelected: (_) => setState(() => _byAgreement = true),
            ),
            ChoiceChip(
              selected: !_byAgreement,
              label: Text(_tr('سعر محدد', 'Fixed amount')),
              onSelected: (_) => setState(() => _byAgreement = false),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (!_byAgreement) ...[
          _field(
            _salary,
            _tr('المبلغ *', 'Amount *'),
            keyboard: const TextInputType.numberWithOptions(decimal: true),
            max: 32,
            validator: (v) => listingPrice(v ?? '', _currency ?? '') == null
                ? _tr(
                    'أدخل مبلغاً صحيحاً وحدد العملة',
                    'Enter a valid amount and currency',
                  )
                : null,
          ),
          _select(_tr('العملة *', 'Currency *'), _currency, {
            'IQD': _tr('دينار عراقي (IQD)', 'Iraqi dinar (IQD)'),
            'USD': _tr('دولار (USD)', 'US dollar (USD)'),
          }, (v) => setState(() => _currency = v)),
        ],
        _field(
          _experience,
          _tr('سنوات الخبرة (اختياري)', 'Years of experience (optional)'),
          keyboard: TextInputType.number,
          max: 3,
          validator: (v) {
            if ((v ?? '').trim().isEmpty) return null;
            final n = int.tryParse(normalizeListingDigits(v!.trim()));
            return n == null || n < 0 || n > 80
                ? _tr('أدخل عدد سنوات صحيحاً', 'Enter a valid number of years')
                : null;
          },
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(_tr('فريق عمل متاح', 'Team available')),
          value: _hasTeam,
          onChanged: (v) => setState(() => _hasTeam = v ?? false),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(_tr('وسيلة نقل متاحة', 'Transport available')),
          value: _hasCar,
          onChanged: (v) => setState(() => _hasCar = v ?? false),
        ),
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
  Widget _review(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ListingReviewPhotos(photos: _photos),
      const SizedBox(height: 14),
      Text(
        _title.text.trim(),
        style: Theme.of(context).textTheme.headlineSmall
            ?.copyWith(fontWeight: FontWeight.bold),
      ),
      Text(
        _byAgreement
            ? _tr('السعر حسب الاتفاق', 'Price by agreement')
            : _salaryValue(),
        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          Chip(label: Text(_categories[_category] ?? '')),
          Chip(
            avatar: const Icon(Icons.location_on_outlined),
            label: Text(_cities[_city] ?? ''),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Text(
        _tr('الجهة: ${_name.text.trim()}', 'Provider: ${_name.text.trim()}'),
      ),
      if (_years() > 0)
        Text(_tr('${_years()} سنوات خبرة', '${_years()} years of experience')),
      if (_hasTeam) Text(_tr('فريق عمل متاح', 'Team available')),
      if (_hasCar) Text(_tr('وسيلة نقل متاحة', 'Transport available')),
      const SizedBox(height: 14),
      Text(_description.text.trim()),
      const SizedBox(height: 14),
      ListingInfoCard(
        title: _tr('بيانات عامة فقط', 'Public information only'),
        body: _tr(
          'سيظهر الإعلان والموقع العام والصور واسم الجهة. التواصل من داخل التطبيق فقط.',
          'The listing, governorate, photos and provider name are public. Contact through in-app messaging.',
        ),
        icon: Icons.shield_outlined,
      ),
    ],
  );
  @override
  Widget build(BuildContext context) => GuidedListingScaffold(
    title: _editing
        ? _tr('تعديل إعلان الخدمة', 'Edit service listing')
        : _tr('إنشاء إعلان', 'Create listing'),
    editing: _editing,
    editor: _editor(),
    reviewBuilder: _review,
    validate: _validate,
    onPublish: _publish,
    hasChanges: _hasChanges,
  );
}
