import '../../../../core/constants/iraq_governorates.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/models/service.dart';
import '../../../../core/services/editorial_picks_service.dart';
import '../../../../core/widgets/editorial_admin_action.dart';
import '../../../../core/widgets/paid_boost_confirmation.dart';
import '../../../../core/services/coin_service.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/services/service_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../account/presentation/pages/seller_profile_page.dart';
import '../../../chat/presentation/pages/chat_detail_page.dart';
import '../../../chat/services/chat_service.dart';
import '../widgets/simple_service_form.dart';

class ServiceDetailsPage extends StatefulWidget {
  final Service service;
  final bool showOwnerManagement;

  const ServiceDetailsPage({
    super.key,
    required this.service,
    this.showOwnerManagement = false,
  });

  @override
  State<ServiceDetailsPage> createState() => _ServiceDetailsPageState();
}

class _ServiceDetailsPageState extends State<ServiceDetailsPage> {
  bool _isLiked = false;
  bool _boostBusy = false;

  bool _canEditEditorial() {
    final auth = context.read<EnhancedAuthService>();
    return auth.user != null && !auth.isGuest && auth.appUser?.isAdmin == true &&
      auth.appUser?.userId == auth.user?.uid;
  }
  bool _isLiking = false;
  int _likeCount = 0;
  int _currentImageIndex = 0;
  final ServiceService _serviceService = ServiceService();
  late Service _service;

  Service get service => _service;

  String getLocalizedCity(String city, BuildContext context) {
    for (var gov in IraqGovernorates.all) {
      if (city == gov.nameEnglish || city == gov.nameArabic) {
        return _isArabic(context) ? gov.nameArabic : gov.nameEnglish;
      }
    }
    return city;
  }

