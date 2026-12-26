import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:provider/provider.dart';

import 'package:url_launcher/url_launcher.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';

import '../../../../core/models/product.dart';
import '../../../../core/services/editorial_picks_service.dart';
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

class ProductDetailsPage extends StatefulWidget {
  final Product product;

  const ProductDetailsPage({
    Key? key,
    required this.product,
  }) : super(key: key);

  @override
  State<ProductDetailsPage> createState() => _ProductDetailsPageState();
}

class _ProductDetailsPageState extends State<ProductDetailsPage> {
  int _currentImageIndex = 0;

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
    final l10n = AppLocalizations.of(context)!;
    final currentUserId = context.watch<EnhancedAuthService>().user?.uid;
    final appUser = context.watch<EnhancedAuthService>().appUser;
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
    final listingMode =
        (widget.product.attributes['listingMode'] ?? '').toString();
    final deliveryMode =
        (widget.product.attributes['deliveryMode'] ?? '').toString();
    final deliveryByAgreement =
        widget.product.attributes['deliveryPriceByAgreement'] == true;
    final deliveryPrice = widget.product.attributes['deliveryPrice'];
    final deliveryPriceCurrency =
        (widget.product.attributes['deliveryPriceCurrency'] ?? '').toString();

    return Scaffold(
      appBar: CustomAppBar(
        title: widget.product.name,
        actions: [
          if (_canEditEditorial())
            EditorialAdminAction(kind: EditorialListingKind.product,
              listingId: widget.product.id, title: widget.product.name,
              stillAuthorized: _canEditEditorial),
          IconButton(
            icon: Icon(
              _isLiked ? Icons.thumb_up : Icons.thumb_up_outlined,
              color: _isLiked ? Colors.blue : null,
            ),
            onPressed: _isLiking ? null : _toggleLike,
          ),
          IconButton(
            icon: Icon(
              _isFavorite ? Icons.favorite : Icons.favorite_border,
              color: _isFavorite ? AppColors.error : null,
            ),
            onPressed: _isSavingFavorite ? null : _toggleFavorite,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          if (widget.product.images.isNotEmpty ||
              widget.product.imageUrl.isNotEmpty)
            _buildImageSection(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.product.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.headlineSmall.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? const Color(0xFFD4AF37)
                              : AppColors.primary,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _fmtNum(widget.product.price) +
                              ' ' +
                              widget.product.currency,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      _buildMetaChip(context, Icons.remove_red_eye,
                          '${widget.product.viewCount} ${_tr('مشاهدة', 'views')}'),
                      _buildMetaChip(context, Icons.thumb_up,
                          '$_likeCount ${_tr('إعجاب', 'likes')}'),
                      _buildMetaChip(
                          context, Icons.location_on, _cityLabel),
                      if (distanceKm != null && distanceKm <= 2000)
                        _buildMetaChip(context, Icons.near_me,
                            '${distanceKm < 10 ? distanceKm.toStringAsFixed(1) : _fmtNum(distanceKm)} ${_tr('كم', 'km')}'),
                      if (widget.product.category.isNotEmpty)
                        _buildMetaChip(
                            context, Icons.category, widget.product.category),
                      if (widget.product.brand.isNotEmpty)
                        _buildMetaChip(
                            context, Icons.label, widget.product.brand),
                      if (widget.product.condition.isNotEmpty)
                        _buildMetaChip(context, Icons.check_circle,
                            widget.product.condition),
                      if (widget.product.isInStock)
                        _buildMetaChip(context, Icons.inventory_2,
                            _tr('متوفر', 'In stock')),
                      if (!widget.product.isInStock)
                        _buildMetaChip(context, Icons.inventory_2,
                            _tr('غير متوفر', 'Out of stock')),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(_tr('الوصف', 'Description'),
                      style: AppTextStyles.titleMedium
                          .copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text(widget.product.description,
                      style: AppTextStyles.bodyLarge),
                  const SizedBox(height: 20),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Theme.of(context).dividerColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_tr('معلومات المنتج', 'Product Information'),
                            style: AppTextStyles.titleSmall
                                .copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 10),
                        _buildInfoRow(
                            context,
                            Icons.person,
                            _tr('البائع', 'Seller'),
                            widget.product.sellerName ??
                                _tr('غير معروف', 'Unknown'), onTap: () {
                          if ((widget.product.sellerId ?? '').isEmpty) return;
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => SellerProfilePage(
                                sellerId: widget.product.sellerId!,
                                sellerName: widget.product.sellerName ?? '',
                                sellerAvatar: widget.product.sellerAvatar,
                              ),
                            ),
                          );
                        }),
                        _buildInfoRow(context, Icons.location_on,
                            _tr('المدينة', 'City'), _cityLabel),
                        if (widget.product.category.isNotEmpty)
                          _buildInfoRow(
                              context,
                              Icons.category,
                              _tr('الفئة', 'Category'),
                              widget.product.category),
                        if (widget.product.brand.isNotEmpty)
                          _buildInfoRow(context, Icons.label,
                              _tr('العلامة', 'Brand'), widget.product.brand),
                        if (widget.product.condition.isNotEmpty)
                          _buildInfoRow(
                              context,
                              Icons.check_circle,
                              _tr('الحالة', 'Condition'),
                              widget.product.condition),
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
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isOwner
                              ? _showEditProductDialog
                              : () => _startChatWithSeller(context),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(
                            isOwner
                                ? _tr('تعديل', 'Edit')
                                : _tr('الرسائل', 'Messages'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => _showShareOptions(context),
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                Theme.of(context).colorScheme.primary,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(_tr('مشاركة', 'Share'),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ],
                  ),
                  if (isOwner) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _boostBusy ? null : _boostProduct,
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
        ],
      ),
    );
  }

