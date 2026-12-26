import '../../../moderation/data/moderation_service.dart';
import '../../../moderation/presentation/moderation_actions.dart';
import '../../../moderation/presentation/moderation_queue_panel.dart';
import '../../../account/presentation/pages/seller_profile_page.dart';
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
  late final _moderation = ModerationService();
  String _tr(String ar, String en) => modTr(context, ar, en);

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 5, vsync: this);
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
        _showSnack(_tr('المنشور لم يعد موجوداً', 'The listing is no longer available'), isError: true);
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
      _showSnack(_tr('تعذر فتح التفاصيل، يمكنك إدارة المنشور من القائمة.', 'Could not open the listing. Manage it from the list.'),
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
      textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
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
              title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_tr('لوحة الأدمن', 'Admin dashboard'),
                        style: TextStyle(fontWeight: FontWeight.w800)),
                    Text(_tr('لگطة · وصول المشرف فقط', 'LOQTA · Admin access only'),
                        style: TextStyle(fontSize: 11)),
                  ]),
              actions: [
                if (verified)
                  IconButton(
                      tooltip: _tr('استقبال طلبات الدعم', 'Receive support requests'),
                      icon: const Icon(Icons.support_agent),
                      onPressed: _openSupport),
                if (verified)
                  IconButton(
                      tooltip: _tr('إدارة الإعلانات', 'Manage advertisements'),
                      icon: const Icon(Icons.campaign_outlined),
                      onPressed: _openAds),
              ],
              bottom: verified
                  ? TabBar(
                      controller: _tabs,
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      indicatorColor: const Color(0xFF0C6476),
                      tabs: [
                        Tab(text: _tr('نظرة عامة', 'Overview')),
                        Tab(text: _tr('المستخدمون', 'Users')),
                        Tab(text: _tr('المنتجات', 'Products')),
                        Tab(text: _tr('الخدمات', 'Services')),
                        Tab(text: _tr('البلاغات', 'Reports')),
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
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          _tr('لا توجد صلاحية إدارة مؤكدة. تحقق من حسابك والاتصال بالإنترنت.',
            'Admin access is not verified. Check your account and connection.'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  Widget _buildAdminBody() {
    return Column(
      children: [
        if (_tabs.index != 0 && _tabs.index != 4)
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: _tr('بحث (الاسم، البريد، العنوان، المعرف)...', 'Search (name, email, title, ID)...'),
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
                onOpenListing: (item) => _openListing(item.kind, item.id),
                editorialAction: (item) =>
                    _editorial(item.kind, item.id, item.title),
              ),
              _buildUsersTab(),
              _buildProductsTab(),
              _buildServicesTab(),
              ModerationQueuePanel(
                watch: _moderation.watchReports,
                review: (id, outcome) async {
                  if (!_stillAuthorized()) throw StateError('Admin access required');
                  await _moderation.review(id, outcome);
                },
                onOpenTarget: (type, id) {
                  if (!_stillAuthorized()) return;
                  if (type == ReportTarget.user) {
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) =>
                      SellerProfilePage(sellerId: id)));
                  } else {
                    _openListing(type == ReportTarget.product ? AdminMetric.products : AdminMetric.services, id);
                  }
                },
              ),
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
                  label: Text(_tr('تحميل المستخدمين', 'Load users'))));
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
      return Center(child: Text(_tr('لا يوجد مستخدمون مطابقون.', 'No matching users.')));
    }

    if (filtered.isEmpty && _usersHasMore) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_tr('لا نتائج حالياً في أول 15 مستخدم.', 'No matches in the first 15 users.')),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: _usersLoadingMore ? null : _loadMoreUsers,
              icon: const Icon(Icons.expand_more),
              label:
                  Text(_usersLoadingMore ? _tr('جاري التحميل...', 'Loading...') : _tr('تحميل المزيد', 'Load more')),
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
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child:
                    Center(child: Text(_tr('تم عرض جميع المستخدمين المحمَّلين.', 'All loaded users displayed.'))),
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
                      _usersLoadingMore ? _tr('جاري التحميل...', 'Loading...') : _tr('تحميل المزيد', 'Load more')),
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
          name.isEmpty ? _tr('بدون اسم', 'Unnamed') : name,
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
              _tr('المعرف: ${doc.id}', 'ID: ${doc.id}'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _buildStatusChip(isAdmin ? _tr('مشرف', 'Admin') : _tr('مستخدم', 'User'), isAdmin),
                _buildStatusChip(_tr('العملات: $coins', 'Coins: $coins'), false),
              ],
            ),
          ],
        ),
        children: [
          _buildInfoRow(_tr('الاسم', 'Name'), name),
          _buildInfoRow(_tr('البريد الإلكتروني', 'Email'), email),
          _buildInfoRow(_tr('رقم الهاتف', 'Phone number'), phone),
          _buildInfoRow(_tr('معرّف المستخدم', 'User ID'), doc.id),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              _tr('كل بيانات المستخدم', 'Account summary'),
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
                label: Text(_tr('تعديل البيانات', 'Edit details')),
              ),
              OutlinedButton.icon(
                onPressed: email.isEmpty ? null : () => _sendResetEmail(email),
                icon: const Icon(Icons.lock_reset),
                label: Text(_tr('إعادة تعيين كلمة المرور', 'Reset password')),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                ),
                onPressed: () => _confirmDeleteUser(doc.id, name),
                icon: const Icon(Icons.delete_outline),
                label: Text(_tr('حذف المستخدم', 'Delete user')),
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
    final entries = data.entries.where((entry) => const {
      'name', 'isAdmin', 'createdAt', 'lastSeen', 'authProvider', 'sellerRatingAvg',
      'sellerRatingCount', 'followerCount', 'coins', 'accountDeletionPending'
    }.contains(entry.key)).toList()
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

  Future<void> _showEditUserDataDialog(
    String userId,
    Map<String, dynamic> data,
  ) async {
    if (!_stillAuthorized()) return;
    final formKey = GlobalKey<FormState>();
    final controller = TextEditingController(text: (data['name'] ?? '').toString());
    bool isAdmin = data['isAdmin'] == true;
    final originalAdmin = isAdmin;
    final mayChangeRole = userId != _authorizedUid;
    try {
      final result = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(builder: (context, update) =>
          AlertDialog(
            title: Text(_tr('تعديل بيانات المستخدم (آمن)', 'Edit user (safe)')),
            content: Form(key: formKey, child: SingleChildScrollView(child: Column(
              mainAxisSize: MainAxisSize.min, children: [
                TextFormField(controller: controller, maxLength: 120,
                  decoration: InputDecoration(labelText: _tr('الاسم', 'Name')),
                  validator: (value) => (value ?? '').trim().isEmpty
                    ? _tr('الاسم مطلوب', 'Name is required') : null),
                SwitchListTile(contentPadding: EdgeInsets.zero,
                  title: Text(_tr('صلاحية مشرف', 'Admin role')),
                  subtitle: Text(_tr('لا تعدّل صلاحيتك من حسابك الحالي.', 'You cannot change your own admin role here.')),
                  value: isAdmin,
                  onChanged: mayChangeRole ? (value) => update(() => isAdmin = value) : null),
                Text(_tr('الأرصدة وبيانات الدخول والمواقع الخاصة لا تُعدّل من هنا.',
                    'Wallet balances, login credentials and private locations are not editable here.')),
              ],
            ))),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: Text(_tr('إلغاء', 'Cancel'))),
              FilledButton(onPressed: () {
                if (formKey.currentState?.validate() == true) Navigator.pop(context, true);
              }, child: Text(_tr('حفظ', 'Save'))),
            ],
          )),
      );
      if (result != true || !_stillAuthorized()) return;
      if (isAdmin != originalAdmin) {
        final approved = await showDialog<bool>(context: context,
          builder: (ctx) => AlertDialog(
            title: Text(_tr('تأكيد تغيير الصلاحية', 'Confirm role change')),
            content: Text(_tr('سيؤثر هذا على صلاحيات الإدارة لهذا المستخدم.', 'This changes administration permissions for this user.')),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx,false), child: Text(_tr('إلغاء','Cancel'))),
              FilledButton(onPressed: () => Navigator.pop(ctx,true), child: Text(_tr('تأكيد','Confirm')))],
          ));
        if (approved != true || !_stillAuthorized()) return;
      }
      final name = controller.text.trim();
      await _runBusy(() async {
        if (!_stillAuthorized()) return;
        await _firestore.collection('users').doc(userId).update({
          'name': name,
          if (isAdmin != originalAdmin && mayChangeRole) 'isAdmin': isAdmin,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        _showSnack(_tr('تم تحديث بيانات المستخدم', 'User updated'));
        await _loadUsers(reset: true);
      });
    } finally { controller.dispose(); }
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
          return Center(
              child: Text(_tr('تعذر تحميل البيانات. تحقق من الصلاحيات والاتصال.', 'Could not load data. Check permissions and connection.')));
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
          return Center(child: Text(_tr('لم يتم العثور على منتجات', 'No products found')));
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
              title: Text(name.isEmpty ? _tr('(بدون عنوان)', '(Untitled)') : name),
              subtitle: Text(_tr('معرف البائع: $sellerId\n${doc.id}', 'Seller: $sellerId\n${doc.id}')),
              isThreeLine: true,
              onTap: () => _openListing(AdminMetric.products, doc.id),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                _editorial(AdminMetric.products, doc.id, name),
                IconButton(
                  tooltip: _tr('حذف المنتج', 'Delete product'),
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
          return Center(
              child: Text(_tr('تعذر تحميل البيانات. تحقق من الصلاحيات والاتصال.', 'Could not load data. Check permissions and connection.')));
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
          return Center(child: Text(_tr('لم يتم العثور على خدمات', 'No services found')));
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
              title: Text(title.isEmpty ? _tr('(بدون عنوان)', '(Untitled)') : title),
              subtitle: Text(_tr('معرف المالك: $ownerId\n${doc.id}', 'Owner: $ownerId\n${doc.id}')),
              isThreeLine: true,
              onTap: () => _openListing(AdminMetric.services, doc.id),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                _editorial(AdminMetric.services, doc.id, title),
                IconButton(
                  tooltip: _tr('حذف الخدمة', 'Delete service'),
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
        title: Text(_tr('تأكيد الحذف', 'Confirm deletion')),
        content: Text('هل تريد حذف "$label" من $collectionLabel فعلاً؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_tr('إلغاء', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_tr('حذف', 'Delete')),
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
        title: Text(_tr('حذف المستخدم', 'Delete user')),
        content: Text(
          'هل تريد حذف المستخدم "$name"؟\n\nسيتم أيضاً حذف كل منتجاته وخدماته.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_tr('إلغاء', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_tr('حذف', 'Delete')),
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
