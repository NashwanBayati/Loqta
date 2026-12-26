import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:provider/provider.dart';

import '../services/enhanced_auth_service.dart';
import '../services/listing_links.dart';
import '../services/coin_service.dart';
import '../services/secure_interactions.dart';
import '../../features/account/presentation/pages/seller_profile_page.dart';
import '../../features/chat/presentation/pages/chat_detail_page.dart';
import '../../features/chat/services/chat_service.dart';

import 'listing_detail_presentation.dart';
import 'moderation_dialog.dart';
export 'listing_detail_presentation.dart';

typedef OwnerListingEdit = Future<void> Function(
  BuildContext,
  Map<String, dynamic>,
);

class UnavailableListingPage extends StatelessWidget {
  const UnavailableListingPage({
    super.key,
    this.invalidLink = false,
    this.connectionIssue = false,
  });
  final bool invalidLink, connectionIssue;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(listingTr(context, 'تفاصيل الإعلان', 'Listing details'))),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.link_off, size: 48),
            const SizedBox(height: 16),
            Text(
              invalidLink
                  ? listingTr(context, 'رابط الإعلان غير صالح.', 'Invalid listing link.')
                  : connectionIssue
                      ? listingTr(context, 'تعذر التحقق من الإعلان. تحقق من اتصالك بالإنترنت.', 'Unable to verify this listing. Check your internet connection.')
                      : listingTr(context, 'هذا الإعلان غير متاح. ربما تم حذفه أو انتهت صلاحيته.', 'This listing is unavailable. It may have been deleted or expired.'),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
              icon: const Icon(Icons.home_outlined),
              label: Text(listingTr(context, 'العودة إلى الرئيسية', 'Back to home')),
            ),
          ],
        ),
      ),
    ),
  );
}

class MarketplaceListingPage extends StatefulWidget {
  const MarketplaceListingPage({
    super.key,
    required this.collection,
    required this.id,
    required this.ownerEdit,
    this.ownerBoost,
    this.ownerManagement = true,
    this.publicOnly = false,
  });
  final String collection, id;
  final OwnerListingEdit ownerEdit;
  final OwnerListingEdit? ownerBoost;
  final bool ownerManagement;
  final bool publicOnly;
  @override
  State<MarketplaceListingPage> createState() => _MarketplaceListingPageState();
}