  Widget _buildMetaChip(BuildContext context, IconData icon, String label) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Chip(
      avatar: Icon(
        icon,
        size: 16,
        color: isDark ? AppColors.primary : AppColors.primary,
      ),
      label: Text(
        label,
        style: AppTextStyles.labelSmall.copyWith(
          color: isDark ? Colors.white : AppColors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
      backgroundColor: isDark ? const Color(0xFF2C2C2C) : Colors.grey[100],
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );
  }

  Widget _buildInfoRow(
      BuildContext context, IconData icon, String label, String value,
      {VoidCallback? onTap}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Text('$label: ',
              style: AppTextStyles.bodyMedium
                  .copyWith(fontWeight: FontWeight.w600)),
          Expanded(
            child: GestureDetector(
              onTap: onTap,
              child: Text(value,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: onTap != null
                        ? Theme.of(context).colorScheme.primary
                        : null,
                    decoration: onTap != null ? TextDecoration.underline : null,
                  )),
            ),
          ),
        ],
      ),
    );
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
    final currentUserId = context.read<EnhancedAuthService>().user?.uid;
    _isFavorite = currentUserId != null
        ? widget.product.savedBy.contains(currentUserId) ||
            widget.product.isFavorite
        : widget.product.isFavorite;
    _isLiked = currentUserId != null
        ? widget.product.likedBy.contains(currentUserId) ||
            widget.product.isLiked
        : widget.product.isLiked;
    _likeCount = widget.product.likeCount > 0
        ? widget.product.likeCount
        : widget.product.likedBy.length;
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
      final userId = currentUser?.uid ?? 'guest_user';
      final userName = currentUser?.displayName ?? 'زائر';
      final userAvatar = appUser?.profileImageUrl ?? currentUser?.photoURL;

      // Create or get existing chat with seller in Firestore
      final chatService = ChatService();
      final chatId = await chatService.getOrCreateChat(
        userId1: userId,
        userName1: userName,
        userAvatar1: userAvatar,
        userId2: widget.product.sellerId ?? 'seller_unknown',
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
                  _tr('خطأ في فتح المحادثة: $e', 'Error opening chat: $e'))),
        );
      }
    }
  }

  void _showShareOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(16),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).dividerColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              // Title
              Text(
                _tr('مشاركة المنتج', 'Share Product'),
                style: AppTextStyles.titleMedium.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 20),
              // Copy Link Option
              ListTile(
                leading: const Icon(Icons.link),
                title: Text(_tr('نسخ الرابط', 'Copy Link')),
                onTap: () {
                  _copyProductLink();
                  Navigator.pop(context);
                },
              ),
              // WhatsApp Share Option
              ListTile(
                leading: const Icon(Icons.chat),
                title: Text(_tr('مشاركة على WhatsApp', 'Share on WhatsApp')),
                onTap: () {
                  _shareOnWhatsApp();
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _copyProductLink() {
    final message =
        '🛍️ ${_tr('اطلع على هذا المنتج في تطبيق LOQTA!', 'Check out this product on LOQTA!')}\n\n'
        '📦 ${_tr('المنتج', 'Product')}: ${widget.product.name}\n'
        '💰 ${_tr('السعر', 'Price')}: ${widget.product.price.toStringAsFixed(2)} \$\n'
        '📍 ${_tr('المدينة', 'City')}: ${_cityLabel}\n\n'
        '${_tr('حمّل تطبيق LOQTA مجاناً:', 'Download LOQTA app for free:')}\n'
        '▶ Android: https://play.google.com/store/apps/details?id=com.loqta.nba_markt';

    Clipboard.setData(ClipboardData(text: message)).then((_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_tr('تم نسخ معلومات المنتج', 'Product info copied')),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    });
  }

  void _shareOnWhatsApp() async {
    try {
      final message = Uri.encodeComponent(
          '🛍️ ${_tr('اطلع على هذا المنتج في تطبيق LOQTA!', 'Check out this product on LOQTA!')}\n\n'
          '📦 ${_tr('المنتج', 'Product')}: ${widget.product.name}\n'
          '💰 ${_tr('السعر', 'Price')}: ${widget.product.price.toStringAsFixed(2)} \$\n'
          '📍 ${_tr('المدينة', 'City')}: ${_cityLabel}\n\n'
          '${_tr('حمّل تطبيق LOQTA مجاناً:', 'Download LOQTA app for free:')}\n'
          '▶ Android: https://play.google.com/store/apps/details?id=com.loqta.nba_markt');

      final whatsappUrl = 'https://wa.me/?text=$message';

      if (await canLaunchUrl(Uri.parse(whatsappUrl))) {
        await launchUrl(Uri.parse(whatsappUrl));
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_tr(
                'WhatsApp غير مثبت',
                'WhatsApp is not installed',
              )),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_tr(
              'خطأ في المشاركة',
              'Error sharing',
            )),
          ),
        );
      }
    }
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
        'value': '${widget.product.likeCount}'
      },
      {
        'label': _tr('المشاهدات', 'Views'),
        'value': '${widget.product.viewCount}'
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

  Widget _buildImageSection() {
    final imageSources = widget.product.images.isNotEmpty
        ? widget.product.images
        : (widget.product.imageUrl.isNotEmpty
            ? [widget.product.imageUrl]
            : <String>[]);

    if (imageSources.isEmpty) {
      return SizedBox(
        height: 300,
        child: Container(
          color: Colors.grey.shade300,
          child: const Center(
            child: Icon(Icons.image_not_supported_outlined, size: 48),
          ),
        ),
      );
    }

    return SizedBox(
      height: 300,
      child: Stack(
        children: [
          PageView.builder(
            onPageChanged: (index) {
              setState(() {
                _currentImageIndex = index;
              });
            },
            itemCount: imageSources.length,
            itemBuilder: (context, index) {
              return GestureDetector(
                onTap: () => _openImageViewer(imageSources, index),
                child: _buildDetailImage(source: imageSources[index]),
              );
            },
          ),
          if (imageSources.length > 1)
            Positioned(
              right: 12,
              bottom: 12,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  '${_currentImageIndex + 1}/${imageSources.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDetailImage({required String source}) {
    final isNetwork =
        source.startsWith('http://') || source.startsWith('https://');

    if (isNetwork) {
      return Image.network(
        source,
        fit: BoxFit.cover,
        width: double.infinity,
        cacheWidth: 1440,
        cacheHeight: 1440,
        filterQuality: FilterQuality.medium,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            color: Colors.grey.shade300,
            child: const Center(
              child: Icon(Icons.broken_image_outlined, size: 48),
            ),
          );
        },
      );
    }

    return Image.file(
      File(source),
      fit: BoxFit.cover,
      width: double.infinity,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          color: Colors.grey.shade300,
          child: const Center(
            child: Icon(Icons.broken_image_outlined, size: 48),
          ),
        );
      },
    );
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

  Future<void> _toggleFavorite() async {
    final userId = context.read<EnhancedAuthService>().user?.uid;
    if (userId == null || _isSavingFavorite) return;

    final previousFavorite = _isFavorite;
    final nextFavorite = !_isFavorite;

    setState(() {
      _isSavingFavorite = true;
      _isFavorite = nextFavorite;
      widget.product.isFavorite = nextFavorite;
    });

    try {
      final postRef = FirebaseFirestore.instance
          .collection('products')
          .doc(widget.product.id);

      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(postRef);
        if (!snap.exists) throw Exception('Product not found');

        final data = snap.data() ?? <String, dynamic>{};
        final savedBy = List<String>.from(
            data['savedBy'] as List? ?? data['likedBy'] as List? ?? const []);

        var changed = false;
        if (nextFavorite && !savedBy.contains(userId)) {
          savedBy.add(userId);
          changed = true;
        } else if (!nextFavorite && savedBy.contains(userId)) {
          savedBy.remove(userId);
          changed = true;
        }

        if (changed) {
          tx.update(postRef, {
            'savedBy': savedBy,
          });
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isFavorite = previousFavorite;
        widget.product.isFavorite = previousFavorite;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                _tr('تعذر حفظ المفضلة', 'Failed to save favorite'))),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSavingFavorite = false;
        });
      }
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
    final likerId = context.read<EnhancedAuthService>().user?.uid;
    if (likerId == null || _isLiking) return;

    final previousLiked = _isLiked;
    final previousLikeCount = _likeCount;
    final nextLiked = !_isLiked;

    setState(() {
      _isLiking = true;
      _isLiked = nextLiked;
      _likeCount =
          nextLiked ? _likeCount + 1 : (_likeCount - 1).clamp(0, 1 << 30);
    });

    try {
      final postRef = FirebaseFirestore.instance
          .collection('products')
          .doc(widget.product.id);

      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(postRef);
        if (!snap.exists) throw Exception('Product not found');

        final data = snap.data() ?? <String, dynamic>{};
        final likedBy = List<String>.from(data['likedBy'] as List? ?? const []);

        if (nextLiked && !likedBy.contains(likerId)) {
          likedBy.add(likerId);
        } else if (!nextLiked && likedBy.contains(likerId)) {
          likedBy.remove(likerId);
        }

        tx.update(postRef, {
          'likedBy': likedBy,
          'likeCount': likedBy.length,
          'hasNewLikesForSeller': nextLiked,
        });

        if (mounted) {
          setState(() {
            _likeCount = likedBy.length;
          });
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLiked = previousLiked;
        _likeCount = previousLikeCount;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_tr('تعذر حفظ الإعجاب', 'Failed to save like'))),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLiking = false;
        });
      }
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
          final source = widget.imageSources[index];
          final isNetwork =
              source.startsWith('http://') || source.startsWith('https://');

          return InteractiveViewer(
            minScale: 0.8,
            maxScale: 4,
            child: Center(
              child: isNetwork
                  ? Image.network(
                      source,
                      fit: BoxFit.contain,
                      cacheWidth: 2048,
                      cacheHeight: 2048,
                      filterQuality: FilterQuality.medium,
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(
                          Icons.broken_image_outlined,
                          color: Colors.white,
                          size: 56,
                        );
                      },
                    )
                  : Image.file(
                      File(source),
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(
                          Icons.broken_image_outlined,
                          color: Colors.white,
                          size: 56,
                        );
                      },
                    ),
            ),
          );
        },
      ),
    );
  }
}
