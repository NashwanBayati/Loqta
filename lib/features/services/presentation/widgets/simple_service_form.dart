import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/iraq_governorates.dart';
import '../../../../core/models/service.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/services/saved_location_store.dart';
import '../../../../core/utils/public_listing_location.dart';
import '../../../../core/widgets/publish_wizard.dart';

/// The create and edit callers return success only after the actual operation
/// completes. The wizard owns the single route pop and keeps drafts on failure.
class SimpleServiceForm extends StatefulWidget {
  final Future<bool> Function(Service) onSubmit;
  final Service? initialService;

  /// Optional synthetic resolver used by tests; production uses the selected
  /// saved address or the platform's explicit current-location permission.
  final Future<({double? lat, double? lng})> Function(String source)?
      locationResolver;

  const SimpleServiceForm({
    super.key,
    required this.onSubmit,
    this.initialService,
    this.locationResolver,
  });

  @override
  State<SimpleServiceForm> createState() => _SimpleServiceFormState();
}

class _SimpleServiceFormState extends State<SimpleServiceForm> {
  final _detailsFormKey = GlobalKey<FormState>();
  final _priceFormKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _nameController = TextEditingController();
  final _ageController = TextEditingController();
  final _experienceController = TextEditingController();
  final _contactController = TextEditingController();
  final _salaryController = TextEditingController();

  late final String _draftId;
  int _step = 0;
  bool _submitting = false, _pickingImages = false;
  List<String> _selectedImagePaths = [];
  bool _hasTeam = false, _hasCar = false, _salaryByAgreement = false;
  String? _selectedCity;
  String _locationSource = 'home1';
  double? _locationLat, _locationLng;
  bool _resolvingLocation = false;
  final ImagePicker _picker = ImagePicker();

  bool get _isEditMode => widget.initialService != null;
  bool get _arabic => Localizations.localeOf(context).languageCode == 'ar';
  bool get _busy => _submitting || _pickingImages || _resolvingLocation;
  String _tr(String ar, String en) => _arabic ? ar : en;

