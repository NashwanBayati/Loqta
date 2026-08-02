import 'package:cloud_firestore/cloud_firestore.dart';

enum CoinTransactionType { reward, purchase, spend }

class CoinTransaction {
  final String transactionId;
  final String userId;
  final CoinTransactionType type;
  final int amount;
  final String reason;
  final String? postId;
  final DateTime createdAt;

  CoinTransaction({
    required this.transactionId,
    required this.userId,
    required this.type,
    required this.amount,
    required this.reason,
    this.postId,
    required this.createdAt,
  });

  Map<String, dynamic> toFirestore() => {
        'transactionId': transactionId,
        'userId': userId,
        'type': type.name,
        'amount': amount,
        'reason': reason,
        'postId': postId,
        'createdAt': Timestamp.fromDate(createdAt),
      };

  factory CoinTransaction.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return CoinTransaction(
      transactionId: data['transactionId'] ?? doc.id,
      userId: data['userId'] ?? '',
      type: CoinTransactionType.values.firstWhere(
        (e) => e.name == data['type'],
        orElse: () => CoinTransactionType.reward,
      ),
      amount: (data['amount'] as num?)?.toInt() ?? 0,
      reason: data['reason'] ?? '',
      postId: data['postId'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