class _MarketplaceListingPageState extends State<MarketplaceListingPage> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> listing;
  bool busy = false;
  String? _memberKey;
  Future<({ListingInteractionState interaction, bool blocked})>? _memberFuture;
  bool _sameMember(String uid) =>
      mounted &&
      SecureInteractions.memberUid == uid &&
      context.read<EnhancedAuthService>().user?.uid == uid &&
      !context.read<EnhancedAuthService>().isGuest;
  Future<({ListingInteractionState interaction, bool blocked})> _loadMember(
    String uid,
    String sellerId,
  ) async {
    final state = await SecureInteractions.savedState(
      widget.collection,
      widget.id,
    );
    final blocked = sellerId == uid
        ? false
        : await SecureInteractions.isBlocked(sellerId);
    if (!_sameMember(uid)) throw StateError('Authentication changed');
    return (interaction: state, blocked: blocked);
  }

  Future<({ListingInteractionState interaction, bool blocked})>? _memberState(
    String? uid,
    String sellerId,
  ) {
    final key = uid == null || sellerId.isEmpty
        ? null
        : '$uid:${widget.collection}:${widget.id}:$sellerId';
    if (_memberKey != key) {
      _memberKey = key;
      _memberFuture = key == null ? null : _loadMember(uid!, sellerId);
    }
    return _memberFuture;
  }

  void _refreshMember(String uid, String sellerId) {
    if (_sameMember(uid)) {
      setState(() => _memberFuture = _loadMember(uid, sellerId));
    }
  }

  Future<void> _toggle(
    String uid,
    String sellerId,
    String action,
    bool active,
  ) async {
    if (!_sameMember(uid)) return;
    final result = await SecureInteractions.listing(
      widget.collection,
      widget.id,
      action,
      active: active,
    );
    if (!_sameMember(uid)) return;
    if (result['ok'] != true) throw StateError('Operation failed');
    _refreshMember(uid, sellerId);
  }

  Future<void> _report(String uid) async {
    final draft = await showModerationReportDialog(context);
    if (draft == null || !_sameMember(uid)) return;
    final result = await SecureInteractions.reportListing(
      widget.collection,
      widget.id,
      draft.reason,
      note: draft.note,
    );
    if (!_sameMember(uid)) return;
    if (result['ok'] != true || listingText(result['reportId']).isEmpty)
      throw StateError('Report not confirmed');
    result['duplicate'] == true
        ? notice(
            'سبق إرسال بلاغ عن هذا الإعلان',
            'A report for this listing was already submitted',
          )
        : notice('تم إرسال البلاغ للمراجعة', 'Report submitted for review');
  }

  Future<void> _block(String uid, String sellerId, bool active) async {
    if (!await confirmMarketplaceBlock(context, active: active) ||
        !_sameMember(uid))
      return;
    await SecureInteractions.blockUser(sellerId, active);
    if (!_sameMember(uid)) return;
    _refreshMember(uid, sellerId);
    notice(
      active ? 'تم حظر المستخدم' : 'تم إلغاء الحظر',
      active ? 'User blocked' : 'User unblocked',
    );
  }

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
        .snapshots(includeMetadataChanges: true);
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
    } on FirebaseFunctionsException catch (error) {
      if (error.code == 'resource-exhausted') {
        notice(
          'بلغت الحد اليومي للبلاغات أو التفاعلات',
          'Daily report or interaction limit reached',
        );
      } else if (error.code == 'permission-denied') {
        notice(
          'التفاعل أو التواصل غير متاح',
          'Interaction or contact unavailable',
        );
      } else if (error.code == 'failed-precondition') {
        notice(
          'هذه العملية غير متاحة حالياً',
          'This operation is currently unavailable',
        );
      } else {
        notice(
          'تعذر تنفيذ العملية. حاول مرة أخرى.',
          'Could not complete the action. Try again.',
        );
      }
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
    if (!_sameMember(uid) ||
        await SecureInteractions.isBlocked(sellerId) ||
        !_sameMember(uid)) {
      notice('التواصل غير متاح', 'Contact unavailable');
      return;
    }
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
    final ownerUid = SecureInteractions.memberUid;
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
    if (confirmed == true &&
        ownerUid != null &&
        _sameMember(ownerUid) &&
        ownerUid == raw[service ? 'ownerId' : 'sellerId']) {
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
        uid != null &&
        uid == SecureInteractions.memberUid &&
        !auth.isGuest &&
        auth.user?.isAnonymous != true;
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: listing,
      builder: (context, snapshot) {
        final candidate = snapshot.data?.data();
        if (snapshot.connectionState == ConnectionState.waiting && candidate == null) {
          return Scaffold(
            appBar: AppBar(title: Text(listingTr(context, 'تفاصيل الإعلان', 'Listing details'))),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        final serverConfirmed = snapshot.data?.metadata.isFromCache == false &&
            snapshot.data?.metadata.hasPendingWrites == false;
        final unavailable = snapshot.hasError || candidate == null ||
            (widget.publicOnly && (!serverConfirmed || !isPublicListing(candidate)));
        if (unavailable) {
          final error = snapshot.error;
          return UnavailableListingPage(
            connectionIssue: (error is FirebaseException &&
                    error.code != 'permission-denied' &&
                    error.code != 'not-found') ||
                (widget.publicOnly && !snapshot.hasError && !serverConfirmed),
          );
        }
        // Public links and shares are never derived from stale/private data.
        final raw = candidate!;
        final publicListing = serverConfirmed && isPublicListing(raw);
        final data = ListingPresentation.fromData(context, raw, service);
        final sellerId = listingText(raw[service ? 'ownerId' : 'sellerId']);
        final owner = member && uid == sellerId;
        final future = _memberState(member ? uid : null, sellerId);
        return FutureBuilder<
          ({ListingInteractionState interaction, bool blocked})
        >(
          key: ValueKey(_memberKey),
          future: future,
          builder: (context, stateSnapshot) {
            final ready =
                member &&
                future != null &&
                stateSnapshot.connectionState == ConnectionState.done &&
                !stateSnapshot.hasError &&
                stateSnapshot.hasData;
            final state = ready ? stateSnapshot.data : null;
            final saved = state?.interaction.saved == true;
            final liked = state?.interaction.liked == true;
            final blocked = state?.blocked == true;
            return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: sellerStream(sellerId),
              builder: (context, profile) {
                final sellerRaw = profile.hasError
                    ? null
                    : profile.data?.data();
                final seller = sellerRaw == null
                    ? null
                    : PublicSeller.fromData(sellerRaw);
                final canChat =
                    ready &&
                    !blocked &&
                    !owner &&
                    seller != null &&
                    sellerId.isNotEmpty;
                return Scaffold(
                  appBar: AppBar(
                    title: Text(
                      listingTr(context, 'تفاصيل الإعلان', 'Listing details'),
                    ),
                    actions: [
                      if (publicListing && ListingLink.fromCollection(widget.collection, widget.id) != null)
                        Builder(
                          builder: (shareContext) => IconButton(
                            tooltip: listingTr(context, 'مشاركة', 'Share'),
                            icon: const Icon(Icons.share_outlined),
                            onPressed: busy ? null : () => run(() async {
                              if (!isPublicListing(raw)) {
                                notice('الإعلان غير متاح', 'Listing unavailable');
                                return;
                              }
                              final text = listingShareText(
                                link: ListingLink.fromCollection(widget.collection, widget.id)!,
                                title: data.title,
                                price: data.price,
                                city: data.city,
                                arabic: Localizations.localeOf(shareContext).languageCode == 'ar',
                              );
                              if (await ListingShare.share(text)) {
                                notice('تم نسخ الإعلان والرابط للمشاركة', 'Listing and link copied to share');
                              }
                            }),
                          ),
                        ),
                      IconButton(
                        tooltip: listingTr(context, 'المفضلة', 'Favorite'),
                        onPressed: busy || !ready || (blocked && !saved)
                            ? null
                            : () => run(
                                () => _toggle(uid!, sellerId, 'save', !saved),
                              ),
                        icon: Icon(
                          saved ? Icons.favorite : Icons.favorite_border,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      IconButton(
                        tooltip: listingTr(context, 'إعجاب', 'Like'),
                        onPressed:
                            busy || !ready || owner || (blocked && !liked)
                            ? null
                            : () => run(
                                () => _toggle(uid!, sellerId, 'like', !liked),
                              ),
                        icon: Icon(
                          liked ? Icons.thumb_up : Icons.thumb_up_outlined,
                        ),
                      ),
                      if (member && !owner)
                        IconButton(
                          tooltip: blocked
                              ? listingTr(context, 'إلغاء الحظر', 'Unblock')
                              : listingTr(
                                  context,
                                  'حظر المستخدم',
                                  'Block user',
                                ),
                          onPressed: busy || !ready || seller == null
                              ? null
                              : () =>
                                    run(() => _block(uid!, sellerId, !blocked)),
                          icon: Icon(blocked ? Icons.lock_open : Icons.block),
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
                                  label: Text(
                                    listingTr(context, 'تعديل', 'Edit'),
                                  ),
                                ),
                                if (widget.ownerBoost != null)
                                  OutlinedButton.icon(
                                    onPressed:
                                        busy || !CoinService.mutationsEnabled
                                        ? null
                                        : () => run(
                                            () => widget.ownerBoost!(
                                              context,
                                              raw,
                                            ),
                                          ),
                                    icon: const Icon(
                                      Icons.rocket_launch_outlined,
                                    ),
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
                                  onPressed: busy
                                      ? null
                                      : () => run(() => remove(raw)),
                                  icon: const Icon(Icons.delete_outline),
                                  label: Text(
                                    listingTr(context, 'حذف', 'Delete'),
                                  ),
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
                                                  sellerId,
                                                  seller!,
                                                  data,
                                                ),
                                              ),
                                        icon: const Icon(
                                          Icons.chat_bubble_outline,
                                        ),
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
                                      onPressed:
                                          busy ||
                                              !member ||
                                              owner ||
                                              seller == null
                                          ? null
                                          : () => run(() => _report(uid!)),
                                      icon: const Icon(Icons.flag_outlined),
                                      label: Text(
                                        listingTr(context, 'إبلاغ', 'Report'),
                                      ),
                                    ),
                                  ],
                                ),
                                if (blocked)
                                  Text(
                                    listingTr(
                                      context,
                                      'حظرت هذا المستخدم. يمكنك إلغاء الحظر.',
                                      'You blocked this user. You may unblock them.',
                                    ),
                                  ),
                                if (member && !ready) ...[
                                  Text(
                                    listingTr(
                                      context,
                                      'لم يتم التحقق من حالة التفاعل',
                                      'Interaction status not verified',
                                    ),
                                  ),
                                  if (stateSnapshot.hasError)
                                    TextButton(
                                      onPressed: busy
                                          ? null
                                          : () =>
                                                _refreshMember(uid!, sellerId),
                                      child: Text(
                                        listingTr(
                                          context,
                                          'إعادة المحاولة',
                                          'Retry',
                                        ),
                                      ),
                                    ),
                                ],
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
                                profile.connectionState ==
                                    ConnectionState.waiting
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
                            style: Theme.of(context).textTheme.titleLarge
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
                                  color: Theme.of(context)
                                      .colorScheme
                                      .secondary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        listingTr(
                                          context,
                                          'اتفق بأمان',
                                          'Agree safely',
                                        ),
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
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
      },
    );
  }
}
