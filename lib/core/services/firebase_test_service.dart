import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

class FirebaseTestService {
  static final DatabaseReference _database = FirebaseDatabase.instance.ref();

  // Clean up test data
  static Future<void> cleanupTestData() async {
    try {
      await _database.child('test').remove();
      debugPrint('Test data cleaned up');
    } catch (e) {
      debugPrint('Failed to cleanup test data: $e');
    }
  }

  // Test Firebase connection
  static Future<bool> testConnection() async {
    try {
      // Try to read from the database
      await _database.child('test').get();
      debugPrint('Firebase connection test successful');
      return true;
    } catch (e) {
      debugPrint('Firebase connection test failed: $e');
      return false;
    }
  }

  // Test reading from Firebase
  static Future<Map<String, dynamic>?> testRead() async {
    try {
      final snapshot = await _database.child('test').child('connection').get();
      if (snapshot.exists) {
        final data = Map<String, dynamic>.from(snapshot.value as Map);
        debugPrint('Firebase read test successful: $data');
        return data;
      }
      return null;
    } catch (e) {
      debugPrint('Firebase read test failed: $e');
      return null;
    }
  }

  // Test writing to Firebase
  static Future<bool> testWrite() async {
    try {
      await _database.child('test').child('connection').set({
        'timestamp': DateTime.now().millisecondsSinceEpoch,
        'message': 'Hello from Flutter app!',
      });
      debugPrint('Firebase write test successful');
      return true;
    } catch (e) {
      debugPrint('Firebase write test failed: $e');
      return false;
    }
  }
}
