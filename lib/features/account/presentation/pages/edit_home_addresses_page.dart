import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';
import '../../../../core/services/enhanced_auth_service.dart';

import '../../../../core/constants/iraq_governorates.dart';
import '../../../../core/services/saved_location_store.dart';
import '../../../../core/utils/map_destination.dart';
import '../../../../core/widgets/map_app_picker.dart';
import '../../../../core/widgets/custom_app_bar.dart';

class EditHomeAddressesPage extends StatefulWidget {
  final int? initialSlot;
  const EditHomeAddressesPage({super.key, this.initialSlot});

  @override
  State<EditHomeAddressesPage> createState() => _EditHomeAddressesPageState();
}

class _EditHomeAddressesPageState extends State<EditHomeAddressesPage> {
  SavedLocationStore? _store;
  SavedLocations _locations = const SavedLocations();
  bool _loading = true;
  bool _loadFailed = false;
  int? _busySlot;
  bool get _ar => Localizations.localeOf(context).languageCode == 'ar';
  String _tr(String ar, String en) => _ar ? ar : en;
  String _slotName(int slot) =>
      slot == 1 ? _tr('المنزل', 'Home') : _tr('العمل', 'Work');

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    if (user != null && !user.isAnonymous) {
      _store = SavedLocationStore(user.uid);
    }
    _load();
  }

  Future<void> _load() async {
    if (_store == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    if (mounted) setState(() { _loading = true; _loadFailed = false; });
    try {
      final locations = await _store!.load();
      if (mounted) setState(() => _locations = locations);
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  String _governorate(double lat, double lng) {
    // The label is merely a nearest-governorate approximation, not the pin.
    if (lat < 29 || lat > 37.5 || lng < 38 || lng > 49) {
      return 'خارج العراق';
    }
    return IraqGovernorates.getNearestGovernorate(lat, lng).nameArabic;
  }

  Future<void> _openMap({double? lat, double? lng}) async {
    if (lat != null && lng != null) {
      final point = MapDestination.fromCoordinates(lat, lng);
      if (point != null) await showMapAppPicker(context, point);
      return;
    }
    // The manual setup instructions require a map that can copy pin coordinates.
    final url = Uri.parse('https://www.google.com/maps/');
    try {
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        _message(_tr('تعذر فتح الخريطة.', 'Unable to open the map.'));
      }
    } catch (_) {
      _message(_tr('تعذر فتح الخريطة.', 'Unable to open the map.'));
    }
  }

  Future<void> _capture(int slot) async {
    if (_busySlot != null) return;
    setState(() => _busySlot = slot);
    try {
      if (!kIsWeb && !await Geolocator.isLocationServiceEnabled()) {
        _message(_tr('يرجى تفعيل خدمة الموقع (GPS).', 'Enable location services first.'));
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _message(_tr('لم يتم منح إذن الموقع. راجع إعدادات الجهاز أو استخدم الخريطة.',
          'Location permission is not available. Check settings or choose a map pin.'));
        return;
      }
      final point = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (!mounted) return;
      await _confirmPoint(slot, point.latitude, point.longitude,
          accuracy: point.accuracy);
    } catch (_) {
      _message(_tr('تعذر تحديد الموقع. أعد المحاولة أو اختر نقطة من الخريطة.',
        'Could not get your location. Try again or select a map pin.'));
    } finally {
      if (mounted) setState(() => _busySlot = null);
    }
  }

  Future<void> _manual(int slot) async {
    if (_busySlot != null) return;
    final previous = _locations.forSlot(slot);
    final controller = TextEditingController(
      text: previous == null ? '' : '${previous.latitude}, ${previous.longitude}',
    );
    final point = await showDialog<(double, double)>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          final value = SavedLocation.parseCoordinates(controller.text);
          return AlertDialog(
            title: Text(_tr('تحديد موقع ${_slotName(slot)}', 'Choose ${_slotName(slot)} on a map')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(_tr(
                    'افتح الخريطة، اضغط مطولاً على النقطة المطلوبة وانسخ الإحداثيات، ثم ألصقها هنا. لا تحتاج اسم الشارع أو رقم المنزل.',
                    'Open the map, drop a pin and copy its coordinates here. No street or house number needed.')),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => _openMap(),
                    icon: const Icon(Icons.map_outlined),
                    label: Text(_tr('افتح الخريطة', 'Open map')),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('saved-location-coordinates'),
                    controller: controller,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: _tr('الإحداثيات أو رابط الخريطة الكامل', 'Coordinates or full map link'),
                      hintText: '33.12345, 44.12345',
                      errorText: controller.text.trim().isNotEmpty && value == null
                          ? _tr('أدخل إحداثيات صحيحة؛ الروابط المختصرة غير مدعومة.', 'Enter valid coordinates; short links are not supported.')
                          : null,
                    ),
                    onChanged: (_) => update(() {}),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context),
                child: Text(_tr('إلغاء', 'Cancel'))),
              FilledButton(
                key: const Key('preview-map-pin'),
                onPressed: value == null ? null : () => Navigator.pop(context, value),
                child: Text(_tr('معاينة النقطة', 'Preview pin')),
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();
    if (point == null || !mounted) return;
    setState(() => _busySlot = slot);
    try {
      await _confirmPoint(slot, point.$1, point.$2);
    } finally {
      if (mounted) setState(() => _busySlot = null);
    }
  }

  Future<void> _confirmPoint(int slot, double lat, double lng, {double? accuracy}) async {
    var governorate = _governorate(lat, lng);
    final confirmed = await showDialog<SavedLocation>(
      context: context,
      builder: (context) => StatefulBuilder(builder: (context, update) {
        final point = SavedLocation(governorate: governorate, latitude: lat, longitude: lng);
        return AlertDialog(
          title: Text(_tr('حفظ موقع ${_slotName(slot)}', 'Save ${_slotName(slot)} location')),
          content: SingleChildScrollView(child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.location_on_rounded, size: 44, color: Color(0xFFF97316)),
              Text('${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}',
                textAlign: TextAlign.center, textDirection: TextDirection.ltr,
                style: const TextStyle(fontWeight: FontWeight.w700)),
              if (accuracy != null && accuracy.isFinite && accuracy >= 0)
                Text(_tr('دقة الجهاز التقريبية: ${accuracy.round()} م',
                    'Estimated device accuracy: ${accuracy.round()} m'),
                  textAlign: TextAlign.center),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: governorate,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: _tr('المحافظة (للعرض فقط)', 'Governorate (label only)'),
                  border: const OutlineInputBorder(),
                ),
                items: [
                  ...IraqGovernorates.all.map((g) => DropdownMenuItem(
                      value: g.nameArabic, child: Text(_ar ? g.nameArabic : g.nameEnglish))),
                  DropdownMenuItem(value: 'خارج العراق', child: Text(_tr('خارج العراق', 'Outside Iraq'))),
                ],
                onChanged: (value) { if (value != null) update(() => governorate = value); },
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(onPressed: () => _openMap(lat: lat, lng: lng),
                icon: const Icon(Icons.map_outlined), label: Text(_tr('تحقق من النقطة على الخريطة', 'Check this pin on map'))),
              Text(_tr('راجع النقطة قبل الحفظ. لن تُرسل هذه الإحداثيات لأحد إلا عندما تختار مشاركتها.',
                'Check the pin before saving. These coordinates will only be sent when you choose to share them.'),
                style: Theme.of(context).textTheme.bodySmall),
            ],
          )),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text(_tr('إلغاء', 'Cancel'))),
            FilledButton(key: const Key('confirm-saved-location'),
              onPressed: point.isValid ? () => Navigator.pop(context, point) : null,
              child: Text(_tr('احفظ النقطة', 'Save pin'))),
          ],
        );
      }),
    );
    if (confirmed == null || !mounted) return;
    await _save(slot, confirmed);
  }

  Future<void> _save(int slot, SavedLocation? location) async {
    final store = _store;
    if (store == null) return;
    try {
      final result = await store.savePoint(slot, location);
      if (!mounted) return;
      setState(() => _locations = result);
      _message(location == null
        ? result.localOnly
          ? _tr('تم الحذف من هذا الجهاز؛ المزامنة غير متاحة.', 'Cleared on this device; sync unavailable.')
          : _tr('تم حذف الموقع.', 'Location cleared.')
        : result.localOnly
          ? _tr('تم الحفظ على هذا الجهاز فقط؛ المزامنة غير متاحة.', 'Saved on this device only; sync unavailable.')
          : _tr('تم حفظ الموقع في حسابك.', 'Location saved to your account.'));
    } catch (_) {
      _message(_tr('تعذر حفظ الموقع. حاول مرة أخرى.', 'Could not save this location. Try again.'));
    }
  }

  Future<void> _clear(int slot) async {
    if (_busySlot != null) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_tr('حذف موقع ${_slotName(slot)}؟', 'Clear ${_slotName(slot)} location?')),
        content: Text(_tr('لن يؤثر هذا على الموقع الآخر.', 'The other saved location is unchanged.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(_tr('إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(_tr('حذف', 'Clear'))),
        ],
      ),
    );
    if (accepted != true || !mounted) return;
    setState(() => _busySlot = slot);
    try { await _save(slot, null); }
    finally { if (mounted) setState(() => _busySlot = null); }
  }

  Widget _pointCard(int slot) {
    final point = _locations.forSlot(slot);
    final saved = point != null;
    final legacy = context.watch<EnhancedAuthService>().appUser;
    final oldLat = slot == 1 ? legacy?.homeAddress1Lat : legacy?.homeAddress2Lat;
    final oldLng = slot == 1 ? legacy?.homeAddress1Lng : legacy?.homeAddress2Lng;
    final oldValid = oldLat != null && oldLng != null &&
      oldLat.isFinite && oldLng.isFinite && oldLat.abs() <= 90 && oldLng.abs() <= 180 &&
      !(oldLat == 0 && oldLng == 0);
    final busy = _busySlot == slot;
    final colors = Theme.of(context).colorScheme;
    return Card(
      key: Key(slot == 1 ? 'saved-home-point' : 'saved-work-point'),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Container(width: 46, height: 46,
                decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(13)),
                child: Icon(slot == 1 ? Icons.home_outlined : Icons.work_outline, color: colors.onPrimaryContainer)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_slotName(slot), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                Text(saved ? _tr('نقطة محفوظة — للمشاركة عند اختيارك', 'Saved pin — share when you choose')
                  : _tr('لم يتم تحديد النقطة بعد', 'No pin selected yet'),
                  style: Theme.of(context).textTheme.bodySmall),
              ])),
              if (saved) Icon(Icons.check_circle, color: Colors.green.shade600),
            ]),
            const SizedBox(height: 12),
            if (point != null) ...[
              Row(children: [
                const Icon(Icons.lock_outline, size: 15),
                const SizedBox(width: 5),
                Expanded(child: Text(_ar ? point.governorate :
                  (IraqGovernorates.findByArabicName(point.governorate)?.nameEnglish ?? 'Outside Iraq'),
                  style: const TextStyle(fontWeight: FontWeight.w700))),
                TextButton(onPressed: _busySlot == null
                  ? () => _openMap(lat: point.latitude, lng: point.longitude) : null,
                  child: Text(_tr('معاينة', 'Preview'))),
              ]),
            ],
            FilledButton.icon(
              key: Key('capture-location-$slot'),
              onPressed: _busySlot == null ? () => _capture(slot) : null,
              icon: busy ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.my_location),
              label: Text(_tr('استخدم موقعي الحالي', 'Use my current location')),
            ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              key: Key('manual-location-$slot'),
              onPressed: _busySlot == null ? () => _manual(slot) : null,
              icon: const Icon(Icons.map_outlined),
              label: Text(_tr('اختر نقطة من الخريطة', 'Choose map pin')),
            ),
            if (!saved && oldValid)
              TextButton.icon(
                key: Key('reconfirm-old-location-$slot'),
                onPressed: _busySlot == null ? () async {
                  setState(() => _busySlot = slot);
                  try { await _confirmPoint(slot, oldLat!, oldLng!); }
                  finally { if (mounted) setState(() => _busySlot = null); }
                } : null,
                icon: const Icon(Icons.history),
                label: Text(_tr('راجع وأعد تأكيد الموقع القديم', 'Review and reconfirm old location')),
              ),
            if (saved)
              TextButton.icon(
                key: Key('clear-location-$slot'),
                onPressed: _busySlot == null ? () => _clear(slot) : null,
                icon: Icon(Icons.delete_outline, color: colors.error),
                label: Text(_tr('إزالة النقطة', 'Remove pin'), style: TextStyle(color: colors.error)),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final slots = widget.initialSlot == 2 ? const [2, 1] : const [1, 2];
    return Scaffold(
      appBar: CustomAppBar(title: _tr('مواقعي المحفوظة', 'Saved locations')),
      body: _loading ? const Center(child: CircularProgressIndicator()) :
        _store == null ? Center(child: Text(_tr('سجّل الدخول لإدارة مواقعك.', 'Sign in to manage your locations.'))) :
        _loadFailed ? Center(child: TextButton.icon(onPressed: _load,
          icon: const Icon(Icons.refresh), label: Text(_tr('تعذر التحميل — أعد المحاولة', 'Unable to load — try again')))) :
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Card(
              color: Theme.of(context).colorScheme.secondaryContainer,
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.lock_outline),
                  const SizedBox(width: 10),
                  Expanded(child: Text(_tr(
                    'احفظ نقطتين مستقلتين للمنزل والعمل. لا تحتاج إلى عنوان شارع. تستطيع إرسال أي نقطة محفوظة في المحادثة حتى عندما تكون في مكان آخر.',
                    'Save separate home and work pins. No street address required. You can share either pin in a chat even when you are somewhere else.'),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSecondaryContainer))),
                ]),
              ),
            ),
            if (_locations.localOnly)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(_tr('مزامنة الحساب غير متاحة حالياً؛ أي نقطة محلية تبقى على هذا الجهاز فقط. احفظها مجدداً عند توفر المزامنة.',
                    'Account sync is unavailable; local pins stay on this device only. Save again when sync becomes available.'),
                    style: Theme.of(context).textTheme.bodySmall),
              ),
            const SizedBox(height: 8),
            for (final slot in slots) ...[_pointCard(slot), const SizedBox(height: 12)],
          ],
        ),
    );
  }
}
