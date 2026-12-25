import 'package:cloud_firestore/cloud_firestore.dart';

class AdminAd {
  final String id;
  final String imageUrl;
  final String title;
  final String subtitle;
  final String contactPhone;
  final String chatUserId;
  final String chatUserName;
  final String chatUserAvatar;
  final String detailText;
  final bool active;
  final int order;
  final DateTime createdAt;
  final DateTime? expiresAt;

  const AdminAd({
    required this.id,
    required this.imageUrl,
    required this.title,
    this.subtitle = '',
    this.contactPhone = '',
    this.chatUserId = '',
    this.chatUserName = '',
    this.chatUserAvatar = '',
    this.detailText = '',
    this.active = true,
    this.order = 0,
    required this.createdAt,
    this.expiresAt,
  });

  bool get isExpired =>
      expiresAt != null && expiresAt!.isBefore(DateTime.now());

  factory AdminAd.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return AdminAd(
      id: doc.id,
      imageUrl: data['imageUrl'] as String? ?? '',
      title: data['title'] as String? ?? '',
      subtitle: data['subtitle'] as String? ?? '',
      contactPhone: data['contactPhone'] as String? ?? '',
      chatUserId: data['chatUserId'] as String? ?? '',
      chatUserName: data['chatUserName'] as String? ?? '',
      chatUserAvatar: data['chatUserAvatar'] as String? ?? '',
      detailText: data['detailText'] as String? ?? '',
      active: data['active'] as bool? ?? true,
      order: data['order'] as int? ?? 0,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      expiresAt: (data['expiresAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
        'imageUrl': imageUrl,
        'title': title,
        'subtitle': subtitle,
        'contactPhone': contactPhone,
        'chatUserId': chatUserId,
        'chatUserName': chatUserName,
        'chatUserAvatar': chatUserAvatar,
        'detailText': detailText,
        'active': active,
        'order': order,
        'createdAt': Timestamp.fromDate(createdAt),
        if (expiresAt != null) 'expiresAt': Timestamp.fromDate(expiresAt!),
      };
}
