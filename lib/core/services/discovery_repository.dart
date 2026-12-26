import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/discovery_filter.dart';
import '../models/service_cv_data.dart';
import 'secure_interactions.dart';

class DiscoveryCursor {
  final Object? products, services;
  final bool productsDone, servicesDone;
  const DiscoveryCursor({this.products, this.services, this.productsDone = false, this.servicesDone = false});
  bool get hasMore => !productsDone || !servicesDone;
}
class DiscoveryBatch {
  final List<DiscoveryListing> records;
  final DiscoveryCursor next;
  const DiscoveryBatch(this.records, this.next);
}
class DiscoveryNotification {
  final String id, message;
  final DateTime? date;
  final bool isRead;
  const DiscoveryNotification({required this.id, required this.message, this.date, required this.isRead});
}

abstract class DiscoverySource {
  Future<DiscoveryBatch> page(DiscoveryFilter filters, DiscoveryCursor cursor, {String? memberId});
  Future<List<DiscoveryListing>> searchTitles(DiscoveryFilter filters, {String? memberId});
  Future<void> setSaved(DiscoveryListing listing, bool active);
  Future<void> recordView(DiscoveryListing listing);
  Future<DiscoveryListing?> getListing(DiscoveryListing listing, {String? memberId});
  Future<List<DiscoveryNotification>> notifications(String memberId);
  Future<void> markRead(String memberId, String id);
}

class _CollectionPage {
  final List<DiscoveryListing> records;
  final Object? cursor;
  final bool done;
  const _CollectionPage(this.records, this.cursor, this.done);
}

class FirebaseDiscoverySource implements DiscoverySource {
  FirebaseDiscoverySource({FirebaseFirestore? firestore}) : _db = firestore ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;
  static const pageSize = 24;
  static const directSearchSize = 20;

  String _collection(DiscoveryKind kind) => kind == DiscoveryKind.products ? 'products' : 'services';
  Future<_CollectionPage> _page(DiscoveryKind kind, DiscoveryFilter filters, Object? cursor, bool done, String? memberId) async {
    if (done || (filters.kind != DiscoveryKind.all && filters.kind != kind) ||
        (filters.category.isNotEmpty && ((kind == DiscoveryKind.services && !serviceCategories.containsKey(filters.category)) ||
          (kind == DiscoveryKind.products && !discoveryProductCategories.containsKey(filters.category))))) return const _CollectionPage([], null, true);
    Query<Map<String,dynamic>> query = _db.collection(_collection(kind));
    // One existing indexed field per query. Remaining filters are composed
    // against bounded loaded pages, so no composite-index migration required.
    final cities = governorateQueryValues(filters.governorate);
    if (cities.isNotEmpty) {
      query = query.where('city', whereIn: cities).orderBy(FieldPath.documentId);
    } else if (filters.category.isNotEmpty) {
      query = query.where(kind == DiscoveryKind.products ? 'category' : 'categoryId', isEqualTo: filters.category).orderBy(FieldPath.documentId);
    } else if (kind == DiscoveryKind.products && filters.currency.isNotEmpty) {
      query = query.where('currency', whereIn: [filters.currency, filters.currency.toLowerCase()]).orderBy(FieldPath.documentId);
    } else if (filters.includeUndated) {
      query = query.orderBy(FieldPath.documentId);
    } else {
      query = query.orderBy(kind == DiscoveryKind.products ? 'createdAt' : 'postedAt', descending: true);
    }
    if (cursor != null) query = query.startAfterDocument(cursor as DocumentSnapshot<Map<String,dynamic>>);
    final snapshot = await query.limit(pageSize + 1).get(const GetOptions(source: Source.server));
    final documents = snapshot.docs.take(pageSize).toList();
    return _CollectionPage(documents.map((doc) => DiscoveryListing.decode(kind, doc.id, doc.data(), memberId: memberId))
      .whereType<DiscoveryListing>().toList(), documents.isEmpty ? cursor : documents.last, snapshot.docs.length <= pageSize);
  }
  @override
  Future<DiscoveryBatch> page(DiscoveryFilter filters, DiscoveryCursor cursor, {String? memberId}) async {
    final pages = await Future.wait([
      _page(DiscoveryKind.products, filters, cursor.products, cursor.productsDone, memberId),
      _page(DiscoveryKind.services, filters, cursor.services, cursor.servicesDone, memberId),
    ]);
    return DiscoveryBatch(mergeDiscoveryListings(pages[0].records, pages[1].records), DiscoveryCursor(
      products: pages[0].cursor, services: pages[1].cursor, productsDone: pages[0].done, servicesDone: pages[1].done));
  }