  bool _isArabic(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'ar';

  String _tr(BuildContext context, String ar, String en) =>
      _isArabic(context) ? ar : en;

  @override
  Widget build(BuildContext context) {
    final currentUserId = context.watch<EnhancedAuthService>().user?.uid;
    final appUser = context.watch<EnhancedAuthService>().appUser;
    final viewerLat = appUser?.homeAddress1Lat ?? appUser?.homeAddress2Lat;
    final viewerLng = appUser?.homeAddress1Lng ?? appUser?.homeAddress2Lng;
    final distanceKm = _distanceKm(
      fromLat: viewerLat,
      fromLng: viewerLng,
      toLat: service.locationLat,
      toLng: service.locationLng,
    );
    final isOwner = currentUserId != null && currentUserId == service.ownerId;
    final canManage = isOwner && widget.showOwnerManagement;

    return Scaffold(
      appBar: CustomAppBar(
        title: service.title,
        actions: [
          if (_canEditEditorial())
            EditorialAdminAction(kind: EditorialListingKind.service,
              listingId: service.id, title: service.title,
              stillAuthorized: _canEditEditorial),
          IconButton(
            icon: Icon(
              _isLiked ? Icons.thumb_up : Icons.thumb_up_outlined,
              color: _isLiked ? Colors.blue : null,
            ),
            onPressed: _isLiking ? null : _toggleLike,
          ),
        ],
      ),
      body: Column(
        children: [
          if (service.images.isNotEmpty)
            SizedBox(
              height: 280,
              child: Stack(
                children: [
                  PageView.builder(
                    itemCount: service.images.length,
                    onPageChanged: (index) {
                      setState(() {
                        _currentImageIndex = index;
                      });
                    },
                    itemBuilder: (context, index) {
                      final imagePath = service.images[index];
                      return GestureDetector(
                        onTap: () => _openImageViewer(service.images, index),
                        child: imagePath.startsWith('http')
                            ? Image.network(
                                imagePath,
                                fit: BoxFit.cover,
                                width: double.infinity,
                                cacheWidth: 1440,
                                cacheHeight: 1440,
                                filterQuality: FilterQuality.medium,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    color: Colors.grey[300],
                                    child: const Icon(Icons.image_not_supported,
                                        size: 64),
                                  );
                                },
                              )
                            : Image.file(
                                File(imagePath),
                                fit: BoxFit.cover,
                                width: double.infinity,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    color: Colors.grey[300],
                                    child: const Icon(Icons.image_not_supported,
                                        size: 64),
                                  );
                                },
                              ),
                      );
                    },
                  ),
                  if (service.images.length > 1)
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          '${_currentImageIndex + 1}/${service.images.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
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
                          service.title,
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
                          service.salary,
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
                      _buildMetaChip(
                        context,
                        Icons.remove_red_eye,
                        '${service.viewCount} ${_tr(context, 'مشاهدة', 'views')}',
                      ),
                      _buildMetaChip(
                        context,
                        Icons.thumb_up,
                        '$_likeCount ${_tr(context, 'إعجاب', 'likes')}',
                      ),
                      _buildMetaChip(
                        context,
                        Icons.location_on,
                        getLocalizedCity(service.city, context),
                      ),
                      if (distanceKm != null)
                        _buildMetaChip(
                          context,
                          Icons.near_me,
                          '${distanceKm.toStringAsFixed(1)} km',
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _tr(context, 'الوصف', 'Description'),
                    style: AppTextStyles.titleMedium.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    service.description,
                    style: AppTextStyles.bodyLarge,
                  ),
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
                        Text(
                          _tr(context, 'معلومات الخدمة', 'Service Information'),
                          style: AppTextStyles.titleSmall.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _buildInfoRow(
                            context,
                            Icons.person,
                            _tr(context, 'الاسم', 'Name'),
                            service.name, onTap: () {
                          if (service.ownerId.isEmpty) return;
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => SellerProfilePage(
                                sellerId: service.ownerId,
                                sellerName: service.name,
                              ),
                            ),
                          );
                        }),
                        _buildInfoRow(
                            context,
                            Icons.location_on,
                            _tr(context, 'المدينة', 'City'),
                            getLocalizedCity(service.city, context)),
                        _buildInfoRow(context, Icons.cake,
                            _tr(context, 'العمر', 'Age'), '${service.age}'),
                        _buildInfoRow(
                            context,
                            Icons.work_history,
                            _tr(context, 'الخبرة', 'Experience'),
                            '${service.experienceYears} ${_tr(context, 'سنوات', 'years')}'),
                        _buildInfoRow(
                            context,
                            Icons.phone,
                            _tr(context, 'التواصل', 'Contact'),
                            service.contact),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (service.hasTeam || service.hasCar)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(10),
                        border:
                            Border.all(color: Theme.of(context).dividerColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _tr(context, 'معلومات إضافية', 'Additional Info'),
                            style: AppTextStyles.titleSmall.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (service.hasTeam)
                            Text(
                              _tr(context, 'لديه فريق عمل', 'Has team'),
                              style: AppTextStyles.bodyMedium,
                            ),
                          if (service.hasCar)
                            Text(
                              _tr(context, 'لديه سيارة', 'Has car'),
                              style: AppTextStyles.bodyMedium,
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                children: [
                  Row(
                    children: [
                      if (!canManage) ...[
                        Expanded(
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.chat),
                            label:
                                Text(_tr(context, 'بدء محادثة', 'Start Chat')),
                            onPressed: () =>
                                _startChatWithService(context, service),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => _showShareOptions(context),
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                Theme.of(context).colorScheme.primary,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: Text(_tr(context, 'مشاركة', 'Share')),
                        ),
                      ),
                      if (canManage) ...[
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _editService,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: Text(
                              _tr(context, 'تعديل', 'Edit'),
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (canManage) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.rocket_launch),
                        label: Text(_tr(context, 'ترويج مدفوع (30 عملة)',
                            'Paid boost (30 coins)')),
                        onPressed: _boostBusy ? null : () async {
                          if (_boostBusy) return;
                          final userId =
                              context.read<EnhancedAuthService>().user?.uid;
                          if (userId == null) return;
                          setState(() => _boostBusy = true);
                          try {
                          final coinService = context.read<CoinService>();
                          final ok = await confirmPaidBoost(context, balance: coinService.isLoading ? null : coinService.coins);
                          if (!ok || !mounted || context.read<EnhancedAuthService>().user?.uid != userId) return;
                          final result = await coinService.boostServicePost(
                                userId: userId,
                                serviceId: service.id,
                              );
                          if (!context.mounted) return;
                          final msg = result.success
                              ? _tr(context, 'تم ترويج الخدمة لمدة 24 ساعة',
                                  'Service boosted for 24 hours')
                              : result.insufficientCoins
                                  ? _tr(context, 'رصيدك غير كافٍ',
                                      'Not enough coins')
                                  : result.dailyLimitReached
                                      ? _tr(
                                          context,
                                          'وصلت للحد اليومي (3 ترويجات)',
                                          'Daily limit reached (3 boosts)')
                                      : result.alreadyBoosted
                                          ? _tr(context, 'الخدمة مروّجة بالفعل',
                                              'Service is already boosted')
                                          : _tr(context, 'تعذر تنفيذ العملية',
                                              'Could not complete action');
                          ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(content: Text(msg)));
                          } catch (_) {
                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              content: Text(_tr(context,'تعذر تنفيذ العملية','Could not complete action'))));
                          } finally { if (mounted) setState(() => _boostBusy = false); }
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _deleteService,
                        icon:
                            const Icon(Icons.delete_outline, color: Colors.red),
                        label: Text(_tr(context, 'حذف', 'Delete'),
                            style: const TextStyle(color: Colors.red)),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.red),
                        ),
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

  Widget _buildInfoRow(
      BuildContext context, IconData icon, String label, String value,
      {VoidCallback? onTap}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: AppTextStyles.bodyMedium.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Expanded(
            child: onTap == null
                ? Text(value, style: AppTextStyles.bodyMedium)
                : InkWell(
                    onTap: onTap,
                    child: Text(
                      value,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        decoration: TextDecoration.underline,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetaChip(BuildContext context, IconData icon, String text) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1F1F1F) : Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.primary : Theme.of(context).dividerColor,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.primary),
          const SizedBox(width: 6),
          Text(
            text,
            style: AppTextStyles.bodySmall.copyWith(
              color: isDark ? AppColors.primary : AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  void _startChatWithService(BuildContext context, Service service) async {
    try {
      final authService =
          Provider.of<EnhancedAuthService>(context, listen: false);
      final currentUser = authService.user;
      final appUser = authService.appUser;

      final userId = currentUser?.uid ?? 'guest_user';
      final userName = currentUser?.displayName ?? 'زائر';
      final userAvatar = appUser?.profileImageUrl ?? currentUser?.photoURL;

      final chatService = ChatService();
      final chatId = await chatService.getOrCreateChat(
        userId1: userId,
        userName1: userName,
        userAvatar1: userAvatar,
        userId2: service.ownerId,
        userName2: service.name,
        userAvatar2: null,
        productId: service.id,
        productTitle: service.title,
        productImageUrl: service.images.isNotEmpty ? service.images[0] : null,
      );

      if (!context.mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ChatDetailPage(
            chatId: chatId,
            otherUserId: service.ownerId,
            otherUserName: service.name,
            otherUserAvatar: null,
            currentUserId: userId,
            currentUserName: userName,
            currentUserAvatar: userAvatar,
            productId: service.id,
            productTitle: service.title,
            productImageUrl:
                service.images.isNotEmpty ? service.images[0] : null,
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text(_tr(context, 'خطأ في فتح المحادثة', 'Error opening chat')),
        ),
      );
    }
  }

  Future<void> _editService() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      enableDrag: false,
      isDismissible: false,
      builder: (context) => SimpleServiceForm(
        initialService: service,
        onSubmit: (updated) async {
          try {
            final auth = context.read<EnhancedAuthService>();
            if (auth.isGuest || auth.user?.uid != updated.ownerId) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
                _tr(context, 'لا يمكنك تعديل هذه الخدمة', 'You cannot edit this service'),
              )));
              return false;
            }
            await _serviceService.updateService(updated);
            if (!mounted) return true;
            setState(() {
              _service = updated;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  _tr(context, 'تم تحديث الخدمة',
                      'Service updated successfully'),
                ),
              ),
            );
            return true;
          } catch (_) {
            if (!mounted) return false;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  _tr(context, 'تعذر تحديث الخدمة', 'Failed to update service'),
                ),
              ),
            );
            return false;
          }
        },
      ),
    );
  }

  Future<void> _deleteService() async {
    String? reason = await showDialog<String>(
      context: context,
      builder: (context) {
        String? selectedReason;
        return AlertDialog(
          title: Text(_tr(context, 'سبب الحذف', 'Reason for Deletion')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<String>(
                title: Text(_tr(context, 'تم البيع', 'Sold')),
                value: 'sold',
                groupValue: selectedReason,
                onChanged: (val) {
                  selectedReason = val;
                  Navigator.of(context).pop(val);
                },
              ),
              RadioListTile<String>(
                title: Text(_tr(context, 'بدون سبب', 'Other')),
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
              child: Text(_tr(context, 'إلغاء', 'Cancel')),
            ),
          ],
        );
      },
    );

    if (reason == null) return;

    try {
      await _serviceService.deleteService(
        service.id,
        ownerId: service.ownerId,
      );
      await ChatService().scheduleChatsDeletionForProduct(service.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(_tr(context, 'تم حذف الخدمة', 'Service deleted'))),
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text(_tr(context, 'تعذر حذف الخدمة', 'Failed to delete service')),
        ),
      );
    }
  }

  void _showShareOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).dividerColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                _tr(context, 'مشاركة الخدمة', 'Share Service'),
                style: AppTextStyles.titleMedium.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 20),
              ListTile(
                leading: const Icon(Icons.link),
                title: Text(_tr(context, 'نسخ الرابط', 'Copy Link')),
                onTap: () {
                  _copyServiceLink();
                  Navigator.pop(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.chat),
                title: Text(
                    _tr(context, 'مشاركة على WhatsApp', 'Share on WhatsApp')),
                onTap: () {
                  _shareOnWhatsAppService();
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _copyServiceLink() {
    final message =
        '🛠️ ${_tr(context, 'اطلع على هذه الخدمة في تطبيق LOQTA!', 'Check out this service on LOQTA!')}\n\n'
        '📋 ${_tr(context, 'العنوان', 'Title')}: ${service.title}\n'
        '📍 ${_tr(context, 'المدينة', 'City')}: ${service.city}\n'
        '💵 ${_tr(context, 'الراتب', 'Salary')}: ${service.salary}\n\n'
        '${_tr(context, 'حمّل تطبيق LOQTA مجاناً:', 'Download LOQTA app for free:')}\n'
        '▶ Android: https://play.google.com/store/apps/details?id=com.loqta.nba_markt';
    Clipboard.setData(ClipboardData(text: message));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(
              _tr(context, 'تم نسخ معلومات الخدمة', 'Service info copied'))),
    );
  }

  Future<void> _shareOnWhatsAppService() async {
    try {
      final message = Uri.encodeComponent(
        '🛠️ ${_tr(context, 'اطلع على هذه الخدمة في تطبيق LOQTA!', 'Check out this service on LOQTA!')}\n\n'
        '📋 ${_tr(context, 'العنوان', 'Title')}: ${service.title}\n'
        '📍 ${_tr(context, 'المدينة', 'City')}: ${service.city}\n'
        '💵 ${_tr(context, 'الراتب', 'Salary')}: ${service.salary}\n\n'
        '${_tr(context, 'حمّل تطبيق LOQTA مجاناً:', 'Download LOQTA app for free:')}\n'
        '▶ Android: https://play.google.com/store/apps/details?id=com.loqta.nba_markt',
      );

      final url = 'https://wa.me/?text=$message';
      if (await canLaunchUrl(Uri.parse(url))) {
        await launchUrl(Uri.parse(url));
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              _tr(context, 'تعذر مشاركة الخدمة', 'Failed to share service')),
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _service = widget.service;
    final currentUserId = context.read<EnhancedAuthService>().user?.uid;
    _isLiked = currentUserId != null
        ? service.likedBy.contains(currentUserId) || service.isLiked
        : service.isLiked;
    _likeCount =
        service.likeCount > 0 ? service.likeCount : service.likedBy.length;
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
      _likeCount = nextLiked
          ? _likeCount + 1
          : (_likeCount - 1).clamp(0, 1 << 30).toInt();
    });

    try {
      final postRef =
          FirebaseFirestore.instance.collection('services').doc(service.id);

      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(postRef);
        if (!snap.exists) throw Exception('Service not found');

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
        SnackBar(
          content:
              Text(_tr(context, 'تعذر حفظ الإعجاب', 'Failed to save like')),
        ),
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

  Future<void> _openImageViewer(List<String> imageSources, int initialIndex) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _ServiceFullscreenImageGallery(
          imageSources: imageSources,
          initialIndex: initialIndex,
        ),
      ),
    );
  }
}

class _ServiceFullscreenImageGallery extends StatefulWidget {
  final List<String> imageSources;
  final int initialIndex;

  const _ServiceFullscreenImageGallery({
    required this.imageSources,
    required this.initialIndex,
  });

  @override
  State<_ServiceFullscreenImageGallery> createState() =>
      _ServiceFullscreenImageGalleryState();
}

class _ServiceFullscreenImageGalleryState
    extends State<_ServiceFullscreenImageGallery> {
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
          final isNetwork = source.startsWith('http');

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
