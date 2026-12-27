import '../../../moderation/data/moderation_service.dart';
import '../../../moderation/presentation/moderation_actions.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';

import '../../../../core/models/product.dart';
import '../../../../core/services/listing_links.dart';
import '../../../../core/widgets/listing_share_sheet.dart';
import '../../../../core/widgets/map_app_picker.dart';
import '../../../../core/services/editorial_picks_service.dart';
import '../../../../core/services/post_engagement_service.dart';
import '../../../../core/services/product_service.dart';
import '../../../../core/widgets/editorial_admin_action.dart';
import '../../../../core/widgets/paid_boost_confirmation.dart';
import '../../../../core/constants/iraq_governorates.dart';
import 'package:nba_markt/core/services/enhanced_auth_service.dart';
import 'package:nba_markt/core/services/coin_service.dart';
import 'package:nba_markt/features/chat/services/chat_service.dart';
import 'package:nba_markt/features/chat/presentation/pages/chat_detail_page.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../account/presentation/pages/seller_profile_page.dart';
import 'reviews_page.dart';
import '../widgets/product_detail_gallery.dart';
import '../../../home/presentation/widgets/discover_price_filter.dart';

class ProductDetailsPage extends StatefulWidget {
  final Product product;
  final PostEngagementService? engagementService;

  const ProductDetailsPage({
    Key? key,
    required this.product,
    this.engagementService,
  }) : super(key: key);

  @override
  State<ProductDetailsPage> createState() => _ProductDetailsPageState();
}

class _ProductDetailsPageState extends State<ProductDetailsPage> {

