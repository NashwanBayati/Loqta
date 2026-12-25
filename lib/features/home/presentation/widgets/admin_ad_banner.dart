import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/admin_ad.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../chat/presentation/pages/chat_detail_page.dart';
import '../../../chat/services/chat_service.dart';

class AdminAdBanner extends StatefulWidget {
  final VoidCallback? onCycleCompleted;

  const AdminAdBanner({super.key, this.onCycleCompleted});

  @override
  State<AdminAdBanner> createState() => _AdminAdBannerState();
}

class _AdminAdBannerState extends State<AdminAdBanner> {
  final PageController _pageController = PageController();
  Timer? _timer;
  Timer? _cycleTimer;
  int _currentPage = 0;
  List<AdminAd> _ads = [];
  int _cycleTimerCount = 0;

  @override
  void dispose() {
    _timer?.cancel();
    _cycleTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _startTimer(int count) {
    _timer?.cancel();
    if (count <= 1) return;
    _timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!mounted) return;
      final next = (_currentPage + 1) % count;
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    });
  }

  void _scheduleCycleCompletion(int count) {
    _cycleTimer?.cancel();
    _cycleTimerCount = count;
    if (count <= 0) return;

    _cycleTimer = Timer(Duration(seconds: count * 10), () {
      if (!mounted) return;
      if (_cycleTimerCount != count) return;
      widget.onCycleCompleted?.call();
    });
  }

  Future<void> _openChatForAd(AdminAd ad) async {
    final targetUserId = ad.chatUserId.trim();
    if (targetUserId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لا يوجد مستخدم محدد للدردشة')),
      );
      return;
    }

    final auth = context.read<EnhancedAuthService>();
    final currentUser = auth.user;
    final appUser = auth.appUser;

    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى تسجيل الدخول أولاً')),
      );
      return;
    }

    try {
      String targetName = ad.chatUserName;
      String? targetAvatar =
          ad.chatUserAvatar.isNotEmpty ? ad.chatUserAvatar : null;

      final targetDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(targetUserId)
          .get();
      if (targetDoc.exists) {
        final data = targetDoc.data() ?? <String, dynamic>{};
        targetName = (data['name'] ?? targetName).toString();
        targetAvatar = (data['profileImageUrl'] ?? targetAvatar)?.toString();
      }
      if (targetName.trim().isEmpty) {
        targetName = 'Support';
      }

      final currentName =
          (appUser?.name ?? currentUser.displayName ?? 'User').trim();
      final currentAvatar = appUser?.profileImageUrl ?? currentUser.photoURL;

      final chatId = await ChatService().getOrCreateChat(
        userId1: currentUser.uid,
        userName1: currentName.isEmpty ? 'User' : currentName,
        userAvatar1: currentAvatar,
        userId2: targetUserId,
        userName2: targetName,
        userAvatar2: targetAvatar,
        productId: 'admin_ad_${ad.id}',
        productTitle: ad.title,
        productImageUrl: ad.imageUrl,
      );

      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatDetailPage(
            chatId: chatId,
            otherUserId: targetUserId,
            otherUserName: targetName,
            otherUserAvatar: targetAvatar,
            currentUserId: currentUser.uid,
            currentUserName: currentName.isEmpty ? 'User' : currentName,
            currentUserAvatar: currentAvatar,
            productId: 'admin_ad_${ad.id}',
            productTitle: ad.title,
            productImageUrl: ad.imageUrl,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر فتح المحادثة: $e')),
      );
    }
  }

  void _showDetail(BuildContext context, AdminAd ad) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (_, controller) => SingleChildScrollView(
          controller: controller,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (ad.imageUrl.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    ad.imageUrl,
                    width: double.infinity,
                    height: 200,
                    fit: BoxFit.cover,
                  ),
                ),
              const SizedBox(height: 16),
              Text(ad.title, style: AppTextStyles.titleLarge),
              if (ad.subtitle.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(ad.subtitle, style: AppTextStyles.bodyMedium),
              ],
              if (ad.detailText.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(ad.detailText, style: AppTextStyles.bodyMedium),
              ],
              const SizedBox(height: 24),
              if (ad.chatUserId.isNotEmpty)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _openChatForAd(ad),
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: const Text('تواصل معنا'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('admin_ads')
          .orderBy('order')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const SizedBox.shrink();
        if (!snapshot.hasData) return const SizedBox.shrink();

        final ads = snapshot.data!.docs
            .map((d) => AdminAd.fromFirestore(d))
            .where((ad) => ad.active && !ad.isExpired)
            .toList();

        if (ads.isEmpty) return const SizedBox.shrink();

        // Restart timer only when ad count changes
        if (ads.length != _ads.length) {
          _ads = ads;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _startTimer(ads.length);
            _scheduleCycleCompletion(ads.length);
          });
        } else {
          _ads = ads;
        }

        return Column(
          children: [
            SizedBox(
              height: 180,
              child: PageView.builder(
                controller: _pageController,
                itemCount: ads.length,
                onPageChanged: (i) => setState(() => _currentPage = i),
                itemBuilder: (context, index) {
                  final ad = ads[index];
                  return _AdSlide(
                    ad: ad,
                    onContact: () => _openChatForAd(ad),
                    onDetail: () => _showDetail(context, ad),
                  );
                },
              ),
            ),
            if (ads.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(ads.length, (i) {
                    final active = i == _currentPage;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: active ? 16 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(3),
                        color: active
                            ? Theme.of(context).colorScheme.primary
                            : Colors.grey[300],
                      ),
                    );
                  }),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AdSlide extends StatelessWidget {
  final AdminAd ad;
  final VoidCallback onContact;
  final VoidCallback onDetail;

  const _AdSlide({
    required this.ad,
    required this.onContact,
    required this.onDetail,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: ad.imageUrl.isNotEmpty
                ? Image.network(
                    ad.imageUrl,
                    width: double.infinity,
                    height: 180,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _placeholder(context),
                  )
                : _placeholder(context),
          ),
          // Gradient overlay at bottom
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(16),
              ),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withOpacity(0.75),
                    ],
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(12, 20, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (ad.title.isNotEmpty)
                      Text(
                        ad.title,
                        style: AppTextStyles.titleMedium.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    if (ad.subtitle.isNotEmpty)
                      Text(
                        ad.subtitle,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: Colors.white70,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        if (ad.chatUserId.isNotEmpty)
                          _ActionButton(
                            label: 'تواصل معنا',
                            icon: Icons.chat_bubble_outline,
                            onTap: onContact,
                            filled: true,
                          ),
                        const SizedBox(width: 8),
                        _ActionButton(
                          label: 'التفاصيل',
                          icon: Icons.info_outline,
                          onTap: onDetail,
                          filled: false,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          // "Werbung" badge
          Positioned(
            top: 8,
            left: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'إعلان',
                style: TextStyle(color: Colors.white, fontSize: 10),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _placeholder(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 180,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Icon(Icons.image_outlined, size: 48, color: Colors.grey),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool filled;

  const _ActionButton({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.filled,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: filled ? primary : Colors.transparent,
          border: Border.all(color: Colors.white70),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: Colors.white),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
