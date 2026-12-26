import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A user-selected point. The governorate is only a display label; never
/// replace the actual point with an administrative centre.
class SavedLocation {
  final String governorate;
  final double latitude;
  final double longitude;

  const SavedLocation({
    required this.governorate,
    required this.latitude,
    required this.longitude,
  });

  bool get isValid =>
      governorate.trim().isNotEmpty &&
      governorate.length <= 100 &&
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;

  Map<String, Object> toJson() => {
        'governorate': governorate,
        'latitude': latitude,
        'longitude': longitude,
      };

  static SavedLocation? fromJson(Object? value) {
    if (value is! Map ||
        value['governorate'] is! String ||
        value['latitude'] is! num ||
        value['longitude'] is! num) {
      return null;
    }
    final location = SavedLocation(
      governorate: value['governorate'] as String,
      latitude: (value['latitude'] as num).toDouble(),
      longitude: (value['longitude'] as num).toDouble(),
    );
    return location.isValid ? location : null;
  }

  /// Parse coordinates copied from a map; no network request/short-link lookup.
  /// Require two numbers and do not silently use city centroids.
  static (double, double)? parseCoordinates(String text) {
    var raw = text.trim();
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';
    for (var i = 0; i < 10; i++) {
      raw = raw.replaceAll(arabic[i], '$i').replaceAll(persian[i], '$i');
    }
    raw = raw.replaceAll('،', ',').replaceAll('٫', '.').replaceAll('−', '-');
    String? candidate = raw;
    if (raw.startsWith('https://') || raw.startsWith('http://')) {
      final uri = Uri.tryParse(raw);
      if (uri == null) return null;
      final dataPin = RegExp(r'!3d(-?\d+(?:\.\d+)?)!4d(-?\d+(?:\.\d+)?)')
          .firstMatch(raw);
      final mapPin = RegExp(r'@(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)')
          .firstMatch(raw);
      candidate = dataPin != null
          ? '${dataPin.group(1)},${dataPin.group(2)}'
          : uri.queryParameters['query'] ??
              uri.queryParameters['q'] ??
              uri.queryParameters['ll'] ??
              (mapPin != null ? '${mapPin.group(1)},${mapPin.group(2)}' : null);
    }
    if (candidate == null) return null;
    final match = RegExp(r'^\s*(-?\d+(?:\.\d+)?)\s*[, ]\s*(-?\d+(?:\.\d+)?)\s*$')
        .firstMatch(candidate);
    if (match == null) return null;
    final latitude = double.tryParse(match.group(1)!);
    final longitude = double.tryParse(match.group(2)!);
    if (latitude == null ||
        longitude == null ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) return null;
    return (latitude, longitude);
  }
}

class SavedLocations {
  final SavedLocation? home;
  final SavedLocation? work;
  final bool localOnly;

  const SavedLocations({this.home, this.work, this.localOnly = false});

  SavedLocation? forSlot(int slot) => slot == 1 ? home : work;

  static SavedLocations fromJson(Map<String, dynamic> data,
          {bool localOnly = false}) =>
      SavedLocations(
        home: SavedLocation.fromJson(data['home']),
        work: SavedLocation.fromJson(data['work']),
        localOnly: localOnly,
      );
}

/// Saved positions are not placed in the public-readable legacy users record.
/// A per-account fallback is used if a private Firestore rule cannot yet be
/// reached, and must be clearly disclosed by callers. We never migrate legacy
/// public coordinates silently or use them as a newly confirmed private pin.
class SavedLocationStore {
  final String uid;

  SavedLocationStore(this.uid);

  String get _key => 'loqta_private_locations_$uid';
  String get _pending => '${_key}_pending';

  void _checkUser() {
    final current = FirebaseAuth.instance.currentUser;
    if (current == null || current.uid != uid || current.isAnonymous) {
      throw StateError('Sign in before saving a location.');
    }
  }

  DocumentReference<Map<String, dynamic>> get _doc =>
      FirebaseFirestore.instance.collection('users').doc(uid)
          .collection('private_settings').doc('locations');

  Map<String, dynamic> _read(SharedPreferences prefs, String key) {
    try {
      final value = jsonDecode(prefs.getString(key) ?? '{}');
      if (value is Map<String, dynamic>) return value;
    } catch (_) {}
    return {};
  }

  Future<SavedLocations> load() async {
    _checkUser();
    final prefs = await SharedPreferences.getInstance();
    final pending = _read(prefs, _pending);
    var cached = _read(prefs, _key);
    var local = true;
    try {
      final snap = await _doc.get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 5));
      _checkUser();
      final data = snap.data() ?? {};
      final locations = SavedLocations.fromJson(data);
      cached = {
        'home': locations.home?.toJson(),
        'work': locations.work?.toJson(),
      };
      await prefs.setString(_key, jsonEncode(cached));
      local = false;
    } catch (_) {
      // The confirmed per-account local cache is still usable. No public
      // profile read or write and no automatic synchronization is attempted.
      _checkUser();
    }
    return SavedLocations.fromJson({...cached, ...pending},
        localOnly: local || pending.isNotEmpty);
  }

  /// Sets or clears exactly one point, preserving the other slot across devices.
  /// A local pending value/tombstone takes precedence on this device until the
  /// user explicitly saves or clears that point again while sync is available.
  Future<SavedLocations> savePoint(int slot, SavedLocation? location) async {
    _checkUser();
    if (slot != 1 && slot != 2) throw ArgumentError.value(slot, 'slot');
    if (location != null && !location.isValid) {
      throw ArgumentError('Invalid coordinates.');
    }
    final field = slot == 1 ? 'home' : 'work';
    final value = location?.toJson();
    final prefs = await SharedPreferences.getInstance();
    final pending = _read(prefs, _pending);
    var cached = _read(prefs, _key);
    try {
      cached = await FirebaseFirestore.instance.runTransaction<Map<String, dynamic>>((transaction) async {
        final snap = await transaction.get(_doc);
        _checkUser();
        final existing = SavedLocations.fromJson(snap.data() ?? {});
        final data = <String, dynamic>{
          'home': existing.home?.toJson(),
          'work': existing.work?.toJson(),
          field: value,
        };
        transaction.set(_doc, {...data, 'updatedAt': FieldValue.serverTimestamp()});
        return data;
      }).timeout(const Duration(seconds: 8));
      _checkUser();
      pending.remove(field);
      await prefs.setString(_key, jsonEncode(cached));
      await prefs.setString(_pending, jsonEncode(pending));
      return SavedLocations.fromJson({...cached, ...pending},
          localOnly: pending.isNotEmpty);
    } catch (_) {
      _checkUser();
      // Keep exactly this confirmed selection on the device; even a clear
      // uses a tombstone so a previous remote location cannot reappear here.
      pending[field] = value;
      if (!await prefs.setString(_pending, jsonEncode(pending))) {
        throw StateError('Could not save this location.');
      }
      return SavedLocations.fromJson({...cached, ...pending}, localOnly: true);
    }
  }
}