  Future<void> _deleteProduct(BuildContext context) async {
    // Confirm delete with reason
    String? reason = await showDialog<String>(
      context: context,
      builder: (context) {
        String? selectedReason;
        return AlertDialog(
          title: Text(_tr('سبب الحذف', 'Reason for Deletion')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<String>(
                title: Text(_tr('تم البيع', 'Sold')),
                value: 'sold',
                groupValue: selectedReason,
                onChanged: (val) {
                  selectedReason = val;
                  Navigator.of(context).pop(val);
                },
              ),
              RadioListTile<String>(
                title: Text(_tr('بدون سبب', 'Other')),
                value: 'other',
                groupValue: selectedReason,
                onChanged: (val) {
                  selectedReason = val;
                  Navigator.of(context).pop(val);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(_tr('إلغاء', 'Cancel')),
            ),
          ],
        );
      },
    );
    if (reason == null) return;

    try {
      // Save deletion info to Firestore
      final deletedDoc = await FirebaseFirestore.instance
          .collection('deleted_products')
          .doc(widget.product.id);
      await deletedDoc.set({
        'id': widget.product.id,
        'title': widget.product.name,
        'description': widget.product.description,
        'price': widget.product.price,
        'imagePaths': widget.product.images,
        'category': widget.product.category,
        'city': widget.product.city,
        'currency': widget.product.currency,
        'ownerId': widget.product.sellerId,
        'deletedAt': FieldValue.serverTimestamp(),
        'deleteReason': reason,
      });
      await ChatService().scheduleChatsDeletionForProduct(widget.product.id);
      await FirebaseFirestore.instance
          .collection('products')
          .doc(widget.product.id)
          .delete();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_tr('تم حذف المنتج!', 'Product deleted!'))),
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(_tr('فشل حذف المنتج', 'Failed to delete product'))),
      );
    }
  }

  String _selectedSize = '';
  String _selectedColor = '';
  bool _isFavorite = false;
  bool _isSavingFavorite = false;
  bool _isLiked = false;
  bool _isLiking = false;
  int _likeCount = 0;
  int _viewCount = 0;
  late final PostEngagementService _engagement = widget.engagementService ?? PostEngagementService();
  DateTime? _boostUntilLocal;
  bool _boostBusy = false;

  bool _canEditEditorial() {
    final auth = context.read<EnhancedAuthService>();
    return auth.user != null && !auth.isGuest && auth.appUser?.isAdmin == true &&
      auth.appUser?.userId == auth.user?.uid;
  }

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';
  String _tr(String ar, String en) => _isArabic ? ar : en;
  String get _cityLabel =>
      localizedIraqCity(widget.product.city, arabic: _isArabic);

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<EnhancedAuthService>();
    final currentUserId = auth.user?.uid;
    final appUser = auth.appUser;
    final viewerLat = appUser?.homeAddress1Lat ?? appUser?.homeAddress2Lat;
    final viewerLng = appUser?.homeAddress1Lng ?? appUser?.homeAddress2Lng;
    final distanceKm = _distanceKm(
      fromLat: viewerLat,
      fromLng: viewerLng,
      toLat: widget.product.locationLat,
      toLng: widget.product.locationLng,
    );
    final isOwner =
        currentUserId != null && currentUserId == widget.product.sellerId;
    final expired = widget.product.isExpiredAt(DateTime.now());
    final listingMode =
        (widget.product.attributes['listingMode'] ?? '').toString();
    final deliveryMode =
        (widget.product.attributes['deliveryMode'] ?? '').toString();
    final deliveryByAgreement =
        widget.product.attributes['deliveryPriceByAgreement'] == true;
    final deliveryPrice = widget.product.attributes['deliveryPrice'];
    final deliveryPriceCurrency =
        (widget.product.attributes['deliveryPriceCurrency'] ?? '').toString();

    final theme = Theme.of(context);
    final imageSources = productDetailImageSources(
        widget.product.images, widget.product.imageUrl);
    final dark = theme.brightness == Brightness.dark;
    final priceColor = dark ? const Color(0xFFFFAB66) : const Color(0xFFB84909);

    return Scaffold(
      appBar: CustomAppBar(
        title: _tr('تفاصيل الإعلان', 'Listing details'),
        actions: [
          ModerationActionsButton(targetType: ReportTarget.product, targetId: widget.product.id, targetUserId: widget.product.sellerId, targetUserName: widget.product.sellerName),
          if (_canEditEditorial())
            EditorialAdminAction(kind: EditorialListingKind.product,
              listingId: widget.product.id, title: widget.product.name,
              stillAuthorized: _canEditEditorial),
          IconButton(
            tooltip: _tr('إعجاب', 'Like'),
            isSelected: _isLiked,
            icon: Icon(
              _isLiked ? Icons.thumb_up : Icons.thumb_up_outlined,
              color: _isLiked ? Colors.blue : null,
            ),
            onPressed: _isLiking ? null : _toggleLike,
          ),
          IconButton(
            tooltip: _tr('المفضلة', 'Favorite'),
            isSelected: _isFavorite,
            icon: Icon(
              _isFavorite ? Icons.favorite : Icons.favorite_border,
              color: _isFavorite ? AppColors.error : null,
            ),
            onPressed: _isSavingFavorite ? null : _toggleFavorite,
          ),
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: expired && !isOwner ? null : ProductDetailActions(
        arabic: _isArabic,
        isOwner: isOwner,
        onPrimary: isOwner ? _showEditProductDialog : () => _startChatWithSeller(context),
        onShare: () => _showShareOptions(context),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SingleChildScrollView(
              key: const ValueKey('product-detail-scroll'),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (expired) ...[
                    _sectionCard(child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_tr('انتهت مدة الإعلان', 'Listing expired'),
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.error, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(isOwner
                            ? _tr('هذا الإعلان مخفي من اكتشف. يمكنك تجديده من حسابي ← منتجاتي.',
                                  'This listing is hidden from Discover. Renew it from Account → My Products.')
                            : _tr('هذا الإعلان لم يعد متاحاً.', 'This listing is no longer available.')),
                      ],
                    )),
                    const SizedBox(height: 10),
                  ],
                  ProductDetailGallery(
                    sources: imageSources,
                    arabic: _isArabic,
                    onOpen: (index) => _openImageViewer(imageSources, index),
                  ),
                  const SizedBox(height: 12),
                  _sectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.product.name,
                            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text('${formatDiscoverAmount(widget.product.price)} ${_currencyLabel(widget.product.currency)}',
                            style: theme.textTheme.headlineSmall?.copyWith(
                                color: priceColor, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 7, runSpacing: 7,
                          children: [
                            if (widget.product.condition.isNotEmpty)
                              _buildMetaChip(context, Icons.check_circle_outline,
                                  _conditionLabel(widget.product.condition)),
                            if (listingMode.isNotEmpty)
                              _buildMetaChip(context, Icons.sell_outlined, _listingModeLabel(listingMode)),
                            _buildMetaChip(context, expired ? Icons.timer_off_outlined : Icons.inventory_2_outlined,
                                expired ? _tr('منتهي', 'Expired')
                                  : widget.product.isInStock ? _tr('متوفر', 'In stock') : _tr('غير متوفر', 'Out of stock')),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 13, runSpacing: 6,
                          children: [
                            if (_cityLabel.isNotEmpty)
                              _metaItem(Icons.location_on_outlined, _cityLabel),
                            if (distanceKm != null && distanceKm <= 2000)
                              _metaItem(Icons.near_me_outlined,
                                  '${distanceKm < 10 ? distanceKm.toStringAsFixed(1) : _fmtNum(distanceKm)} ${_tr('كم', 'km')}'),
                            _metaItem(Icons.visibility_outlined,
                                '$_viewCount ${_tr('مشاهدة', 'views')}'),
                            _metaItem(Icons.thumb_up_outlined,
                                '$_likeCount ${_tr('إعجاب', 'likes')}'),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  _ProductSellerCard(
                    sellerId: widget.product.sellerId,
                    sellerName: widget.product.sellerName,
                    sellerAvatar: widget.product.sellerAvatar,
                    viewerId: auth.isGuest ? null : currentUserId,
                    arabic: _isArabic,
                    onOpen: _openSellerProfile,
                  ),
                  const SizedBox(height: 14),
                  _sectionCard(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_tr('الوصف', 'Description'),
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Text(widget.product.description.isNotEmpty ? widget.product.description
                          : _tr('لا يوجد وصف إضافي', 'No additional description'),
                          style: theme.textTheme.bodyMedium?.copyWith(height: 1.65)),
                    ],
                  )),
                  const SizedBox(height: 10),
                  _sectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_tr('معلومات المنتج', 'Product Information'),
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 10),
                        _buildInfoRow(context, Icons.location_on,
                            _tr('المدينة', 'City'), _cityLabel),
                        PublicListingMapButton(latitude: widget.product.locationLat, longitude: widget.product.locationLng),
                        if (widget.product.category.isNotEmpty)
                          _buildInfoRow(
                              context,
                              Icons.category,
                              _tr('الفئة', 'Category'),
                              _categoryLabel(widget.product.category)),
                        if (widget.product.brand.isNotEmpty)
                          _buildInfoRow(context, Icons.label,
                              _tr('العلامة', 'Brand'), widget.product.brand),
                        if (widget.product.condition.isNotEmpty)
                          _buildInfoRow(
                              context,
                              Icons.check_circle,
                              _tr('الحالة', 'Condition'),
                              _conditionLabel(widget.product.condition)),
                        if (listingMode.isNotEmpty)
                          _buildInfoRow(
                            context,
                            Icons.sell,
                            _tr('نوع العرض', 'Listing type'),
                            _listingModeLabel(listingMode),
                          ),
                        if (deliveryMode.isNotEmpty)
                          _buildInfoRow(
                            context,
                            Icons.local_shipping,
                            _tr('التوصيل', 'Delivery'),
                            _deliveryModeLabel(deliveryMode),
                          ),
                        if (deliveryMode == 'delivery_available')
                          _buildInfoRow(
                            context,
                            Icons.payments,
                            _tr('سعر التوصيل', 'Delivery price'),
                            deliveryByAgreement
                                ? _tr('بعد الاتفاق', 'By agreement')
                                : (deliveryPrice != null
                                    ? '${deliveryPrice.toString()} ${deliveryPriceCurrency == 'IQD' ? _tr('دينار', 'Dinar') : _tr('دولار', 'Dollar')}'
                                    : '-'),
                          ),
                        if (widget.product.sizes.isNotEmpty)
                          _buildInfoRow(
                              context,
                              Icons.straighten,
                              _tr('المقاسات', 'Sizes'),
                              widget.product.sizes.join(', ')),
                        if (widget.product.colors.isNotEmpty)
                          _buildInfoRow(
                              context,
                              Icons.color_lens,
                              _tr('الألوان', 'Colors'),
                              widget.product.colors.join(', ')),
                        ..._categoryAttributeRows(),
                        _buildInfoRow(
                            context,
                            Icons.date_range,
                            _tr('تاريخ النشر', 'Posted'),
                            widget.product.createdAt != null
                                ? _fmtDate(widget.product.createdAt!)
                                : '-'),
                        _buildInfoRow(
                            context,
                            Icons.date_range,
                            _tr('ينتهي في', 'Expires'),
                            widget.product.expiresAt != null
                                ? _fmtDate(widget.product.expiresAt!)
                                : '-'),
                      ],
                    ),
                  ),
                  if (isOwner) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _boostBusy || expired ? null : _boostProduct,
                        icon: const Icon(Icons.rocket_launch),
                        label: Text(_tr('ترويج مدفوع (30 عملة)',
                            'Paid boost (30 coins)')),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _deleteProduct(context),
                        icon:
                            const Icon(Icons.delete_outline, color: Colors.red),
                        label: Text(_tr('حذف', 'Delete'),
                            style: const TextStyle(color: Colors.red)),
                        style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.red)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionCard({required Widget child}) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: child,
    );
  }

  Widget _buildMetaChip(BuildContext context, IconData icon, String label) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final foreground = dark ? theme.colorScheme.onSurface : const Color(0xFF0C6476);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: dark ? theme.colorScheme.surfaceContainerHighest : const Color(0xFFE8F4F6),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 15, color: foreground),
        const SizedBox(width: 4),
        Flexible(child: Text(label, style: theme.textTheme.labelSmall?.copyWith(
            color: foreground, fontWeight: FontWeight.w700))),
      ]),
    );
  }

  Widget _metaItem(IconData icon, String label) {
    final theme = Theme.of(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: theme.colorScheme.onSurfaceVariant, size: 16),
      const SizedBox(width: 4),
      Flexible(child: Text(label, style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant))),
    ]);
  }

  Widget _buildInfoRow(BuildContext context, IconData icon, String label, String value) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(flex: 4, child: Text(label, style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant))),
        const SizedBox(width: 8),
        Expanded(flex: 6, child: Text(value, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
      ]),
    );
  }

  String _currencyLabel(String currency) {
    switch (currency.toUpperCase()) {
      case 'IQD': return _tr('د.ع', 'IQD');
      case 'USD': return _tr('دولار', 'USD');
      default: return currency;
    }
  }

  String _conditionLabel(String condition) {
    switch (condition.toLowerCase()) {
      case 'new':
      case 'جديد': return _tr('جديد', 'New');
      case 'used':
      case 'مستعمل': return _tr('مستعمل', 'Used');
      case 'needs_repair':
      case 'يحتاج صيانة': return _tr('يحتاج صيانة', 'Needs repair');
      default: return condition;
    }
  }

  String _categoryLabel(String category) {
    switch (category.toLowerCase()) {
      case 'cars': return _tr('سيارات', 'Cars');
      case 'houses': return _tr('عقارات', 'Real Estate');
      case 'clothes': return _tr('ملابس', 'Clothes');
      case 'electronics': return _tr('إلكترونيات', 'Electronics');
      case 'home': return _tr('منزل ومطبخ', 'Home & Kitchen');
      case 'other': return _tr('أخرى', 'Other');
      default: return category;
    }
  }

  /// Display only fields already collected by ProductUploadPage, not arbitrary
  /// internal attributes or discovery/admin metadata.
  List<Widget> _categoryAttributeRows() {
    final rows = <Widget>[];
    void add(String key, IconData icon, String label) {
      final value = widget.product.attributes[key];
      if ((value is String || value is num) && value.toString().trim().isNotEmpty) {
        rows.add(_buildInfoRow(context, icon, label, value.toString().trim()));
      }
    }
    add('km', Icons.speed_outlined, _tr('المسافة المقطوعة (كم)', 'Mileage (km)'));
    add('compatibleCars', Icons.directions_car_outlined, _tr('السيارات المتوافقة', 'Compatible cars'));
    add('area', Icons.square_foot, _tr('المساحة (م²)', 'Area (m²)'));
    add('rooms', Icons.meeting_room_outlined, _tr('الغرف', 'Rooms'));
    add('bathrooms', Icons.bathtub_outlined, _tr('الحمامات', 'Bathrooms'));
    if (widget.product.sizes.isEmpty) add('size', Icons.straighten, _tr('المقاس', 'Size'));
    add('material', Icons.checkroom_outlined, _tr('الخامة', 'Material'));
    return rows;
  }

  void _openSellerProfile() {
    final sellerId = widget.product.sellerId;
    if (sellerId == null || sellerId.trim().isEmpty) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => SellerProfilePage(
      sellerId: sellerId,
      sellerName: widget.product.sellerName,
      sellerAvatar: widget.product.sellerAvatar,
    )));
  }

  Future<void> _boostProduct() async {
    if (_boostBusy) return;
    final userId = context.read<EnhancedAuthService>().user?.uid;
    if (userId == null) return;
    setState(() => _boostBusy = true);
    try {
    final coinService = context.read<CoinService>();
    final ok = await confirmPaidBoost(context, balance: coinService.isLoading ? null : coinService.coins);
    if (!ok || !mounted || context.read<EnhancedAuthService>().user?.uid != userId) return;
    final result = await coinService.boostProductPost(
          userId: userId,
          productId: widget.product.id,
        );
    if (!mounted) return;
    final msg = result.success
        ? _tr('تم ترويج المنتج لمدة 24 ساعة', 'Product boosted for 24 hours')
        : result.insufficientCoins
            ? _tr('رصيدك غير كافٍ', 'Not enough coins')
            : result.dailyLimitReached
                ? _tr('وصلت للحد اليومي (3 ترويجات)',
                    'Daily limit reached (3 boosts)')
                : result.alreadyBoosted
                    ? _tr('المنتج مروّج بالفعل', 'Product is already boosted')
                    : _tr('تعذر تنفيذ العملية', 'Could not complete action');
    if (result.success) {
      setState(() {
        _boostUntilLocal = DateTime.now().add(const Duration(hours: 24));
      });
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_tr('تعذر تنفيذ العملية', 'Could not complete action'))));
    } finally { if (mounted) setState(() => _boostBusy = false); }
  }

  @override
  void initState() {
    super.initState();
    final auth = context.read<EnhancedAuthService>();
    final uid = auth.user?.uid;
    _isFavorite = uid != null && !auth.isGuest && widget.product.savedBy.contains(uid);
    _isLiked = uid != null && !auth.isGuest && widget.product.likedBy.contains(uid);
    _likeCount = widget.product.likeCount > widget.product.likedBy.length
        ? widget.product.likeCount : widget.product.likedBy.length;
    _viewCount = widget.product.viewCount;
    if (uid != null && !auth.isGuest && auth.user?.isAnonymous == false &&
        uid != widget.product.sellerId) {
      _recordView(uid);
    }
    _boostUntilLocal = widget.product.boostUntil;
    if (widget.product.sizes.isNotEmpty) {
      _selectedSize = widget.product.sizes.first;
    }
    if (widget.product.colors.isNotEmpty) {
      _selectedColor = widget.product.colors.first;
    }
  }

  void _startChatWithSeller(BuildContext context) async {
    try {
      // Get current user from EnhancedAuthService
      final authService =
          Provider.of<EnhancedAuthService>(context, listen: false);
      final currentUser = authService.user;
      final appUser = authService.appUser;

      // Use guest user if not authenticated
      if (currentUser == null || currentUser.isAnonymous || authService.isGuest) {
        if (context.mounted) Navigator.pushNamed(context, '/auth');
        return;
      }
      final targetId = widget.product.sellerId;
      if (targetId == null || targetId.isEmpty || targetId == currentUser.uid) return;
      final userId = currentUser.uid;
      final userName = currentUser.displayName ?? _tr('مستخدم','User');
      final userAvatar = appUser?.profileImageUrl ?? currentUser.photoURL;

      // Create or get existing chat with seller in Firestore
      final chatService = ChatService();
      final chatId = await chatService.getOrCreateChat(
        userId1: userId,
        userName1: userName,
        userAvatar1: userAvatar,
        userId2: targetId,
        userName2: widget.product.sellerName ?? 'البائع',
        userAvatar2: widget.product.sellerAvatar,
        productId: widget.product.id,
        productTitle: widget.product.name,
        productImageUrl: widget.product.imageUrl,
      );

      if (mounted) {
        // Navigate to ChatDetailPage with seller
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ChatDetailPage(
              chatId: chatId,
              otherUserId: widget.product.sellerId,
              otherUserName: widget.product.sellerName ?? 'البائع',
              otherUserAvatar: widget.product.sellerAvatar,
              currentUserId: userId,
              currentUserName: userName,
              currentUserAvatar: userAvatar,
              productId: widget.product.id,
              productTitle: widget.product.name,
              productImageUrl: widget.product.imageUrl,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  _tr('لا يمكن بدء المحادثة حالياً.', 'Messaging is currently unavailable.'))),
        );
      }
    }
  }

  void _showShareOptions(BuildContext context) {
    final product = widget.product;
    ListingShareSheet.show(
      context,
      link: product.isInStock &&
          (product.expiresAt == null || product.expiresAt!.isAfter(DateTime.now()))
          ? ListingLink.fromCollection('products', product.id) : null,
      title: product.name,
      price: productSharePrice(product.price, product.currency, arabic: _isArabic),
      city: _cityLabel,
    );
  }

  Widget _buildColorSelector() {
    return Wrap(
      spacing: 12,
      children: widget.product.colors.map((color) {
        final isSelected = _selectedColor == color;
        return GestureDetector(
          onTap: () {
            setState(() {
              _selectedColor = color;
            });
          },
          child: Column(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _getColorFromName(color),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected ? AppColors.primary : AppColors.border,
                    width: isSelected ? 3 : 1,
                  ),
                ),
                child: isSelected
                    ? const Icon(
                        Icons.check,
                        color: AppColors.white,
                        size: 20,
                      )
                    : null,
              ),
              const SizedBox(height: 4),
              Text(
                color,
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildProductFactsSection() {
    final createdAt = widget.product.createdAt;
    final expiresAt = widget.product.expiresAt;

    String formatDate(DateTime date) {
      final day = date.day.toString().padLeft(2, '0');
      final month = date.month.toString().padLeft(2, '0');
      final year = date.year.toString();
      return '$day.$month.$year';
    }

    final facts = <Map<String, String>>[
      {'label': _tr('الفئة', 'Category'), 'value': widget.product.category},
      {'label': _tr('العلامة', 'Brand'), 'value': widget.product.brand},
      {'label': _tr('المدينة', 'City'), 'value': _cityLabel},
      {'label': _tr('العملة', 'Currency'), 'value': widget.product.currency},
      {'label': _tr('الحالة', 'Condition'), 'value': widget.product.condition},
      {
        'label': _tr('الحالة', 'Stock'),
        'value': widget.product.isInStock
            ? _tr('متوفر', 'In stock')
            : _tr('غير متوفر', 'Out of stock')
      },
      {
        'label': _tr('الإعجابات', 'Likes'),
        'value': '$_likeCount'
      },
      {
        'label': _tr('المشاهدات', 'Views'),
        'value': '$_viewCount'
      },
      if (createdAt != null)
        {'label': _tr('تاريخ النشر', 'Posted'), 'value': formatDate(createdAt)},
      if (expiresAt != null)
        {'label': _tr('ينتهي في', 'Expires'), 'value': formatDate(expiresAt)},
      {
        'label': _tr('البائع', 'Seller'),
        'value': (widget.product.sellerName?.trim().isNotEmpty ?? false)
            ? widget.product.sellerName!.trim()
            : _tr('غير معروف', 'Unknown')
      },
    ];

    final sellerId = widget.product.sellerId;
    final sellerName = (widget.product.sellerName?.trim().isNotEmpty ?? false)
        ? widget.product.sellerName!.trim()
        : _tr('غير معروف', 'Unknown');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _tr('كل المعلومات', 'All Details'),
            style: AppTextStyles.titleMedium.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          ...facts.map(
            (fact) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 4,
                    child: Text(
                      '${fact['label']}:',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 6,
                    child: (fact['label'] == _tr('البائع', 'Seller') &&
                            sellerId != null &&
                            sellerId.isNotEmpty)
                        ? InkWell(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => SellerProfilePage(
                                    sellerId: sellerId,
                                    sellerName: sellerName,
                                    sellerAvatar: widget.product.sellerAvatar,
                                  ),
                                ),
                              );
                            },
                            child: Text(
                              fact['value'] ?? '-',
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: Theme.of(context).colorScheme.primary,
                                decoration: TextDecoration.underline,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          )
                        : Text(
                            fact['value'] ?? '-',
                            style: AppTextStyles.bodyMedium,
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _fmtNum(num v) {
    final s = v.toStringAsFixed(0);
    final neg = s.startsWith('-');
    final digits = neg ? s.substring(1) : s;
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    return (neg ? '-' : '') + buf.toString();
  }

  String _fmtDate(DateTime d) {
    final l = d.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(l.day)}/${two(l.month)}/${l.year}';
  }

  Future<void> _openImageViewer(List<String> imageSources, int initialIndex) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _FullscreenImageGallery(
          imageSources: imageSources,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  Widget _buildReviewsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              AppLocalizations.of(context)!.reviews,
              style: AppTextStyles.titleMedium.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ReviewsPage(
                      productId: widget.product.id,
                      productName: widget.product.name,
                    ),
                  ),
                );
              },
              child: Text(
                _tr('عرض الكل (${widget.product.reviewCount})',
                    'View All (${widget.product.reviewCount})'),
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Rating summary
        Row(
          children: [
            Row(
              children: List.generate(5, (index) {
                if (index < widget.product.rating.floor()) {
                  return const Icon(
                    Icons.star,
                    size: 16,
                    color: Colors.amber,
                  );
                } else if (index < widget.product.rating) {
                  return const Icon(
                    Icons.star_half,
                    size: 16,
                    color: Colors.amber,
                  );
                } else {
                  return const Icon(
                    Icons.star_border,
                    size: 16,
                    color: Colors.amber,
                  );
                }
              }),
            ),
            const SizedBox(width: 8),
            Text(
              widget.product.rating.toStringAsFixed(1),
              style: AppTextStyles.bodyMedium.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              _tr('(${widget.product.reviewCount} تقييم)',
                  '(${widget.product.reviewCount} reviews)'),
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Quick action button
        SizedBox(
          width: double.infinity,
          child: CustomButton(
            text: AppLocalizations.of(context)!.writeReview,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ReviewsPage(
                    productId: widget.product.id,
                    productName: widget.product.name,
                  ),
                ),
              );
            },
            type: ButtonType.outline,
          ),
        ),
      ],
    );
  }

  Widget _buildSizeSelector() {
    return Wrap(
      spacing: 8,
      children: widget.product.sizes.map((size) {
        final isSelected = _selectedSize == size;
        return GestureDetector(
          onTap: () {
            setState(() {
              _selectedSize = size;
            });
          },
          child: Container(
            width: 50,
            height: 40,
            decoration: BoxDecoration(
              color:
                  isSelected ? AppColors.primary : Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isSelected ? AppColors.primary : AppColors.border,
              ),
            ),
            child: Center(
              child: Text(
                size,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: isSelected ? AppColors.white : AppColors.textPrimary,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Color _getColorFromName(String colorName) {
    switch (colorName.toLowerCase()) {
      case 'black':
        return Colors.black;
      case 'white':
        return Colors.white;
      case 'blue':
        return Colors.blue;
      case 'red':
        return Colors.red;
      case 'green':
        return Colors.green;
      case 'yellow':
        return Colors.yellow;
      case 'pink':
        return Colors.pink;
      default:
        return Colors.grey;
    }
  }

  String? _engagementUid() {
    final auth = context.read<EnhancedAuthService>();
    final uid = auth.user?.uid;
    if (uid == null || auth.isGuest || auth.user?.isAnonymous == true) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        _tr('سجّل الدخول أولاً', 'Please sign in first'))));
      return null;
    }
    return uid;
  }

  bool _sameViewer(String uid) => mounted &&
      context.read<EnhancedAuthService>().user?.uid == uid &&
      !context.read<EnhancedAuthService>().isGuest;

  void _syncCachedProduct(String uid, PostEngagementResult result, {
    bool updateLike = false, bool updateSave = false,
  }) {
    context.read<ProductService?>()?.applyEngagementResult(widget.product.id, uid, result,
      updateLike: updateLike, updateSave: updateSave);
  }

  Future<void> _recordView(String uid) async {
    try {
      final result = await _engagement.recordView(EngagementListingKind.product, widget.product.id);
      if (!_sameViewer(uid)) return;
      setState(() {
        if (result.viewCount > _viewCount) _viewCount = result.viewCount;
      });
      _syncCachedProduct(uid, result);
    } catch (_) {
      // A failed metrics request must never prevent viewing a public listing.
    }
  }

  Future<void> _toggleFavorite() async {
    if (_isSavingFavorite) return;
    final uid = _engagementUid();
    if (uid == null) return;
    final previous = _isFavorite;
    final desired = !previous;
    setState(() {
      _isSavingFavorite = true;
      _isFavorite = desired;
      widget.product.isFavorite = desired;
    });
    try {
      final result = await _engagement.setSaved(EngagementListingKind.product, widget.product.id, desired);
      if (!_sameViewer(uid)) return;
      setState(() {
        _isFavorite = result.saved;
        widget.product.isFavorite = result.saved;
      });
      _syncCachedProduct(uid, result, updateSave: true);
    } catch (_) {
      if (!_sameViewer(uid)) return;
      setState(() {
        _isFavorite = previous;
        widget.product.isFavorite = previous;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_tr('تعذر حفظ المفضلة', 'Failed to save favorite'))));
    } finally {
      if (mounted) setState(() => _isSavingFavorite = false);
    }
  }

  String _listingModeLabel(String mode) {
    switch (mode) {
      case 'sell':
        return _tr('للبيع', 'For sale');
      case 'rent':
        return _tr('للإيجار', 'For rent');
      case 'both':
        return _tr('للبيع أو للإيجار', 'For sale or rent');
      default:
        return mode;
    }
  }

  String _deliveryModeLabel(String mode) {
    switch (mode) {
      case 'no_delivery':
        return _tr('لا توجد خدمة توصيل', 'No delivery service');
      case 'delivery_available':
        return _tr('متوفرة خدمة توصيل', 'Delivery service available');
      default:
        return mode;
    }
  }

  Future<void> _showEditProductDialog() async {
    final titleController = TextEditingController(text: widget.product.name);
    final descController =
        TextEditingController(text: widget.product.description);
    final priceController =
        TextEditingController(text: widget.product.price.toStringAsFixed(0));

    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_tr('تعديل المنتج', 'Edit Product')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: InputDecoration(labelText: _tr('العنوان', 'Title')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descController,
                maxLines: 3,
                decoration:
                    InputDecoration(labelText: _tr('الوصف', 'Description')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: priceController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: _tr('السعر', 'Price')),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(_tr('إلغاء', 'Cancel')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(_tr('حفظ', 'Save')),
          ),
        ],
      ),
    );

    if (shouldSave != true) return;

    try {
      final updatedPrice =
          double.tryParse(priceController.text.trim().replaceAll(',', '.')) ??
              widget.product.price;

      await FirebaseFirestore.instance
          .collection('products')
          .doc(widget.product.id)
          .update({
        'name': titleController.text.trim(),
        'title': titleController.text.trim(),
        'description': descController.text.trim(),
        'price': updatedPrice,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              _tr('تم تحديث المنتج بنجاح', 'Product updated successfully')),
        ),
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_tr('فشل تحديث المنتج', 'Failed to update product')),
        ),
      );
    }
  }

  Future<void> _toggleLike() async {
    if (_isLiking) return;
    final uid = _engagementUid();
    if (uid == null) return;
    final previousLiked = _isLiked;
    final previousCount = _likeCount;
    final desired = !previousLiked;
    setState(() {
      _isLiking = true;
      _isLiked = desired;
      _likeCount = desired ? _likeCount + 1 : (_likeCount - 1).clamp(0, 1 << 30).toInt();
    });
    try {
      final result = await _engagement.setLiked(EngagementListingKind.product, widget.product.id, desired);
      if (!_sameViewer(uid)) return;
      setState(() {
        _isLiked = result.liked;
        _likeCount = result.likeCount;
        widget.product.isLiked = result.liked;
      });
      _syncCachedProduct(uid, result, updateLike: true);
    } catch (_) {
      if (!_sameViewer(uid)) return;
      setState(() {
        _isLiked = previousLiked;
        _likeCount = previousCount;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_tr('تعذر حفظ الإعجاب', 'Failed to save like'))));
    } finally {
      if (mounted) setState(() => _isLiking = false);
    }
  }

  double? _distanceKm({
    required double? fromLat,
    required double? fromLng,
    required double? toLat,
    required double? toLng,
  }) {
    if (fromLat == null || fromLng == null || toLat == null || toLng == null) {
      return null;
    }
    final meters = Geolocator.distanceBetween(fromLat, fromLng, toLat, toLng);
    return meters / 1000.0;
  }
}

