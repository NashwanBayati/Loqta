import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'dart:io';

import '../../../../core/models/service.dart';
import '../../../../core/constants/iraq_governorates.dart';
import '../../../../core/services/listing_links.dart';
import '../../../../core/widgets/listing_share_sheet.dart';
import '../../../../core/providers/firebase_provider.dart';
import '../../../../core/services/post_engagement_service.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/services/service_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../home/presentation/widgets/discover_post_card.dart';
import '../../../chat/services/chat_service.dart';
import '../../../chat/presentation/pages/chat_detail_page.dart';
import '../../../services/presentation/pages/services_page.dart';
import '../../../services/presentation/pages/service_details_page.dart';

class MyServicesPage extends StatefulWidget {
  const MyServicesPage({Key? key}) : super(key: key);

  @override
  State<MyServicesPage> createState() => _MyServicesPageState();
}

class _MyServicesPageState extends State<MyServicesPage> {
  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';
  String _tr(String ar, String en) => _isArabic ? ar : en;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final firebaseProvider = context.read<FirebaseProvider>();
    final userId = firebaseProvider.user?.uid;

    if (userId == null) {
      return Center(
        child: Text(l10n.loginRequired),
      );
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('services')
          .where('ownerId', isEqualTo: userId)
          .snapshots(includeMetadataChanges: true),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Text('Error: ${snapshot.error}'),
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.handyman_outlined,
                  size: 64,
                  color: Theme.of(context).colorScheme.outline,
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.myServices,
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _tr('لم تقم بنشر أي خدمات بعد',
                      'You have not posted any services yet'),
                  style: AppTextStyles.bodySmall.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ServicesPage(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.add_business_outlined),
                  label: Text(_tr('إضافة خدمة', 'Add Service')),
                ),
              ],
            ),
          );
        }

        final services = snapshot.data!.docs
            .map((doc) => Service.fromJson({...doc.data(), 'id': doc.id}))
            .toList();

        return GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.72,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: services.length,
          itemBuilder: (context, index) {
            final service = services[index];
            service.isFavorite = service.savedBy.contains(userId);
            service.isLiked = service.likedBy.contains(userId);
            return GestureDetector(
              onLongPress: () => _showServiceQuickActions(service),
              child: DiscoverPostCard(
                service: service,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ServiceDetailsPage(
                        service: service,
                        showOwnerManagement: true,
                      ),
                    ),
                  );
                },
                onLikeTap: (desired) => _setEngagement(service.id, desired, true),
                        onFavoriteTap: (desired) => _setEngagement(service.id, desired, false),
              ),
            );
          },
        );
      },
    );
  }

  Future<bool> _setEngagement(String id, bool desired, bool like) async {
    final auth = context.read<EnhancedAuthService>();
    final uid = auth.user?.uid;
    if (uid == null || auth.isGuest || auth.user?.isAnonymous == true) return false;
    try {
      final engagement = PostEngagementService();
      final result = like
          ? await engagement.setLiked(EngagementListingKind.service, id, desired)
          : await engagement.setSaved(EngagementListingKind.service, id, desired);
      if (!mounted || context.read<EnhancedAuthService>().user?.uid != uid) return false;

      return (like ? result.liked : result.saved) == desired;
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        like ? _tr('تعذر حفظ الإعجاب', 'Failed to save like')
             : _tr('تعذر حفظ المفضلة', 'Failed to save favorite'))));
      return false;
    }
  }

  void _showServiceQuickActions(Service service) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.remove_red_eye_outlined),
              title: Text(_tr('عرض التفاصيل', 'View details')),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  this.context,
                  MaterialPageRoute(
                    builder: (context) => ServiceDetailsPage(
                      service: service,
                      showOwnerManagement: true,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: Text(_tr('مشاركة الإعلان', 'Share listing')),
              onTap: () {
                Navigator.pop(context);
                ListingShareSheet.show(
                  this.context,
                  link: ListingLink.fromCollection('services', service.id),
                  title: service.title,
                  price: serviceSharePrice(service.salary, arabic: _isArabic),
                  city: localizedIraqCity(service.city, arabic: _isArabic),
                );
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: Text(
                _tr('حذف الخدمة', 'Delete service'),
                style: const TextStyle(color: Colors.red),
              ),
              onTap: () {
                Navigator.pop(context);
                _showDeleteConfirmDialog(service);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteConfirmDialog(Service service) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_tr('حذف الخدمة', 'Delete service')),
        content: Text(_tr(
          'هل أنت متأكد من رغبتك في حذف هذه الخدمة؟ لا يمكن التراجع عن هذا الإجراء.',
          'Are you sure you want to delete this service? This action cannot be undone.',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_tr('إلغاء', 'Cancel')),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await _deleteService(service);
            },
            child: Text(
              _tr('حذف', 'Delete'),
              style: const TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteService(Service service) async {
    final l10n = AppLocalizations.of(context)!;
    final serviceService = ServiceService();

    try {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_tr('جاري الحذف...', 'Deleting...'))),
      );

      await serviceService.deleteService(
        service.id,
        ownerId: service.ownerId,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                _tr('تم حذف الخدمة بنجاح', 'Service deleted successfully')),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      print('Error deleting service: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_tr('خطأ في حذف الخدمة', 'Error deleting service')),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showServiceContactDialog(Service service) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height,
        child: Column(
          children: [
            // App Bar
            AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            // Images
            if (service.images.isNotEmpty)
              SizedBox(
                height: 250,
                child: PageView.builder(
                  itemCount: service.images.length,
                  itemBuilder: (context, index) {
                    final imagePath = service.images[index];
                    return imagePath.startsWith('http')
                        ? Image.network(
                            imagePath,
                            fit: BoxFit.cover,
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
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                color: Colors.grey[300],
                                child: const Icon(Icons.image_not_supported,
                                    size: 64),
                              );
                            },
                          );
                  },
                ),
              ),
            // Details
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title
                    Text(
                      service.title,
                      style: AppTextStyles.titleLarge.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Description
                    Text(
                      service.description,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: Colors.grey[700],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 16),
                    // Personal Info
                    _buildInfoRow(
                        Icons.person, _tr('الاسم:', 'Name:'), service.name),
                    const SizedBox(height: 8),
                    _buildInfoRow(Icons.location_on, _tr('المدينة:', 'City:'),
                        service.city),
                    const SizedBox(height: 8),
                    _buildInfoRow(Icons.cake, _tr('العمر:', 'Age:'),
                        '${service.age} ${_tr("سنة", "years")}'),
                    const SizedBox(height: 8),
                    _buildInfoRow(
                        Icons.work_history,
                        _tr('الخبرة:', 'Experience:'),
                        '${service.experienceYears} ${_tr("سنة", "years")}'),
                    const SizedBox(height: 8),
                    _buildInfoRow(Icons.phone, _tr('الاتصال:', 'Contact:'),
                        service.contact),
                    const SizedBox(height: 8),
                    _buildInfoRow(Icons.attach_money, _tr('الراتب:', 'Salary:'),
                        service.salary),
                    const SizedBox(height: 16),
                    // Additional Info
                    if (service.hasTeam || service.hasCar) ...[
                      Text(
                        _tr('معلومات إضافية:', 'Additional Info:'),
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (service.hasTeam)
                        Row(
                          children: [
                            const Icon(Icons.group,
                                size: 20, color: Colors.blue),
                            const SizedBox(width: 8),
                            Text(_tr('لديه فريق عمل', 'Has team')),
                          ],
                        ),
                      if (service.hasCar)
                        Row(
                          children: [
                            const Icon(Icons.directions_car,
                                size: 20, color: Colors.green),
                            const SizedBox(width: 8),
                            Text(_tr('لديه سيارة', 'Has car')),
                          ],
                        ),
                      const SizedBox(height: 16),
                    ],
                  ],
                ),
              ),
            ),
            // Action Button
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.chat),
                    label: Text(_tr('بدء محادثة', 'Start Chat')),
                    onPressed: () {
                      Navigator.pop(context);
                      _startChatWithService(context, service);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 8),
        Text(
          label,
          style: AppTextStyles.bodyMedium.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: AppTextStyles.bodyMedium,
          ),
        ),
      ],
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

      if (mounted) {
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
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error starting chat: $e')),
        );
      }
    }
  }
}