  @override
  void initState() {
    super.initState();
    final s = widget.initialService;
    _draftId = s?.id ?? DateTime.now().millisecondsSinceEpoch.toString();
    if (s == null) return;
    _titleController.text = s.title;
    _descriptionController.text = s.description;
    _nameController.text = s.name;
    _ageController.text = s.age > 0 ? s.age.toString() : '';
    _experienceController.text = s.experienceYears.toString();
    _contactController.text = s.contact;
    _salaryByAgreement = s.salary.trim() == 'حسب الاتفاق' ||
        s.salary.trim().toLowerCase() == 'by agreement';
    _salaryController.text = _salaryByAgreement ? '' : s.salary;
    _selectedImagePaths = List<String>.from(s.images);
    _hasTeam = s.hasTeam;
    _hasCar = s.hasCar;
    // Keep existing legacy city data editable rather than asserting when its
    // stored value is not one of today's governorate dropdown entries.
    _selectedCity = s.city.trim().isEmpty ? null : s.city;
    _locationSource = const ['home1', 'home2', 'current'].contains(s.locationSource)
        ? s.locationSource! : 'home1';
    if (_validCoordinates(s.locationLat, s.locationLng)) {
      _locationLat = s.locationLat;
      _locationLng = s.locationLng;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _nameController.dispose();
    _ageController.dispose();
    _experienceController.dispose();
    _contactController.dispose();
    _salaryController.dispose();
    super.dispose();
  }

  void _notice(String ar, String en) {
    if (!mounted) return;
    showPublishNotice(context, _tr(ar, en));
  }

  Future<void> _pickImages({required bool camera}) async {
    if (_busy) return;
    final remaining = 3 - _selectedImagePaths.length;
    if (remaining <= 0) {
      _notice('الحد الأقصى 3 صور فقط', 'Maximum 3 photos');
      return;
    }
    setState(() => _pickingImages = true);
    try {
      final List<XFile> images;
      if (camera) {
        final image = await _picker.pickImage(source: ImageSource.camera,
          maxWidth: 1600, maxHeight: 1600, imageQuality: 100);
        images = image == null ? [] : [image];
      } else {
        images = await _picker.pickMultiImage(
          maxWidth: 1600, maxHeight: 1600, imageQuality: 100);
      }
      if (!mounted) return;
      if (images.isNotEmpty) {
        setState(() => _selectedImagePaths.addAll(
          images.take(remaining).map((image) => image.path)));
      }
    } catch (_) {
      _notice(
        camera ? 'تعذر فتح الكاميرا' : 'تعذر تحميل الصور',
        camera ? 'Unable to open camera' : 'Unable to select photos',
      );
    } finally {
      if (mounted) setState(() => _pickingImages = false);
    }
  }

  static bool _validCoordinates(double? lat, double? lng) =>
      lat != null && lng != null && lat.isFinite && lng.isFinite &&
      lat.abs() <= 90 && lng.abs() <= 180 && !(lat == 0 && lng == 0);

  bool get _hasLocation => _validCoordinates(_locationLat, _locationLng);

  Future<({double? lat, double? lng})?> _readLocation(String source) async {
    final injected = widget.locationResolver;
    if (injected != null) return injected(source);
    if (source == 'home1' || source == 'home2') {
      final auth = context.read<EnhancedAuthService>();
      final appUser = auth.appUser;
      try {
        final uid = auth.user?.uid;
        if (uid != null) {
          final saved = await SavedLocationStore(uid).load();
          final point = source == 'home1' ? saved.home : saved.work;
          if (point != null) return (lat: point.latitude, lng: point.longitude);
        }
      } catch (_) {}
      return source == 'home1'
          ? (lat: appUser?.homeAddress1Lat, lng: appUser?.homeAddress1Lng)
          : (lat: appUser?.homeAddress2Lat, lng: appUser?.homeAddress2Lng);
    }
    if (!await Geolocator.isLocationServiceEnabled()) {
      _notice('يرجى تفعيل خدمة الموقع', 'Please enable location services');
      return null;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      _notice('إذن الموقع مطلوب', 'Location permission is required');
      return null;
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 25),
      ),
    );
    return (lat: position.latitude, lng: position.longitude);
  }

  Future<bool> _resolveSelectedLocation() async {
    if (_resolvingLocation || _submitting || _pickingImages) return false;
    final source = _locationSource;
    setState(() {
      _resolvingLocation = true;
      // Do not retain coordinates from a different selected source, or
      // present a stale location as freshly verified after a failed refresh.
      _locationLat = null;
      _locationLng = null;
    });
    try {
      final value = await _readLocation(source);
      if (!mounted || source != _locationSource) return false;
      if (value == null || !_validCoordinates(value.lat, value.lng)) {
        if (source != 'current') {
          _notice('العنوان المختار غير محفوظ في حسابك',
              'This address is not saved in your account');
        }
        return false;
      }
      setState(() {
        _locationLat = value.lat;
        _locationLng = value.lng;
      });
      return true;
    } catch (_) {
      _notice('تعذر الحصول على الموقع. حاول مرة أخرى.',
          'Could not get location. Please try again.');
      return false;
    } finally {
      if (mounted) setState(() => _resolvingLocation = false);
    }
  }

  String? _required(String? value, String ar, String en) =>
      (value ?? '').trim().isEmpty ? _tr(ar, en) : null;

  String? _integer(String? value, {required bool age}) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return age
        ? _tr('العمر مطلوب', 'Age is required')
        : _tr('الخبرة مطلوبة', 'Experience is required');
    final n = int.tryParse(text);
    if (n == null || n < 0 || (age && n == 0)) {
      return _tr('أدخل رقمًا صحيحًا', 'Enter a valid whole number');
    }
    return null;
  }

  String? _validateDetails() =>
      _required(_titleController.text, 'العنوان مطلوب', 'Title is required') ??
      _required(_descriptionController.text, 'الوصف مطلوب', 'Description is required') ??
      _required(_nameController.text, 'الاسم مطلوب', 'Name is required') ??
      _integer(_ageController.text, age: true) ??
      _integer(_experienceController.text, age: false) ??
      _required(_contactController.text, 'رقم الاتصال مطلوب', 'Contact number is required');

  String? _validateCity() =>
      _required(_selectedCity, 'اختر المدينة', 'Choose a city');

  void _goTo(int step) {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _step = step);
  }

  Future<void> _next() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    switch (_step) {
      case 0:
        if (_selectedImagePaths.length > 3) {
          _notice('يرجى اختيار 3 صور كحد أقصى', 'Please keep no more than 3 photos');
          return;
        }
        _goTo(1);
        return;
      case 1:
        if (_detailsFormKey.currentState?.validate() != true ||
            _validateDetails() != null) return;
        _goTo(2);
        return;
      case 2:
        if (_priceFormKey.currentState?.validate() != true ||
            _validateCity() != null) return;
        if (!_hasLocation && !await _resolveSelectedLocation()) {
          _notice('حدد موقعًا صحيحًا للمنزل أو العمل أو الموقع الحالي',
              'Choose a valid home, work or current location');
          return;
        }
        if (mounted && _hasLocation) _goTo(3);
        return;
      case 3:
        await _submit();
        return;
    }
  }

  Future<void> _submit() async {
    if (_submitting || _busy) return;
    final detailsError = _validateDetails();
    if (_selectedImagePaths.length > 3) {
      _goTo(0);
      _notice('الحد الأقصى 3 صور فقط', 'Maximum 3 photos');
      return;
    }
    if (detailsError != null) {
      _goTo(1);
      _notice(detailsError, detailsError);
      return;
    }
    if (_validateCity() != null || !_hasLocation) {
      _goTo(2);
      _notice('اختر المدينة وحدد الموقع', 'Choose a city and confirm the location');
      return;
    }
    setState(() => _submitting = true);
    final existing = widget.initialService;
    final firstImageUnchanged = existing != null &&
        existing.images.isNotEmpty && _selectedImagePaths.isNotEmpty &&
        existing.images.first == _selectedImagePaths.first;
    final service = Service(
      id: _draftId,
      categoryId: existing?.categoryId,
      ownerId: existing?.ownerId ?? '',
      images: List<String>.of(_selectedImagePaths),
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      name: _nameController.text.trim(),
      city: _selectedCity!,
      age: int.parse(_ageController.text.trim()),
      experienceYears: int.parse(_experienceController.text.trim()),
      contact: _contactController.text.trim(),
      hasTeam: _hasTeam,
      hasCar: _hasCar,
      salary: _salaryByAgreement ? 'حسب الاتفاق' : _salaryController.text.trim(),
      locationSource: _locationSource,
      locationLat: approximatePublicCoordinate(_locationLat, latitude: true),
      locationLng: approximatePublicCoordinate(_locationLng, latitude: false),
      // Preserve the existing thumbnail only when the lead photo is unchanged.
      discoverThumbUrl: firstImageUnchanged ? existing?.discoverThumbUrl : null,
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
    try {
      final saved = await widget.onSubmit(service);
      if (!mounted) return;
      if (saved) {
        Navigator.of(context).pop();
        return;
      }
      // Caller can explain the specific error; keep every draft field visible.
    } catch (_) {
      _notice('تعذر حفظ الخدمة. بياناتك ما زالت محفوظة في النموذج.',
          'Could not save your service. Your draft is still here.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  InputDecoration _input(String label, {IconData? icon, String? hint}) =>
      InputDecoration(
        labelText: label, hintText: hint,
        prefixIcon: icon == null ? null : Icon(icon),
      );

  Widget _previewImage(String path) {
    Widget fallback() => ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.image_not_supported_outlined)),
    );
    if (kIsWeb || path.startsWith('http://') || path.startsWith('https://') ||
        path.startsWith('blob:')) {
      return Image.network(path, fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback());
    }
    return Image.file(File(path), fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback());
  }

  Widget _photoTiles({required bool removable}) {
    final colors = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8, runSpacing: 8,
      children: [
        for (var index = 0; index < _selectedImagePaths.length; index++)
          SizedBox(
            width: 92, height: 92,
            child: Stack(fit: StackFit.expand, children: [
              ClipRRect(borderRadius: BorderRadius.circular(12),
                child: _previewImage(_selectedImagePaths[index])),
              if (removable)
                PositionedDirectional(top: 0, end: 0,
                  child: IconButton(
                    tooltip: _tr('حذف الصورة', 'Remove photo'),
                    style: IconButton.styleFrom(backgroundColor: colors.surface),
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: _busy ? null : () =>
                        setState(() => _selectedImagePaths.removeAt(index)),
                  )),
            ]),
          ),
        if (_selectedImagePaths.length < 3 && removable)
          InkWell(
            onTap: _busy ? null : () => _pickImages(camera: false),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 92, height: 92,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.outlineVariant),
                color: colors.surfaceContainerHighest,
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.add_photo_alternate_outlined, color: colors.primary),
                const SizedBox(height: 4),
                Text(_tr('إضافة', 'Add')),
              ]),
            ),
          ),
      ],
    );
  }

  Widget _photos() => PublishSection(
    title: _tr('صور الخدمة', 'Service photos'),
    subtitle: _tr('اختيارية، يمكنك إضافة حتى 3 صور توضح عملك.',
        'Optional: add up to three photos of your work.'),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _photoTiles(removable: true),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        OutlinedButton.icon(
          onPressed: _busy || _selectedImagePaths.length >= 3
              ? null : () => _pickImages(camera: true),
          icon: const Icon(Icons.camera_alt_outlined),
          label: Text(_tr('الكاميرا', 'Camera')),
        ),
        OutlinedButton.icon(
          onPressed: _busy || _selectedImagePaths.length >= 3
              ? null : () => _pickImages(camera: false),
          icon: const Icon(Icons.photo_library_outlined),
          label: Text(_tr('المعرض', 'Gallery')),
        ),
        Text('${_selectedImagePaths.length}/3'),
      ]),
    ]),
  );

  Widget _details() => Form(
    key: _detailsFormKey,
    child: PublishSection(
      title: _tr('بيانات الخدمة', 'Service details'),
      subtitle: _tr('عرّف الناس بخدمتك وخبرتك.', 'Tell people about your service and experience.'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextFormField(
          key: const ValueKey('service_title'),
          controller: _titleController,
          decoration: _input(_tr('عنوان الخدمة *', 'Service title *'),
            icon: Icons.design_services_outlined,
            hint: _tr('مثال: صيانة مكيفات', 'e.g. AC repair')),
          validator: (v) => _required(v, 'العنوان مطلوب', 'Title is required'),
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const ValueKey('service_description'),
          controller: _descriptionController,
          maxLines: 3,
          decoration: _input(_tr('الوصف *', 'Description *')),
          validator: (v) => _required(v, 'الوصف مطلوب', 'Description is required'),
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const ValueKey('service_name'),
          controller: _nameController,
          decoration: _input(_tr('الاسم *', 'Name *'), icon: Icons.person_outline),
          validator: (v) => _required(v, 'الاسم مطلوب', 'Name is required'),
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const ValueKey('service_age'),
          controller: _ageController,
          keyboardType: TextInputType.number,
          decoration: _input(_tr('العمر *', 'Age *')),
          validator: (v) => _integer(v, age: true),
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const ValueKey('service_experience'),
          controller: _experienceController,
          keyboardType: TextInputType.number,
          decoration: _input(_tr('الخبرة (بالسنوات) *', 'Experience (years) *')),
          validator: (v) => _integer(v, age: false),
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const ValueKey('service_contact'),
          controller: _contactController,
          keyboardType: TextInputType.phone,
          textDirection: TextDirection.ltr,
          decoration: _input(_tr('رقم الاتصال *', 'Contact number *'), icon: Icons.phone_outlined),
          validator: (v) => _required(v, 'رقم الاتصال مطلوب', 'Contact number is required'),
        ),
        CheckboxListTile(
          value: _hasTeam,
          onChanged: (v) => setState(() => _hasTeam = v ?? false),
          contentPadding: EdgeInsets.zero,
          title: Text(_tr('لديه فريق عمل', 'Has a work team')),
        ),
        CheckboxListTile(
          value: _hasCar,
          onChanged: (v) => setState(() => _hasCar = v ?? false),
          contentPadding: EdgeInsets.zero,
          title: Text(_tr('لديه سيارة', 'Has a car')),
        ),
      ]),
    ),
  );

  String _locationLabel(String source) => switch (source) {
    'home1' => _tr('المنزل', 'Home'),
    'home2' => _tr('العمل', 'Work'),
    _ => _tr('الموقع الحالي', 'Current location'),
  };

  Widget _priceAndLocation() {
    final cityKeys = {
      for (final g in IraqGovernorates.all) g.nameEnglish,
      if (_selectedCity != null) _selectedCity!,
    };
    return Form(
      key: _priceFormKey,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PublishSection(
          title: _tr('السعر', 'Price'),
          subtitle: _tr('يمكنك كتابة الراتب المتوقع أو اختيار حسب الاتفاق.',
              'Enter the expected price, choose by agreement, or leave it unspecified.'),
          child: Column(children: [
            TextFormField(
              key: const ValueKey('service_salary'),
              controller: _salaryController,
              decoration: _input(_tr('الراتب المتوقع (اختياري)', 'Expected price (optional)'),
                icon: Icons.payments_outlined).copyWith(suffixText: 'IQD'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              enabled: !_salaryByAgreement,
              textDirection: TextDirection.ltr,
            ),
            CheckboxListTile(
              value: _salaryByAgreement,
              onChanged: (v) => setState(() => _salaryByAgreement = v ?? false),
              contentPadding: EdgeInsets.zero,
              title: Text(_tr('حسب الاتفاق', 'By agreement')),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        PublishSection(
          title: _tr('الموقع', 'Location'),
          subtitle: _tr('اختر المحافظة وحدد موقعك لحساب المسافة في اكتشف.',
              'Choose your governorate and confirm a location for Discover distances.'),
          child: Column(children: [
            DropdownButtonFormField<String>(
              key: const ValueKey('service_city'),
              initialValue: _selectedCity,
              isExpanded: true,
              decoration: _input(_tr('المدينة / المحافظة *', 'City / governorate *')),
              items: cityKeys.map((city) => DropdownMenuItem(
                value: city,
                child: Text(localizedIraqCity(city, arabic: _arabic)),
              )).toList(),
              onChanged: (v) => setState(() => _selectedCity = v),
              validator: (v) => _required(v, 'المدينة مطلوبة', 'City is required'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: const ValueKey('service_location'),
              initialValue: _locationSource,
              isExpanded: true,
              decoration: _input(_tr('مصدر الموقع *', 'Location source *')),
              items: ['home1', 'home2', 'current'].map((source) => DropdownMenuItem(
                value: source, child: Text(_locationLabel(source)),
              )).toList(),
              onChanged: _busy ? null : (source) async {
                if (source == null || source == _locationSource) return;
                setState(() {
                  _locationSource = source;
                  _locationLat = null;
                  _locationLng = null;
                });
                await _resolveSelectedLocation();
              },
            ),
            Row(children: [
              Icon(_hasLocation ? Icons.check_circle_outline : Icons.location_off_outlined,
                color: _hasLocation ? Colors.green : Theme.of(context).colorScheme.error),
              const SizedBox(width: 8),
              Expanded(child: Text(_resolvingLocation
                  ? _tr('جارٍ تحديد الموقع', 'Locating...')
                  : _hasLocation
                      ? _tr('تم تحديد الموقع', 'Location confirmed')
                      : _tr('الموقع غير محدد بعد', 'Location not confirmed yet'))),
              TextButton(onPressed: _busy ? null : _resolveSelectedLocation,
                child: Text(_tr('تحديث', 'Refresh'))),
            ]),
          ]),
        ),
      ]),
    );
  }

  Widget _review() {
    String yesNo(bool value) => value ? _tr('نعم', 'Yes') : _tr('لا', 'No');
    Widget row(String ar, String en, String value) =>
        PublishReviewRow(label: _tr(ar, en), value: value);
    final salary = _salaryByAgreement
        ? _tr('حسب الاتفاق', 'By agreement')
        : _salaryController.text.trim().isEmpty
            ? _tr('غير محدد', 'Not specified')
            : _salaryController.text.trim();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PublishReviewSection(
        title: _tr('الصور', 'Photos'), arabic: _arabic, onEdit: () => _goTo(0),
        child: _selectedImagePaths.isEmpty
            ? Text(_tr('لا توجد صور (اختياري)', 'No photos (optional)'))
            : _photoTiles(removable: false),
      ),
      const SizedBox(height: 12),
      PublishReviewSection(
        title: _tr('بيانات الخدمة', 'Service details'), arabic: _arabic,
        onEdit: () => _goTo(1),
        child: Column(children: [
          row('العنوان', 'Title', _titleController.text.trim()),
          row('الوصف', 'Description', _descriptionController.text.trim()),
          row('الاسم', 'Name', _nameController.text.trim()),
          row('العمر', 'Age', _ageController.text.trim()),
          row('سنوات الخبرة', 'Experience', _experienceController.text.trim()),
          row('رقم الاتصال', 'Contact', _contactController.text.trim()),
          row('فريق عمل', 'Work team', yesNo(_hasTeam)),
          row('سيارة', 'Car', yesNo(_hasCar)),
        ]),
      ),
      const SizedBox(height: 12),
      PublishReviewSection(
        title: _tr('السعر والموقع', 'Price and location'), arabic: _arabic,
        onEdit: () => _goTo(2),
        child: Column(children: [
          row('السعر', 'Price', salary),
          row('المحافظة', 'Governorate',
            localizedIraqCity(_selectedCity ?? '', arabic: _arabic)),
          row('مصدر الموقع', 'Location source', _locationLabel(_locationSource)),
          row('الموقع', 'Location',
            _hasLocation ? _tr('موقع تقريبي للعامة', 'Approximate public location') : _tr('غير محدد', 'Not confirmed')),
        ]),
      ),
      const SizedBox(height: 8),
      Text(_tr('راجع بياناتك قبل النشر.', 'Review your information before publishing.')),
    ]);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy && _step == 0,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && !_busy && _step > 0) _goTo(_step - 1);
    },
    child: Scaffold(
      appBar: AppBar(
        title: Text(_isEditMode
            ? _tr('تعديل الإعلان', 'Edit listing')
            : _tr('نشر إعلان', 'Publish listing')),
        leading: IconButton(
          tooltip: _tr('رجوع', 'Back'),
          onPressed: _busy ? null : () {
            if (_step > 0) {
              _goTo(_step - 1);
            } else {
              Navigator.of(context).pop();
            }
          },
          icon: const BackButtonIcon(),
        ),
      ),
      body: SafeArea(
        top: false,
        child: PublishWizardFrame(
          arabic: _arabic, isService: true, step: _step,
          body: switch (_step) {
            0 => _photos(),
            1 => _details(),
            2 => _priceAndLocation(),
            _ => _review(),
          },
          onBack: () {
            if (_busy) return;
            if (_step == 0) { Navigator.of(context).pop(); } else { _goTo(_step - 1); }
          },
          onNext: _busy ? null : _next,
          busy: _busy,
          nextLabel: _step == 3
              ? (_isEditMode ? _tr('حفظ التعديلات', 'Save changes')
                  : _tr('نشر الخدمة', 'Publish service'))
              : null,
        ),
      ),
    ),
  );
}
