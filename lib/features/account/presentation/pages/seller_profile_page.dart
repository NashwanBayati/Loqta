import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/product.dart';
import '../../../../core/models/service.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/services/secure_interactions.dart';
import '../../../../core/widgets/listing_detail_widgets.dart';
import '../../../../core/widgets/moderation_dialog.dart';
import '../../../product/presentation/pages/product_details_page.dart';
import '../../../services/presentation/pages/service_details_page.dart';

class SellerProfilePage extends StatefulWidget {
  const SellerProfilePage({
    super.key,
    required this.sellerId,
    this.sellerName,
    this.sellerAvatar,
  });
  final String sellerId;
  final String? sellerName, sellerAvatar;
  @override
  State<SellerProfilePage> createState() => _SellerProfilePageState();
}

class _SellerProfilePageState extends State<SellerProfilePage> {
  bool busy = false;
  String? _memberUid;
  Future<({bool following, bool blocked})>? _memberFuture;
  bool _sameMember(String uid) =>
      mounted &&
      SecureInteractions.memberUid == uid &&
      context.read<EnhancedAuthService>().user?.uid == uid &&
      !context.read<EnhancedAuthService>().isGuest;
  Future<({bool following, bool blocked})> _loadMember(String uid) async {
    final follow = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('following')
        .doc(widget.sellerId)
        .get();
    final blocked = await SecureInteractions.isBlocked(widget.sellerId);
    if (!_sameMember(uid)) throw StateError('Authentication changed');
    return (following: follow.exists, blocked: blocked);
  }

  Future<({bool following, bool blocked})>? _memberState(String? uid) {
    if (_memberUid != uid) {
      _memberUid = uid;
      _memberFuture = uid == null ? null : _loadMember(uid);
    }
    return _memberFuture;
  }

  void refreshMember(String uid) {
    if (_sameMember(uid)) setState(() => _memberFuture = _loadMember(uid));
  }

