import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/whatsapp_number.dart';

class SavedWhatsAppContact {
  final WhatsAppNumber number;
  final bool localOnly;
  const SavedWhatsAppContact(this.number, {this.localOnly = false});
}

/// The legacy users document can be read by other authenticated users.
/// Store explicitly consented contacts separately, never in the public profile.
class WhatsAppContactStore {
  final String uid;
  WhatsAppContactStore(this.uid);
  String get _key => 'loqta_private_whatsapp_$uid';
  void _checkUser() {
    final current = FirebaseAuth.instance.currentUser;
    if (current == null || current.uid != uid || current.isAnonymous) {
      throw StateError('Sign in before saving a WhatsApp contact.');
    }
  }

  DocumentReference<Map<String, dynamic>> get _doc =>
      FirebaseFirestore.instance.collection('users').doc(uid)
          .collection('private_settings').doc('whatsapp');

  Future<SavedWhatsAppContact?> load() async {
    _checkUser();
    final prefs = await SharedPreferences.getInstance();
    final pending = prefs.getString('${_key}_pending');
    if (pending == 'removed') return null;
    final local = WhatsAppNumber.parse(prefs.getString(_key) ?? '',
        regionIso: prefs.getString('${_key}_region') ?? 'IQ');
    if (pending == 'save' && local != null) return SavedWhatsAppContact(local, localOnly: true);
    try {
      final snap = await _doc.get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 5));
      _checkUser();
      final data = snap.data();
      if (data != null) {
        final remote = WhatsAppNumber.parse(
            data['phoneE164'] as String? ?? '',
            regionIso: data['region'] as String? ?? 'IQ');
        if (remote != null) {
          await prefs.remove(_key);
          await prefs.remove('${_key}_region');
          await prefs.remove('${_key}_pending');
          return SavedWhatsAppContact(remote);
        }
      }
    } catch (_) {
      // No rule/connection yet. Do not query another user's record or public
      // profile, and never describe a device-only fallback as synchronized.
    }
    return local == null ? null : SavedWhatsAppContact(local, localOnly: true);
  }

  /// Call only after explicit user consent. Returns the actual storage scope.
  Future<SavedWhatsAppContact> save(WhatsAppNumber number) async {
    _checkUser();
    final prefs = await SharedPreferences.getInstance();
    try {
      await _doc.set({
        'phoneE164': number.e164,
        'region': number.region.iso,
        'updatedAt': FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 8));
      _checkUser();
      await prefs.remove(_key);
      await prefs.remove('${_key}_region');
      await prefs.remove('${_key}_pending');
      return SavedWhatsAppContact(number);
    } catch (_) {
      _checkUser();
      final a = await prefs.setString(_key, number.e164);
      final b = await prefs.setString('${_key}_region', number.region.iso);
      final c = await prefs.setString('${_key}_pending', 'save');
      if (!a || !b || !c) throw StateError('Could not save contact.');
      return SavedWhatsAppContact(number, localOnly: true);
    }
  }

  Future<bool> remove() async {
    _checkUser();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
    await prefs.remove('${_key}_region');
    await prefs.setString('${_key}_pending', 'removed');
    try {
      await _doc.delete().timeout(const Duration(seconds: 8));
      _checkUser();
      await prefs.remove('${_key}_pending');
      return true;
    } catch (_) {
      return false;
    }
  }
}