class _FullscreenImageGallery extends StatefulWidget {
  final List<String> imageSources;
  final int initialIndex;

  const _FullscreenImageGallery({
    required this.imageSources,
    required this.initialIndex,
  });

  @override
  State<_FullscreenImageGallery> createState() =>
      _FullscreenImageGalleryState();
}

class _FullscreenImageGalleryState extends State<_FullscreenImageGallery> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          '${_currentIndex + 1}/${widget.imageSources.length}',
          style: const TextStyle(color: Colors.white),
        ),
      ),
      body: PageView.builder(
        controller: _pageController,
        itemCount: widget.imageSources.length,
        onPageChanged: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        itemBuilder: (context, index) {
          return InteractiveViewer(
            minScale: 0.8,
            maxScale: 4,
            child: Theme(
              data: ThemeData.dark(),
              child: Builder(builder: (context) => buildProductDetailPhoto(
                context, widget.imageSources[index], BoxFit.contain, 2048)),
            ),
          );
        },
      ),
    );
  }
}


/// The existing seller profile remains the single place for following and
/// rating a seller. Only signed-in viewers may resolve its existing public
/// profile summary; guests retain the listing's name and avatar without a read.
class _ProductSellerCard extends StatefulWidget {
  const _ProductSellerCard({required this.sellerId, required this.sellerName,
    required this.sellerAvatar, required this.viewerId, required this.arabic,
    required this.onOpen});
  final String? sellerId, sellerName, sellerAvatar, viewerId;
  final bool arabic;
  final VoidCallback onOpen;
  @override
  State<_ProductSellerCard> createState() => _ProductSellerCardState();
}

