import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/services/enhanced_auth_service.dart';
import '../../../support/presentation/pages/support_receiver_page.dart';
import '../../../../core/models/product.dart';
import '../../../../core/models/service.dart';
import '../../../../core/services/editorial_picks_service.dart';
import '../../../../core/widgets/editorial_admin_action.dart';
import '../../../product/presentation/pages/product_details_page.dart';
import '../../../services/presentation/pages/service_details_page.dart';
import '../../data/admin_overview_repository.dart';
import '../widgets/admin_overview_panel.dart';
import 'admin_ad_manager_page.dart';

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage>
    with SingleTickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseFunctions _functions = FirebaseFunctions.instance;
  final TextEditingController _searchController = TextEditingController();
  bool _isBusy = false;
  static const int _usersPageSize = 15;

  final List<QueryDocumentSnapshot<Map<String, dynamic>>> _usersDocs = [];
  DocumentSnapshot<Map<String, dynamic>>? _usersLastDoc;
  bool _usersHasMore = true;
  bool _usersLoading = false;
  bool _usersLoadingMore = false;
  bool _usersInitialized = false;

  late final TabController _tabs;
  final _overviewKey = GlobalKey<AdminOverviewPanelState>();
  late final _overview = AdminOverviewRepository(_firestore);
  String? _roleUid, _authorizedUid;
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _roleStream;
  int _lastTab = 0;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    _tabs.addListener(_onTabChanged);
  }

  bool _stillAuthorized() {
    if (!mounted || _authorizedUid == null) return false;
    final auth = context.read<EnhancedAuthService>();
    return !auth.isGuest &&
        auth.user?.isAnonymous == false &&
        auth.user?.uid == _authorizedUid;
  }

  void _onTabChanged() {
    if (!mounted || _lastTab == _tabs.index) return;
    _lastTab = _tabs.index;
    setState(() {});
    if (_lastTab == 1 && !_usersInitialized && _stillAuthorized()) {
      _loadUsers(reset: true);
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _manage(AdminMetric metric, {String query = ''}) {
    if (!_stillAuthorized()) return;
    _searchController.text = query;
    _tabs.animateTo(metric.index + 1);
    setState(() {});
  }

  Future<void> _openAds() async {
    if (!_stillAuthorized()) return;
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const AdminAdManagerPage()));
  }

  Future<void> _openSupport() async {
    if (!_stillAuthorized()) return;
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const SupportReceiverPage()));
  }

  Future<void> _openListing(AdminMetric kind, String id) async {
    if (!_stillAuthorized()) return;
    try {
      final doc = await _firestore
          .collection(kind.collection)
          .doc(id)
          .get(const GetOptions(source: Source.server));
      if (!mounted || !_stillAuthorized()) return;
      if (!doc.exists || doc.data() == null) {
        _showSnack('المنشور لم يعد موجوداً', isError: true);
        _overviewKey.currentState?.refresh();
        return;
      }
      final data = {...doc.data()!, 'id': doc.id};
      final Widget detail = kind == AdminMetric.products
          ? ProductDetailsPage(product: Product.fromJson(data))
          : ServiceDetailsPage(service: Service.fromJson(data));
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => detail));
      if (_stillAuthorized()) _overviewKey.currentState?.refresh();
    } catch (_) {
      if (!_stillAuthorized()) return;
      _showSnack('تعذر فتح التفاصيل، يمكنك إدارة المنشور من القائمة.',
          isError: true);
      _manage(kind, query: id);
    }
  }

  Widget _editorial(AdminMetric metric, String id, String title) =>
      EditorialAdminAction(
        kind: metric == AdminMetric.products
            ? EditorialListingKind.product
            : EditorialListingKind.service,
        listingId: id,
        title: title,
        stillAuthorized: _stillAuthorized,
      );

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<EnhancedAuthService>();
    final uid = !auth.isGuest && auth.user?.isAnonymous == false
        ? auth.user?.uid
        : null;
    if (_roleUid != uid) {
      _roleUid = uid;
      _authorizedUid = null;
      _roleStream = uid == null
          ? null
          : _firestore
              .collection('users')
              .doc(uid)
              .snapshots(includeMetadataChanges: true);
      _usersDocs.clear();
      _usersInitialized = false;
      _usersLastDoc = null;
      _usersHasMore = true;
      _usersLoading = false;
      _usersLoadingMore = false;
    }
    return Directionality(
      textDirection: TextDirection.rtl,
      child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        key: ValueKey(uid),
        stream: _roleStream,
        builder: (context, snap) {
          final role = snap.data;
          final verified = uid != null &&
              !snap.hasError &&
              role != null &&
              !role.metadata.isFromCache &&
              !role.metadata.hasPendingWrites &&
              role.data()?['isAdmin'] == true;
          _authorizedUid = verified ? uid : null;
          return Scaffold(
            appBar: AppBar(
              title: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('لوحة الأدمن',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                    Text('لگطة · وصول المشرف فقط',
                        style: TextStyle(fontSize: 11)),
                  ]),
              actions: [
                if (verified)
                  IconButton(
                      tooltip: 'استقبال طلبات الدعم',
                      icon: const Icon(Icons.support_agent),
                      onPressed: _openSupport),
                if (verified)
                  IconButton(
                      tooltip: 'إدارة الإعلانات',
                      icon: const Icon(Icons.campaign_outlined),
                      onPressed: _openAds),
              ],
              bottom: verified
                  ? TabBar(
                      controller: _tabs,
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      indicatorColor: const Color(0xFF0C6476),
                      tabs: const [
                        Tab(text: 'نظرة عامة'),
                        Tab(text: 'المستخدمون'),
                        Tab(text: 'المنتجات'),
                        Tab(text: 'الخدمات'),
                      ],
                    )
                  : null,
            ),
            body: verified
                ? _buildAdminBody()
                : uid != null && snap.connectionState == ConnectionState.waiting
                    ? const Center(child: CircularProgressIndicator())
                    : _buildNoAccess(),
          );
        },
      ),
    );
  }

  Widget _buildNoAccess() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'لا توجد صلاحية إدارة مؤكدة. تحقق من حسابك والاتصال بالإنترنت.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  Widget _buildAdminBody() {
    return Column(
      children: [
        if (_tabs.index != 0)
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'بحث (الاسم، البريد، العنوان، المعرف)...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.clear),
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
        if (_isBusy) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              AdminOverviewPanel(
                key: _overviewKey,
                load: () => _overview.load(),
                onManage: _manage,
                onAds: _openAds,
                onSupport: _openSupport,
                onOpenListing: (item) => _openListing(item.kind, item.id),
                editorialAction: (item) =>
                    _editorial(item.kind, item.id, item.title),
              ),
              _buildUsersTab(),
              _buildProductsTab(),
              _buildServicesTab(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildUsersTab() {
    if (!_usersInitialized) {
      return Center(
          child: _usersLoading
              ? const CircularProgressIndicator()
              : FilledButton.icon(
                  onPressed: () => _loadUsers(reset: true),
                  icon: const Icon(Icons.refresh),
                  label: const Text('تحميل المستخدمين')));
    }

    final query = _searchController.text.trim().toLowerCase();
    final filtered = _usersDocs.where((doc) {
      if (query.isEmpty) return true;
      final data = doc.data();
      final name = (data['name'] ?? '').toString().toLowerCase();
      final email = (data['email'] ?? '').toString().toLowerCase();
      final phone = (data['phoneNumber'] ?? '').toString().toLowerCase();
      return name.contains(query) ||
          email.contains(query) ||
          phone.contains(query) ||
          doc.id.toLowerCase().contains(query);
    }).toList();

    if (filtered.isEmpty && !_usersHasMore) {
      return const Center(child: Text('لا يوجد مستخدمون مطابقون.'));
    }

    if (filtered.isEmpty && _usersHasMore) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('لا نتائج حالياً في أول 15 مستخدم.'),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: _usersLoadingMore ? null : _loadMoreUsers,
              icon: const Icon(Icons.expand_more),
              label:
                  Text(_usersLoadingMore ? 'جاري التحميل...' : 'تحميل المزيد'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _loadUsers(reset: true),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 16),
        itemCount: filtered.length + 1,
        itemBuilder: (context, index) {
          if (index == filtered.length) {
            if (!_usersHasMore) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child:
                    Center(child: Text('تم عرض جميع المستخدمين المحمَّلين.')),
              );
            }
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Center(
                child: ElevatedButton.icon(
                  onPressed: _usersLoadingMore ? null : _loadMoreUsers,
                  icon: _usersLoadingMore
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.expand_more),
                  label: Text(
                      _usersLoadingMore ? 'جاري التحميل...' : 'تحميل المزيد'),
                ),
              ),
            );
          }

          return _buildUserCard(filtered[index]);
        },
      ),
    );
  }

  Widget _buildUserCard(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    final name = (data['name'] ?? '').toString();
    final email = (data['email'] ?? '').toString();
    final phone = (data['phoneNumber'] ?? '').toString();
    final isAdmin = data['isAdmin'] == true;
    final coins = (data['coins'] as num?)?.toInt() ?? 0;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      elevation: 1.5,
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        leading: CircleAvatar(
          child: Text(
            name.isNotEmpty ? name.characters.first.toUpperCase() : 'م',
          ),
        ),
        title: Text(
          name.isEmpty ? 'بدون اسم' : name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (email.isNotEmpty)
              Text(email, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              'المعرف: ${doc.id}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _buildStatusChip(isAdmin ? 'مشرف' : 'مستخدم', isAdmin),
                _buildStatusChip('العملات: $coins', false),
              ],
            ),
          ],
        ),
        children: [
          _buildInfoRow('الاسم', name),
          _buildInfoRow('البريد الإلكتروني', email),
          _buildInfoRow('رقم الهاتف', phone),
          _buildInfoRow('معرّف المستخدم', doc.id),
          const SizedBox(height: 8),
          const Align(
            alignment: Alignment.centerRight,
            child: Text(
              'كل بيانات المستخدم',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 6),
          ..._buildAllUserDataRows(data),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: [
              OutlinedButton.icon(
                onPressed: () => _showEditUserDataDialog(doc.id, data),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('تعديل البيانات'),
              ),
              OutlinedButton.icon(
                onPressed: email.isEmpty ? null : () => _sendResetEmail(email),
                icon: const Icon(Icons.lock_reset),
                label: const Text('إعادة تعيين كلمة المرور'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                ),
                onPressed: () => _confirmDeleteUser(doc.id, name),
                icon: const Icon(Icons.delete_outline),
                label: const Text('حذف المستخدم'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(String label, bool highlighted) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: highlighted
            ? Colors.deepOrange.withOpacity(0.12)
            : Colors.grey.shade200,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          color: highlighted ? Colors.deepOrange : Colors.black87,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: Text(value.isEmpty ? '-' : value),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildAllUserDataRows(Map<String, dynamic> data) {
    final entries = data.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return entries
        .map((entry) => _buildInfoRow(entry.key, _valueToText(entry.value)))
        .toList();
  }

  String _valueToText(dynamic value) {
    if (value == null) return '-';
    if (value is Timestamp) return value.toDate().toString();
    if (value is GeoPoint) return '(${value.latitude}, ${value.longitude})';
    if (value is List || value is Map) {
      return const JsonEncoder.withIndent('  ').convert(_toEditableJson(value));
    }
    return value.toString();
  }

  dynamic _toEditableJson(dynamic value) {
    if (value is Timestamp) {
      return {'__timestamp': value.toDate().toIso8601String()};
    }
    if (value is GeoPoint) {
      return {
        '__geoPoint': {'lat': value.latitude, 'lng': value.longitude}
      };
    }
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), _toEditableJson(v)));
    }
    if (value is List) {
      return value.map(_toEditableJson).toList();
    }
    return value;
  }

  dynamic _fromEditableJson(dynamic value) {
    if (value is Map<String, dynamic>) {
      if (value.length == 1 && value.containsKey('__timestamp')) {
        final raw = value['__timestamp']?.toString();
        final parsed = raw == null ? null : DateTime.tryParse(raw);
        return parsed == null ? raw : Timestamp.fromDate(parsed);
      }
      if (value.length == 1 && value.containsKey('__geoPoint')) {
        final gp = value['__geoPoint'];
        if (gp is Map<String, dynamic>) {
          final lat = (gp['lat'] as num?)?.toDouble();
          final lng = (gp['lng'] as num?)?.toDouble();
          if (lat != null && lng != null) {
            return GeoPoint(lat, lng);
          }
        }
      }
      return value.map((k, v) => MapEntry(k, _fromEditableJson(v)));
    }
    if (value is List) {
      return value.map(_fromEditableJson).toList();
    }
    return value;
  }

  Future<void> _showEditUserDataDialog(
    String userId,
    Map<String, dynamic> data,
  ) async {
    final mode = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              const Text(
                'اختر طريقة التعديل',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              ListTile(
                leading: const Icon(Icons.edit_note),
                title: const Text('تعديل آمن بالنموذج'),
                subtitle: const Text('حقول مرتبة مع تحقق من القيم'),
                onTap: () => Navigator.pop(context, 'safe'),
              ),
              ListTile(
                leading: const Icon(Icons.data_object),
                title: const Text('تعديل متقدم JSON'),
                subtitle: const Text('تحرير كامل لكل الحقول الخام'),
                onTap: () => Navigator.pop(context, 'json'),
              ),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );

    if (mode == 'safe') {
      await _showSafeEditUserDataDialog(userId, data);
      return;
    }
    if (mode == 'json') {
      await _showAdvancedEditUserDataDialog(userId, data);
    }
  }

  Future<void> _showSafeEditUserDataDialog(
    String userId,
    Map<String, dynamic> data,
  ) async {
    final formKey = GlobalKey<FormState>();

    final nameController =
        TextEditingController(text: (data['name'] ?? '').toString());
    final emailController =
        TextEditingController(text: (data['email'] ?? '').toString());
    final phoneController =
        TextEditingController(text: (data['phoneNumber'] ?? '').toString());
    final authProviderController =
        TextEditingController(text: (data['authProvider'] ?? '').toString());
    final coinsController = TextEditingController(
      text: ((data['coins'] as num?)?.toInt() ?? 0).toString(),
    );
    final referralCodeController =
        TextEditingController(text: (data['referralCode'] ?? '').toString());
    final referredByController =
        TextEditingController(text: (data['referredBy'] ?? '').toString());
    final governorate1Controller = TextEditingController(
        text: (data['homeGovernorate1'] ?? '').toString());
    final area1Controller =
        TextEditingController(text: (data['homeArea1'] ?? '').toString());
    final governorate2Controller = TextEditingController(
        text: (data['homeGovernorate2'] ?? '').toString());
    final area2Controller =
        TextEditingController(text: (data['homeArea2'] ?? '').toString());
    final lat1Controller =
        TextEditingController(text: (data['homeAddress1Lat'] ?? '').toString());
    final lng1Controller =
        TextEditingController(text: (data['homeAddress1Lng'] ?? '').toString());
    final lat2Controller =
        TextEditingController(text: (data['homeAddress2Lat'] ?? '').toString());
    final lng2Controller =
        TextEditingController(text: (data['homeAddress2Lng'] ?? '').toString());

    bool isAdmin = data['isAdmin'] == true;
    bool showPhoneNumber = data['showPhoneNumber'] == true;
    bool hasWhatsApp = data['hasWhatsApp'] == true;

    final save = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setLocalState) {
            return AlertDialog(
              title: const Text('تعديل بيانات المستخدم (آمن)'),
              content: SizedBox(
                width: double.maxFinite,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildEditField(nameController, 'الاسم'),
                        _buildEditField(
                          emailController,
                          'البريد الإلكتروني',
                          validator: (value) {
                            final text = value?.trim() ?? '';
                            if (text.isEmpty) return null;
                            final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                .hasMatch(text);
                            if (!ok) return 'صيغة البريد غير صحيحة';
                            return null;
                          },
                        ),
                        _buildEditField(phoneController, 'رقم الهاتف'),
                        _buildEditField(authProviderController, 'مزود الدخول'),
                        _buildEditField(
                          coinsController,
                          'عدد العملات',
                          keyboardType: TextInputType.number,
                          validator: (value) {
                            final parsed = int.tryParse(value?.trim() ?? '');
                            if (parsed == null) return 'أدخل رقم صحيح';
                            if (parsed < 0)
                              return 'القيمة يجب أن تكون 0 أو أكثر';
                            return null;
                          },
                        ),
                        const SizedBox(height: 4),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('مشرف (isAdmin)'),
                          value: isAdmin,
                          onChanged: (v) => setLocalState(() => isAdmin = v),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('إظهار رقم الهاتف'),
                          value: showPhoneNumber,
                          onChanged: (v) =>
                              setLocalState(() => showPhoneNumber = v),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('واتساب متاح'),
                          value: hasWhatsApp,
                          onChanged: (v) =>
                              setLocalState(() => hasWhatsApp = v),
                        ),
                        const Divider(height: 20),
                        const Text('بيانات إضافية',
                            style: TextStyle(fontWeight: FontWeight.w700)),
                        _buildEditField(referralCodeController, 'رمز الإحالة'),
                        _buildEditField(
                            referredByController, 'تمت الإحالة بواسطة'),
                        _buildEditField(governorate1Controller, 'المحافظة 1'),
                        _buildEditField(area1Controller, 'المنطقة 1'),
                        _buildEditField(
                          lat1Controller,
                          'خط العرض 1',
                          keyboardType: const TextInputType.numberWithOptions(
                            signed: true,
                            decimal: true,
                          ),
                        ),
                        _buildEditField(
                          lng1Controller,
                          'خط الطول 1',
                          keyboardType: const TextInputType.numberWithOptions(
                            signed: true,
                            decimal: true,
                          ),
                        ),
                        _buildEditField(governorate2Controller, 'المحافظة 2'),
                        _buildEditField(area2Controller, 'المنطقة 2'),
                        _buildEditField(
                          lat2Controller,
                          'خط العرض 2',
                          keyboardType: const TextInputType.numberWithOptions(
                            signed: true,
                            decimal: true,
                          ),
                        ),
                        _buildEditField(
                          lng2Controller,
                          'خط الطول 2',
                          keyboardType: const TextInputType.numberWithOptions(
                            signed: true,
                            decimal: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('إلغاء'),
                ),
                TextButton(
                  onPressed: () {
                    if (formKey.currentState?.validate() != true) return;
                    Navigator.pop(context, true);
                  },
                  child: const Text('حفظ'),
                ),
              ],
            );
          },
        );
      },
    );

    if (save != true) return;

    await _runBusy(() async {
      final lat1 = _parseDoubleOrNull(lat1Controller.text, 'خط العرض 1');
      final lng1 = _parseDoubleOrNull(lng1Controller.text, 'خط الطول 1');
      final lat2 = _parseDoubleOrNull(lat2Controller.text, 'خط العرض 2');
      final lng2 = _parseDoubleOrNull(lng2Controller.text, 'خط الطول 2');

      final payload = <String, dynamic>{
        'name': _nullIfEmpty(nameController.text),
        'email': _nullIfEmpty(emailController.text),
        'phoneNumber': _nullIfEmpty(phoneController.text),
        'authProvider': _nullIfEmpty(authProviderController.text),
        'coins': int.parse(coinsController.text.trim()),
        'isAdmin': isAdmin,
        'showPhoneNumber': showPhoneNumber,
        'hasWhatsApp': hasWhatsApp,
        'referralCode': _nullIfEmpty(referralCodeController.text),
        'referredBy': _nullIfEmpty(referredByController.text),
        'homeGovernorate1': _nullIfEmpty(governorate1Controller.text),
        'homeArea1': _nullIfEmpty(area1Controller.text),
        'homeAddress1Lat': lat1,
        'homeAddress1Lng': lng1,
        'homeGovernorate2': _nullIfEmpty(governorate2Controller.text),
        'homeArea2': _nullIfEmpty(area2Controller.text),
        'homeAddress2Lat': lat2,
        'homeAddress2Lng': lng2,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      await _firestore
          .collection('users')
          .doc(userId)
          .set(payload, SetOptions(merge: true));
      _showSnack('تم تحديث بيانات المستخدم بالنموذج الآمن');
      await _loadUsers(reset: true);
    });
  }

  Widget _buildEditField(
    TextEditingController controller,
    String label, {
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }

  double? _parseDoubleOrNull(String raw, String label) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    final value = double.tryParse(text);
    if (value == null) {
      throw Exception('قيمة غير صحيحة في الحقل: $label');
    }
    return value;
  }

  String? _nullIfEmpty(String value) {
    final text = value.trim();
    return text.isEmpty ? null : text;
  }

  Future<void> _showAdvancedEditUserDataDialog(
    String userId,
    Map<String, dynamic> data,
  ) async {
    final controller = TextEditingController(
      text: const JsonEncoder.withIndent('  ').convert(_toEditableJson(data)),
    );

    final save = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تعديل بيانات المستخدم'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'يمكنك تعديل كل الحقول بصيغة JSON.\nمهم: لا تحذف الحقول الأساسية دون قصد.',
              ),
              const SizedBox(height: 8),
              Expanded(
                child: TextField(
                  controller: controller,
                  maxLines: null,
                  expands: true,
                  keyboardType: TextInputType.multiline,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );

    if (save != true) return;

    await _runBusy(() async {
      final decoded = jsonDecode(controller.text);
      if (decoded is! Map<String, dynamic>) {
        throw Exception('تنسيق JSON غير صحيح: يجب أن يكون كائن/Map.');
      }
      final payload = _fromEditableJson(decoded) as Map<String, dynamic>;
      await _firestore
          .collection('users')
          .doc(userId)
          .set(payload, SetOptions(merge: true));
      _showSnack('تم تحديث بيانات المستخدم عبر JSON بنجاح');
      await _loadUsers(reset: true);
    });
  }

  Future<void> _loadUsers({required bool reset}) async {
    if (!_stillAuthorized() || (_usersLoading && reset) || _usersLoadingMore)
      return;
    final requestUid = _authorizedUid;

    if (mounted) {
      setState(() {
        if (reset) {
          _usersLoading = true;
        } else {
          _usersLoadingMore = true;
        }
      });
    }

    try {
      Query<Map<String, dynamic>> query = _firestore
          .collection('users')
          .orderBy('createdAt', descending: true)
          .limit(_usersPageSize);

      if (!reset && _usersLastDoc != null) {
        query = query.startAfterDocument(_usersLastDoc!);
      }

      final snap = await query.get();
      final docs = snap.docs;

      if (!_stillAuthorized() || requestUid != _authorizedUid) return;
      setState(() {
        _usersInitialized = true;
        if (reset) {
          _usersDocs
            ..clear()
            ..addAll(docs);
        } else {
          _usersDocs.addAll(docs);
        }

        if (docs.isNotEmpty) {
          _usersLastDoc = docs.last;
        }
        _usersHasMore = docs.length == _usersPageSize;
      });
    } catch (e) {
      _showSnack('تعذر تحميل المستخدمين: $e', isError: true);
    } finally {
      if (mounted && requestUid == _authorizedUid) {
        setState(() {
          _usersLoading = false;
          _usersLoadingMore = false;
        });
      }
    }
  }

  Future<void> _loadMoreUsers() async {
    if (!_usersHasMore || _usersLoadingMore) return;
    await _loadUsers(reset: false);
  }

  Widget _buildProductsTab() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _firestore
          .collection('products')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError)
          return const Center(
              child: Text('تعذر تحميل البيانات. تحقق من الصلاحيات والاتصال.'));
        final docs = snapshot.data?.docs ?? const [];
        final query = _searchController.text.trim().toLowerCase();

        final filtered = docs.where((doc) {
          if (query.isEmpty) return true;
          final data = doc.data();
          final name = (data['name'] ?? '').toString().toLowerCase();
          final sellerId = (data['sellerId'] ?? '').toString().toLowerCase();
          return name.contains(query) ||
              sellerId.contains(query) ||
              doc.id.toLowerCase().contains(query);
        }).toList();

        if (filtered.isEmpty) {
          return const Center(child: Text('لم يتم العثور على منتجات'));
        }

        return ListView.separated(
          itemCount: filtered.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final doc = filtered[index];
            final data = doc.data();
            final name = (data['name'] ?? '').toString();
            final sellerId = (data['sellerId'] ?? '').toString();

            return ListTile(
              title: Text(name.isEmpty ? '(بدون عنوان)' : name),
              subtitle: Text('معرف البائع: $sellerId\n${doc.id}'),
              isThreeLine: true,
              onTap: () => _openListing(AdminMetric.products, doc.id),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                _editorial(AdminMetric.products, doc.id, name),
                IconButton(
                  tooltip: 'حذف المنتج',
                  onPressed: () => _confirmDeleteCollectionItem(
                    collection: 'products',
                    docId: doc.id,
                    label: name,
                  ),
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                ),
              ]),
            );
          },
        );
      },
    );
  }

  Widget _buildServicesTab() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _firestore
          .collection('services')
          .orderBy('postedAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError)
          return const Center(
              child: Text('تعذر تحميل البيانات. تحقق من الصلاحيات والاتصال.'));
        final docs = snapshot.data?.docs ?? const [];
        final query = _searchController.text.trim().toLowerCase();

        final filtered = docs.where((doc) {
          if (query.isEmpty) return true;
          final data = doc.data();
          final title = (data['title'] ?? '').toString().toLowerCase();
          final ownerId = (data['ownerId'] ?? '').toString().toLowerCase();
          return title.contains(query) ||
              ownerId.contains(query) ||
              doc.id.toLowerCase().contains(query);
        }).toList();

        if (filtered.isEmpty) {
          return const Center(child: Text('لم يتم العثور على خدمات'));
        }

        return ListView.separated(
          itemCount: filtered.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final doc = filtered[index];
            final data = doc.data();
            final title = (data['title'] ?? '').toString();
            final ownerId = (data['ownerId'] ?? '').toString();

            return ListTile(
              title: Text(title.isEmpty ? '(بدون عنوان)' : title),
              subtitle: Text('معرف المالك: $ownerId\n${doc.id}'),
              isThreeLine: true,
              onTap: () => _openListing(AdminMetric.services, doc.id),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                _editorial(AdminMetric.services, doc.id, title),
                IconButton(
                  tooltip: 'حذف الخدمة',
                  onPressed: () => _confirmDeleteCollectionItem(
                    collection: 'services',
                    docId: doc.id,
                    label: title,
                  ),
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                ),
              ]),
            );
          },
        );
      },
    );
  }

  Future<void> _sendResetEmail(String email) async {
    if (!_stillAuthorized()) return;
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      _showSnack('تم إرسال رابط إعادة تعيين كلمة المرور إلى $email');
    } catch (e) {
      _showSnack('تعذر إرسال بريد إعادة التعيين: $e', isError: true);
    }
  }

  Future<void> _confirmDeleteCollectionItem({
    required String collection,
    required String docId,
    required String label,
  }) async {
    final collectionLabel = _collectionLabel(collection);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: Text('هل تريد حذف "$label" من $collectionLabel فعلاً؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    await _runBusy(() async {
      await _firestore.collection(collection).doc(docId).delete();
      _showSnack('تم حذف العنصر من $collectionLabel');
      _overviewKey.currentState?.refresh();
    });
  }

  String _collectionLabel(String collection) {
    switch (collection) {
      case 'products':
        return 'المنتجات';
      case 'services':
        return 'الخدمات';
      case 'users':
        return 'المستخدمين';
      default:
        return collection;
    }
  }

  Future<void> _confirmDeleteUser(String userId, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف المستخدم'),
        content: Text(
          'هل تريد حذف المستخدم "$name"؟\n\nسيتم أيضاً حذف كل منتجاته وخدماته.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    await _runBusy(() async {
      await _deleteUserCompletelyByAdmin(userId);
      _showSnack('تم حذف المستخدم بالكامل');
      _overviewKey.currentState?.refresh();
      await _loadUsers(reset: true);
    });
  }

  Future<void> _deleteUserCompletelyByAdmin(String userId) async {
    final callable = _functions.httpsCallable('adminDeleteUserCompletely');
    await callable.call(<String, dynamic>{'userId': userId});
  }

  Future<void> _runBusy(Future<void> Function() action) async {
    if (!_stillAuthorized() || _isBusy) return;
    setState(() => _isBusy = true);
    try {
      await action();
    } catch (e) {
      _showSnack('$e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }
}
