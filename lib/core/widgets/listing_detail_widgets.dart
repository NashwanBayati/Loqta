import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';

import '../services/enhanced_auth_service.dart';
import '../services/coin_service.dart';
import '../services/secure_interactions.dart';
import '../../features/account/presentation/pages/seller_profile_page.dart';
import '../../features/chat/presentation/pages/chat_detail_page.dart';
import '../../features/chat/services/chat_service.dart';

import 'listing_detail_presentation.dart';
export 'listing_detail_presentation.dart';

typedef OwnerListingEdit = Future<void> Function(
  BuildContext,
  Map<String, dynamic>,
);

class MarketplaceListingPage extends StatefulWidget {
  const MarketplaceListingPage({
    super.key,
    required this.collection,
    required this.id,
    required this.ownerEdit,
    this.ownerBoost,
    this.ownerManagement = true,
  });
  final String collection, id;
  final OwnerListingEdit ownerEdit;
  final OwnerListingEdit? ownerBoost;
  final bool ownerManagement;
  @override
  State<MarketplaceListingPage> createState() => _MarketplaceListingPageState();
}

class _MarketplaceListingPageState extends State<MarketplaceListingPage> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> listing;
  bool busy = false;
  String? _sellerId;
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _sellerStream;
  Stream<DocumentSnapshot<Map<String, dynamic>>>? sellerStream(String id) {
    if (_sellerId != id) {
      _sellerId = id;
      _sellerStream = id.isEmpty || id.contains('/')
          ? null
          : FirebaseFirestore.instance
              .collection('public_profiles')
              .doc(id)
              .snapshots();
    }
    return _sellerStream;
  }

  bool get service => widget.collection == 'services';
  @override
  void initState() {
    super.initState();
    listing = FirebaseFirestore.instance
        .collection(widget.collection)
        .doc(widget.id)
        .snapshots();
  }

  void notice(String ar, String en) {
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(listingTr(context, ar, en))));
  }

  Future<void> run(Future<void> Function() work) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await work();
    } catch (_) {
      notice(
        'تعذر تنفيذ العملية. حاول مرة أخرى.',
        'Could not complete the action. Try again.',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> chat(
    String sellerId,
    PublicSeller seller,
    ListingPresentation data,
  ) async {
    final auth = context.read<EnhancedAuthService>();
    final user = auth.user;
    if (user == null ||
        auth.isGuest ||
        user.isAnonymous ||
        user.uid == sellerId) {
      notice('سجل الدخول أولاً', 'Sign in first');
      return;
    }
    final uid = user.uid;
    final name = listingText(user.displayName).isEmpty
        ? listingTr(context, 'مستخدم', 'User')
        : listingText(user.displayName);
    final sellerName = seller.name.isEmpty
        ? listingTr(context, 'بائع', 'Seller')
        : seller.name;
    final photo = data.images.firstOrNull;
    final id = await ChatService().getOrCreateChat(
      userId1: uid,
      userName1: name,
      userAvatar1: listingPhoto(user.photoURL),
      userId2: sellerId,
      userName2: sellerName,
      userAvatar2: seller.photo,
      productId: widget.id,
      productTitle: data.title,
      productImageUrl: photo,
    );
    if (!mounted || context.read<EnhancedAuthService>().user?.uid != uid)
      return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatDetailPage(
          chatId: id,
          otherUserId: sellerId,
          otherUserName: sellerName,
          otherUserAvatar: seller.photo,
          currentUserId: uid,
          currentUserName: name,
          currentUserAvatar: listingPhoto(user.photoURL),
          productId: widget.id,
          productTitle: data.title,
          productImageUrl: photo,
        ),
      ),
    );
  }

  Future<void> remove(Map<String, dynamic> raw) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(listingTr(c, 'حذف الإعلان؟', 'Delete listing?')),
        content: Text(
          listingTr(
            c,
            'سيُحذف الإعلان من العرض. لا يتم تسجيله كمباع.',
            'The listing will be removed. It will not be marked as sold.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(listingTr(c, 'إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(listingTr(c, 'حذف', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      final db = FirebaseFirestore.instance;
      final ref = db.collection(widget.collection).doc(widget.id);
      if (!service) {
        final batch = db.batch();
        batch.set(db.collection('deleted_products').doc(widget.id), {
          'id': widget.id,
          'title': listingText(raw['name']),
          'ownerId': raw['sellerId'],
          'deletedAt': FieldValue.serverTimestamp(),
          'deleteReason': 'other',
        });
        batch.delete(ref);
        await batch.commit();
      } else {
        await ref.delete();
      }
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<EnhancedAuthService>();
    final uid = auth.user?.uid;
    final member =
        uid != null && !auth.isGuest && auth.user?.isAnonymous != true;
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: listing,
      builder: (context, snapshot) {
        final raw = snapshot.data?.data();
        if (snapshot.hasError || raw == null)
          return Scaffold(
            appBar: AppBar(
              title: Text(
                listingTr(context, 'تفاصيل الإعلان', 'Listing details'),
              ),
            ),
            body: Center(
              child: snapshot.connectionState == ConnectionState.waiting
                  ? const CircularProgressIndicator()
                  : Text(
                      snapshot.hasError
                          ? listingTr(
                              context,
                              'تعذر تحميل الإعلان',
                              'Unable to load listing',
                            )
                          : listingTr(
                              context,
                              'الإعلان غير موجود',
                              'Listing unavailable',
                            ),
                    ),
            ),
          );
        final data = ListingPresentation.fromData(context, raw, service);
        final sellerId = listingText(raw[service ? 'ownerId' : 'sellerId']);
        final owner = member && uid == sellerId;
        final saved = member &&
            raw['savedBy'] is List &&
            (raw['savedBy'] as List).contains(uid);
        final liked = member &&
            raw['likedBy'] is List &&
            (raw['likedBy'] as List).contains(uid);
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: sellerStream(sellerId),
          builder: (context, profile) {
            final sellerRaw = profile.hasError ? null : profile.data?.data();
            final seller =
                sellerRaw == null ? null : PublicSeller.fromData(sellerRaw);
            final canChat =
                member && !owner && seller != null && sellerId.isNotEmpty;
            return Scaffold(
              appBar: AppBar(
                title: Text(
                  listingTr(context, 'تفاصيل الإعلان', 'Listing details'),
                ),
                actions: [
                  IconButton(
                    tooltip: listingTr(context, 'المفضلة', 'Favorite'),
                    onPressed: busy
                        ? null
                        : () => member
                            ? run(() async {
                                await SecureInteractions.listing(
                                  widget.collection,
                                  widget.id,
                                  'save',
                                  active: !saved,
                                );
                              })
                            : notice('سجل الدخول أولاً', 'Sign in first'),
                    icon: Icon(
                      saved ? Icons.favorite : Icons.favorite_border,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  IconButton(
                    tooltip: listingTr(context, 'إعجاب', 'Like'),
                    onPressed: busy
                        ? null
                        : () => member
                            ? run(() async {
                                await SecureInteractions.listing(
                                  widget.collection,
                                  widget.id,
                                  'like',
                                  active: !liked,
                                );
                              })
                            : notice('سجل الدخول أولاً', 'Sign in first'),
                    icon: Icon(
                      liked ? Icons.thumb_up : Icons.thumb_up_outlined,
                    ),
                  ),
                ],
              ),
              bottomNavigationBar: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: owner && widget.ownerManagement
                      ? Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: busy
                                  ? null
                                  : () => run(
                                        () => widget.ownerEdit(context, raw),
                                      ),
                              icon: const Icon(Icons.edit),
                              label: Text(listingTr(context, 'تعديل', 'Edit')),
                            ),
                            if (widget.ownerBoost != null)
                              OutlinedButton.icon(
                                onPressed: busy || !CoinService.mutationsEnabled
                                    ? null
                                    : () => run(
                                          () =>
                                              widget.ownerBoost!(context, raw),
                                        ),
                                icon: const Icon(Icons.rocket_launch_outlined),
                                label: Text(
                                  CoinService.mutationsEnabled
                                      ? listingTr(context, 'ترويج', 'Boost')
                                      : listingTr(
                                          context,
                                          'الترويج غير متاح',
                                          'Boost unavailable',
                                        ),
                                ),
                              ),
                            OutlinedButton.icon(
                              onPressed:
                                  busy ? null : () => run(() => remove(raw)),
                              icon: const Icon(Icons.delete_outline),
                              label: Text(listingTr(context, 'حذف', 'Delete')),
                            ),
                          ],
                        )
                      : owner
                          ? const SizedBox.shrink()
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: FilledButton.icon(
                                        onPressed: busy || !canChat
                                            ? null
                                            : () => run(
                                                  () => chat(
                                                      sellerId, seller!, data),
                                                ),
                                        icon: const Icon(
                                            Icons.chat_bubble_outline),
                                        label: Text(
                                          listingTr(
                                            context,
                                            'راسل البائع',
                                            'Message seller',
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    OutlinedButton.icon(
                                      onPressed: null,
                                      icon: const Icon(Icons.flag_outlined),
                                      label: Text(
                                        listingTr(context, 'إبلاغ', 'Report'),
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  listingTr(
                                    context,
                                    'الإبلاغ والحظر غير متاحين حالياً.',
                                    'Reporting and blocking are not available yet.',
                                  ),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                if (!member)
                                  Text(
                                    listingTr(
                                      context,
                                      'سجل الدخول للمراسلة.',
                                      'Sign in to message.',
                                    ),
                                  ),
                              ],
                            ),
                ),
              ),
              body: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView(
                    padding: const EdgeInsets.all(14),
                    children: [
                      ListingGallery(
                        key: ValueKey(data.images.join('|')),
                        images: data.images,
                      ),
                      const SizedBox(height: 14),
                      ListingSummary(data: data),
                      const SizedBox(height: 12),
                      SellerIdentityCard(
                        seller: seller,
                        status:
                            profile.connectionState == ConnectionState.waiting
                                ? listingTr(
                                    context,
                                    'جارٍ تحميل البائع',
                                    'Loading seller',
                                  )
                                : listingTr(
                                    context,
                                    'بيانات البائع غير متاحة',
                                    'Seller data unavailable',
                                  ),
                        onOpen: seller == null
                            ? null
                            : () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        SellerProfilePage(sellerId: sellerId),
                                  ),
                                ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        listingTr(
                          context,
                          service ? 'وصف الخدمة' : 'وصف المنتج',
                          service
                              ? 'Service description'
                              : 'Product description',
                        ),
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        data.description.isEmpty
                            ? listingTr(
                                context,
                                'لا يوجد وصف',
                                'No description',
                              )
                            : data.description,
                      ),
                      const SizedBox(height: 18),
                      ListingPanel(
                        child: Row(
                          children: [
                            Icon(
                              Icons.shield_outlined,
                              color: Theme.of(context).colorScheme.secondary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    listingTr(
                                      context,
                                      'اتفق بأمان',
                                      'Agree safely',
                                    ),
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  Text(
                                    listingTr(
                                      context,
                                      'لا تحول مبلغاً قبل المعاينة وتوثيق الاتفاق.',
                                      'Do not transfer money before inspection and agreement.',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