  void notice(String ar, String en) {
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(listingTr(context, ar, en))));
  }

  Future<void> follow(String uid, bool active) async {
    if (!_sameMember(uid)) return;
    await SecureInteractions.seller(widget.sellerId, 'follow', active: active);
    if (!_sameMember(uid)) return;
    refreshMember(uid);
  }

  Future<void> report(String uid) async {
    final draft = await showModerationReportDialog(context);
    if (draft == null || !_sameMember(uid)) return;
    final result = await SecureInteractions.reportUser(
      widget.sellerId,
      draft.reason,
      note: draft.note,
    );
    if (!_sameMember(uid)) return;
    if (result['ok'] != true || listingText(result['reportId']).isEmpty)
      throw StateError('Report not confirmed');
    if (result['duplicate'] == true)
      notice(
        'سبق إرسال بلاغ عن هذا المستخدم',
        'A report for this user was already submitted',
      );
    else
      notice('تم إرسال البلاغ للمراجعة', 'Report submitted for review');
  }

  Future<void> block(String uid, bool active) async {
    if (!await confirmMarketplaceBlock(context, active: active) ||
        !_sameMember(uid))
      return;
    await SecureInteractions.blockUser(widget.sellerId, active);
    if (!_sameMember(uid)) return;
    refreshMember(uid);
    notice(
      active ? 'تم حظر المستخدم' : 'تم إلغاء الحظر',
      active ? 'User blocked' : 'User unblocked',
    );
  }

  late final Stream<DocumentSnapshot<Map<String, dynamic>>> profile;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> products, services;
  @override
  void initState() {
    super.initState();
    final db = FirebaseFirestore.instance;
    profile = db.collection('public_profiles').doc(widget.sellerId).snapshots();
    products = db
        .collection('products')
        .where('interactionVersion', isEqualTo: 2)
        .where('sellerId', isEqualTo: widget.sellerId)
        .limit(30)
        .snapshots();
    services = db
        .collection('services')
        .where('interactionVersion', isEqualTo: 2)
        .where('ownerId', isEqualTo: widget.sellerId)
        .limit(30)
        .snapshots();
  }

  Future<void> act(Future<void> Function() task) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await task();
    } on FirebaseFunctionsException catch (error) {
      if (error.code == 'permission-denied')
        notice('التفاعل غير متاح', 'Interaction unavailable');
      else if (error.code == 'resource-exhausted')
        notice('تم بلوغ الحد اليومي', 'Daily limit reached');
      else if (error.code == 'failed-precondition')
        notice(
          'يلزم التحقق من الأهلية أو مراجعة بيانات التفاعل',
          'Interaction eligibility or record review required',
        );
      else
        notice('تعذر التنفيذ', 'Could not complete action');
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              listingTr(context, 'تعذر التنفيذ', 'Could not complete action'),
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> rate(String uid) async {
    final rating = await showDialog<int>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text(listingTr(c, 'تقييم البائع', 'Rate seller')),
        children: List.generate(
          5,
          (i) => SimpleDialogOption(
            onPressed: () => Navigator.pop(c, i + 1),
            child: Text('${i + 1} ★'),
          ),
        ),
      ),
    );
    if (rating == null || !_sameMember(uid)) return;
    try {
      await SecureInteractions.seller(
        widget.sellerId,
        'rate',
        rating: rating.toDouble(),
      );
      if (_sameMember(uid)) notice('تم حفظ التقييم', 'Rating submitted');
    } on FirebaseFunctionsException catch (error) {
      if (error.code == 'failed-precondition') {
        notice(
          'التقييم يتطلب محادثة متبادلة، وقد تحتاج البيانات السابقة إلى مراجعة.',
          'Rating requires a two-way conversation; older data may require review.',
        );
      } else {
        rethrow;
      }
    }
  }

  Widget items(bool service) =>
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: service ? services : products,
        builder: (context, snapshot) {
          if (snapshot.hasError)
            return Center(
              child: Text(
                listingTr(
                  context,
                  'تعذر تحميل الإعلانات',
                  'Unable to load listings',
                ),
              ),
            );
          if (snapshot.connectionState == ConnectionState.waiting)
            return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty)
            return Center(
              child: Text(listingTr(context, 'لا توجد إعلانات', 'No listings')),
            );
          return ListView.separated(
            padding: const EdgeInsets.all(14),
            itemCount: docs.length + (docs.length == 30 ? 1 : 0),
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (c, i) {
              if (i == docs.length)
                return Text(
                  listingTr(
                    c,
                    'يتم عرض أول 30 إعلاناً',
                    'Showing the first 30 listings',
                  ),
                );
              final doc = docs[i];
              final raw = doc.data();
              final listing = ListingPresentation.fromData(c, raw, service);
              return InkWell(
                onTap: () {
                  final page = service
                      ? ServiceDetailsPage(
                          service: Service.fromJson({...raw, 'id': doc.id}),
                        )
                      : ProductDetailsPage(
                          product: Product.fromJson({...raw, 'id': doc.id}),
                        );
                  Navigator.push(c, MaterialPageRoute(builder: (_) => page));
                },
                child: ListingPanel(
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: 96,
                          height: 96,
                          child: ListingImage(url: listing.images.firstOrNull),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              listing.title,
                              style: Theme.of(c).textTheme.titleMedium,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              listing.price,
                              style: TextStyle(
                                color: Theme.of(c).colorScheme.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(listing.city),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
  @override
  Widget build(BuildContext context) {
    final auth = context.watch<EnhancedAuthService>();
    final uid = auth.user?.uid;
    final member =
        uid != null &&
        uid == SecureInteractions.memberUid &&
        !auth.isGuest &&
        auth.user?.isAnonymous != true &&
        uid != widget.sellerId;
    final future = _memberState(member ? uid : null);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            listingTr(context, 'الملف الشخصي للبائع', 'Seller profile'),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  stream: profile,
                  builder: (c, snapshot) {
                    final data = snapshot.data?.data();
                    final seller = snapshot.hasError || data == null
                        ? null
                        : PublicSeller.fromData(data);
                    return Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          SellerIdentityCard(
                            seller: seller,
                            onOpen: null,
                            status:
                                snapshot.connectionState ==
                                    ConnectionState.waiting
                                ? listingTr(c, 'جارٍ التحميل', 'Loading')
                                : listingTr(
                                    c,
                                    'بيانات البائع غير متاحة',
                                    'Seller data unavailable',
                                  ),
                          ),
                          if (member && seller != null)
                            FutureBuilder<({bool following, bool blocked})>(
                              key: ValueKey(_memberUid),
                              future: future,
                              builder: (c, state) {
                                final ready =
                                    state.connectionState ==
                                        ConnectionState.done &&
                                    !state.hasError &&
                                    state.hasData;
                                final blocked = ready && state.data!.blocked;
                                final following =
                                    ready && state.data!.following;
                                return Column(
                                  children: [
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      children: [
                                        OutlinedButton(
                                          onPressed:
                                              busy ||
                                                  !ready ||
                                                  (blocked && !following)
                                              ? null
                                              : () => act(
                                                  () =>
                                                      follow(uid!, !following),
                                                ),
                                          child: Text(
                                            following
                                                ? listingTr(
                                                    c,
                                                    'إلغاء المتابعة',
                                                    'Unfollow',
                                                  )
                                                : listingTr(
                                                    c,
                                                    'متابعة',
                                                    'Follow',
                                                  ),
                                          ),
                                        ),
                                        OutlinedButton(
                                          onPressed: busy || !ready || blocked
                                              ? null
                                              : () => act(() => rate(uid!)),
                                          child: Text(
                                            listingTr(c, 'تقييم', 'Rate'),
                                          ),
                                        ),
                                        OutlinedButton.icon(
                                          onPressed: busy
                                              ? null
                                              : () => act(() => report(uid!)),
                                          icon: const Icon(Icons.flag_outlined),
                                          label: Text(
                                            listingTr(c, 'إبلاغ', 'Report'),
                                          ),
                                        ),
                                        OutlinedButton.icon(
                                          onPressed: busy || !ready
                                              ? null
                                              : () => act(
                                                  () => block(uid!, !blocked),
                                                ),
                                          icon: Icon(
                                            blocked
                                                ? Icons.lock_open
                                                : Icons.block,
                                          ),
                                          label: Text(
                                            blocked
                                                ? listingTr(
                                                    c,
                                                    'إلغاء الحظر',
                                                    'Unblock',
                                                  )
                                                : listingTr(c, 'حظر', 'Block'),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (blocked)
                                      Text(
                                        listingTr(
                                          c,
                                          'حظرت هذا المستخدم',
                                          'You blocked this user',
                                        ),
                                      ),
                                    if (!ready)
                                      Text(
                                        listingTr(
                                          c,
                                          'لم يتم التحقق من حالة التفاعل',
                                          'Interaction status not verified',
                                        ),
                                      ),
                                    if (state.hasError)
                                      TextButton(
                                        onPressed: busy
                                            ? null
                                            : () => refreshMember(uid!),
                                        child: Text(
                                          listingTr(
                                            c,
                                            'إعادة المحاولة',
                                            'Retry',
                                          ),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                        ],
                      ),
                    );
                  },
                ),
                TabBar(
                  tabs: [
                    Tab(text: listingTr(context, 'المنتجات', 'Products')),
                    Tab(text: listingTr(context, 'الخدمات', 'Services')),
                  ],
                ),
                Expanded(
                  child: TabBarView(children: [items(false), items(true)]),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
