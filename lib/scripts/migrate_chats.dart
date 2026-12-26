import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Migration script to update existing chat documents with new fields
/// Run this once to add participant_ids, unread_count, and product_id to old chats
Future<void> migrateChats() async {
  final firestore = FirebaseFirestore.instance;
  final chatsCollection = firestore.collection('chats');

  print('[MIGRATION] Starting chat migration...');

  try {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('Sign in before migrating chats.');
    final results = await Future.wait([
      chatsCollection.where('participant_ids', arrayContains: uid).get(),
      chatsCollection.where('participant_id_1', isEqualTo: uid).get(),
      chatsCollection.where('participant_id_2', isEqualTo: uid).get(),
    ]);
    final docs = {for (final r in results) for (final doc in r.docs) doc.id: doc}.values;
    print('[MIGRATION] Found ${docs.length} chats to migrate');

    int updatedCount = 0;
    int skippedCount = 0;

    for (var doc in docs) {
      final data = doc.data();
      final updates = <String, dynamic>{};

      // Extract participant IDs from document ID or existing fields
      final chatId = doc.id;
      final participant1 = data['participant_id_1'];
      final participant2 = data['participant_id_2'];

      // Add participant_ids array if missing
      if (data['participant_ids'] == null &&
          participant1 != null &&
          participant2 != null) {
        updates['participant_ids'] = [participant1, participant2];
        print('[MIGRATION] Adding participant_ids to chat: $chatId');
      }

      // Add unread_count map if missing
      if (data['unread_count'] == null &&
          participant1 != null &&
          participant2 != null) {
        updates['unread_count'] = {
          participant1: 0,
          participant2: 0,
        };
        print('[MIGRATION] Adding unread_count to chat: $chatId');
      }

      // Try to extract product_id from chat ID if missing
      // Chat ID format: userId1_userId2_productId
      if (data['product_id'] == null) {
        final parts = chatId.split('_');
        if (parts.length > 2) {
          // Assume the last part after the two user IDs is the product ID
          // We need to be smart about this - if it's a long string, it's likely a product ID
          final potentialProductId = parts.sublist(2).join('_');
          if (potentialProductId.length > 10) {
            // Product IDs are typically long
            updates['product_id'] = potentialProductId;
            print(
                '[MIGRATION] Extracted product_id from chat ID: $potentialProductId');
          }
        }
      }

      // Apply updates if any
      if (updates.isNotEmpty) {
        await doc.reference.update(updates);
        updatedCount++;
        print('[MIGRATION] ✓ Updated chat: $chatId');
      } else {
        skippedCount++;
      }
    }

    print('[MIGRATION] ✅ Migration complete!');
    print('[MIGRATION] Updated: $updatedCount chats');
    print('[MIGRATION] Skipped: $skippedCount chats (already up to date)');
  } catch (e) {
    print('[MIGRATION] ❌ Error during migration: $e');
    rethrow;
  }
}
