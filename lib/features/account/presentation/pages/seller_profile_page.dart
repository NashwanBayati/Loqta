import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/product.dart';
import '../../../../core/models/service.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/services/secure_interactions.dart';
import '../../../../core/widgets/listing_detail_widgets.dart';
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
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> profile;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> products, services;
  @override
  void initState() {
    super.initState();
    final db = FirebaseFirestore.instance;
    profile = db.collection('public_profiles').doc(widget.sellerId).snapshots();
    products = db
        .collection('products')
        .where('sellerId', isEqualTo: widget.sellerId)
        .limit(60)
        .snapshots();
    services = db
        .collection('services')
        .where('ownerId', isEqualTo: widget.sellerId)
        .limit(60)
        .snapshots();
  }

  Future<void> act(Future<void> Function() task) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await task();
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

  Future<void> rate() async {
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
    if (rating != null)
      await SecureInteractions.seller(
        widget.sellerId,
        'rate',
        rating: rating.toDouble(),
      );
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
            itemCount: docs.length + (docs.length == 60 ? 1 : 0),
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (c, i) {
              if (i == docs.length)
                return Text(
                  listingTr(
                    c,
                    'يتم عرض أول 60 إعلاناً',
                    'Showing the first 60 listings',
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
        !auth.isGuest &&
        auth.user?.isAnonymous != true &&
        uid != widget.sellerId;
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
                            Wrap(
                              spacing: 10,
                              children: [
                                StreamBuilder<
                                  DocumentSnapshot<Map<String, dynamic>>
                                >(
                                  stream: FirebaseFirestore.instance
                                      .collection('users')
                                      .doc(widget.sellerId)
                                      .collection('followers')
                                      .doc(uid)
                                      .snapshots(),
                                  builder: (c, follow) {
                                    final following =
                                        follow.data?.exists == true;
                                    return OutlinedButton(
                                      onPressed:
                                          busy ||
                                              follow.hasError ||
                                              follow.connectionState ==
                                                  ConnectionState.waiting
                                          ? null
                                          : () => act(
                                              () => SecureInteractions.seller(
                                                widget.sellerId,
                                                'follow',
                                                active: !following,
                                              ),
                                            ),
                                      child: Text(
                                        following
                                            ? listingTr(
                                                c,
                                                'إلغاء المتابعة',
                                                'Unfollow',
                                              )
                                            : listingTr(c, 'متابعة', 'Follow'),
                                      ),
                                    );
                                  },
                                ),
                                OutlinedButton(
                                  onPressed: busy ? null : () => act(rate),
                                  child: Text(listingTr(c, 'تقييم', 'Rate')),
                                ),
                              ],
                            ),
                          Text(
                            listingTr(
                              c,
                              'الإبلاغ والحظر غير متاحين حالياً.',
                              'Reporting and blocking are not available yet.',
                            ),
                            style: Theme.of(c).textTheme.bodySmall,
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