class _ProductSellerCardState extends State<_ProductSellerCard> {
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _summary;
  bool get _hasSeller => widget.sellerId?.trim().isNotEmpty == true;
  String _tr(String ar, String en) => widget.arabic ? ar : en;

  void _resolveSummary() {
    _summary = _hasSeller && widget.viewerId != null && widget.viewerId != 'guest_user'
        ? FirebaseFirestore.instance.collection('public_profiles').doc(widget.sellerId!).snapshots()
        : null;
  }
  @override
  void initState() { super.initState(); _resolveSummary(); }
  @override
  void didUpdateWidget(covariant _ProductSellerCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sellerId != widget.sellerId || oldWidget.viewerId != widget.viewerId) _resolveSummary();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      key: ValueKey('${widget.viewerId}:${widget.sellerId}'),
      stream: _summary,
      builder: (context, snapshot) {
        final data = snapshot.data?.data() ?? const <String, dynamic>{};
        final rawName = data['name'] is String ? (data['name'] as String).trim() : '';
        final fallbackName = widget.sellerName?.trim() ?? '';
        final name = rawName.isNotEmpty ? rawName : fallbackName.isNotEmpty
            ? fallbackName : _tr('غير معروف', 'Unknown');
        final rating = data['sellerRatingAvg'];
        final count = data['sellerRatingCount'];
        final hasRating = rating is num && count is num && count > 0 && rating.isFinite;
        return Material(
          color: theme.cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15),
              side: BorderSide(color: theme.colorScheme.outlineVariant)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _hasSeller ? widget.onOpen : null,
            child: Padding(
              padding: const EdgeInsets.all(11),
              child: Row(children: [
                ClipOval(child: SizedBox(width: 44, height: 44,
                  child: (widget.sellerAvatar?.trim().isNotEmpty ?? false)
                      ? buildProductDetailPhoto(context, widget.sellerAvatar!.trim(), BoxFit.cover, 120)
                      : ColoredBox(color: theme.colorScheme.surfaceContainerHighest,
                          child: Icon(Icons.person_outline, color: theme.colorScheme.onSurfaceVariant)),
                )),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                  Text(_tr('البائع', 'Seller'), style: theme.textTheme.bodySmall),
                  if (hasRating) Text('★ ${rating.toStringAsFixed(1)} (${count.toInt()} ${_tr('تقييم', 'reviews')})',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.brightness == Brightness.dark
                          ? const Color(0xFFFFAB66) : const Color(0xFFB84909), fontWeight: FontWeight.w700)),
                ])),
                if (_hasSeller) ...[
                  const SizedBox(width: 8),
                  Flexible(child: Text(widget.viewerId == null || widget.viewerId == widget.sellerId
                          ? _tr('صفحة البائع', 'Seller profile')
                          : _tr('متابعة وتقييم البائع', 'Seller profile & reviews'),
                      textAlign: TextAlign.center, style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.brightness == Brightness.dark ? theme.colorScheme.onSurface : const Color(0xFF0C6476),
                          fontWeight: FontWeight.w700))),
                  Icon(widget.arabic ? Icons.chevron_left : Icons.chevron_right, size: 18),
                ],
              ]),
            ),
          ),
        );
      },
    );
  }
}