  String? _upperBound(String value) {
    final points = value.runes.toList();
    for (var i = points.length - 1; i >= 0; i--) {
      if (points[i] >= 0x10ffff) continue;
      final next = points[i] == 0xd7ff ? 0xe000 : points[i] + 1;
      return String.fromCharCodes([...points.take(i), next]);
    }
    return null;
  }
  Future<List<DiscoveryListing>> _search(DiscoveryKind kind, DiscoveryFilter filter, String? memberId) async {
    if (filter.kind != DiscoveryKind.all && filter.kind != kind || (filter.category.isNotEmpty && ((kind == DiscoveryKind.services && !serviceCategories.containsKey(filter.category)) ||
        (kind == DiscoveryKind.products && !discoveryProductCategories.containsKey(filter.category))))) return const [];
    final text = filter.query.trim();
    if (text.isEmpty || text.length > 120) return const [];
    final field = kind == DiscoveryKind.products ? 'name' : 'title';
    final upper = _upperBound(text);
    Query<Map<String,dynamic>> query = _db.collection(_collection(kind)).where(field, isGreaterThanOrEqualTo: text);
    if (upper != null) query = query.where(field, isLessThan: upper);
    final snapshot = await query.orderBy(field).limit(directSearchSize).get(const GetOptions(source: Source.server));
    return snapshot.docs.map((doc) => DiscoveryListing.decode(kind, doc.id, doc.data(), memberId: memberId)).whereType<DiscoveryListing>().toList();
  }
  @override
  Future<List<DiscoveryListing>> searchTitles(DiscoveryFilter filters, {String? memberId}) async {
    final results = await Future.wait([_search(DiscoveryKind.products, filters, memberId), _search(DiscoveryKind.services, filters, memberId)]);
    return mergeDiscoveryListings(results[0], results[1]);
  }
  @override
  Future<void> setSaved(DiscoveryListing listing, bool active) async {
    final result = await SecureInteractions.listing(listing.collection, listing.id, 'save', active: active);
    if (result['ok'] != true) throw StateError('Save was not acknowledged');
  }
  @override
  Future<void> recordView(DiscoveryListing listing) async { await SecureInteractions.listing(listing.collection, listing.id, 'view'); }
  @override
  Future<DiscoveryListing?> getListing(DiscoveryListing listing, {String? memberId}) async {
    final doc = await _db.collection(listing.collection).doc(listing.id).get(const GetOptions(source: Source.server));
    final data = doc.data();
    return data == null ? null : DiscoveryListing.decode(listing.kind, doc.id, data, memberId: memberId);
  }
  @override
  Future<List<DiscoveryNotification>> notifications(String memberId) async {
    final snapshot = await _db.collection('users').doc(memberId).collection('notifications')
      .orderBy('createdAt', descending: true).limit(25).get(const GetOptions(source: Source.server));
    return snapshot.docs.map((doc) {
      final data = doc.data(); final date = data['createdAt'];
      return DiscoveryNotification(id: doc.id, message: data['message'] is String ? data['message'] as String : '',
        date: date is Timestamp ? date.toDate() : date is String ? DateTime.tryParse(date) : null, isRead: data['isRead'] == true);
    }).toList();
  }
  @override
  Future<void> markRead(String memberId, String id) => _db.collection('users').doc(memberId).collection('notifications').doc(id).update({'isRead': true});
}
