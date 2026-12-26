import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/discovery_filter.dart';
import '../models/service_cv_data.dart';
import 'catalog_service.dart';
import 'secure_interactions.dart';

class DiscoveryCursor {
  final Object? products, services;
  final bool productsDone, servicesDone;
  const DiscoveryCursor({
    this.products,
    this.services,
    this.productsDone = false,
    this.servicesDone = false,
  });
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
  const DiscoveryNotification({
    required this.id,
    required this.message,
    this.date,
    required this.isRead,
  });
}

abstract class DiscoverySource {
  Future<DiscoveryBatch> page(
    DiscoveryFilter filters,
    DiscoveryCursor cursor, {
    String? memberId,
  });
  Future<void> setSaved(
    DiscoveryListing listing,
    bool active, {
    required String memberId,
  });
  Future<void> recordView(DiscoveryListing listing, {required String memberId});
  Future<DiscoveryListing?> getListing(
    DiscoveryListing listing, {
    String? memberId,
  });
  Future<List<DiscoveryNotification>> notifications(String memberId);
  Future<void> markRead(String memberId, String id);
}

const discoveryCatalogPageSize = 24;

/// The backend catalog only accepts indexed equality/geography and structured
/// product price queries. A text query affects loaded-page matching only. Each
/// supported spelling of a governorate is an exact query, never a fallback to
/// unfiltered data. Only one spelling's bounded page per collection is fetched
/// on each explicit load, so a filter cannot fan out into unbounded reads.
List<CatalogQuery> discoveryCatalogQueries(
  DiscoveryKind kind,
  DiscoveryFilter filters,
) {
  if (kind == DiscoveryKind.all ||
      (filters.kind != DiscoveryKind.all && filters.kind != kind))
    return const [];
  final product = kind == DiscoveryKind.products;
  final category = filters.category.isEmpty ? null : filters.category;
  if (category != null &&
      (product
          ? !discoveryProductCategories.containsKey(category)
          : !serviceCategories.containsKey(category)))
    return const [];
  if (!product && (filters.minPrice != null || filters.maxPrice != null))
    return const [];
  final cities = filters.governorate.isEmpty
      ? <String?>[null]
      : governorateQueryValues(filters.governorate);
  return [
    for (final city in cities)
      CatalogQuery(
        collection: product ? 'products' : 'services',
        city: city,
        category: category,
        currency: product && filters.currency.isNotEmpty
            ? filters.currency
            : null,
        minPrice: product ? filters.minPrice : null,
        maxPrice: product ? filters.maxPrice : null,
        pageSize: discoveryCatalogPageSize,
      ),
  ];
}

class _CatalogContinuation {
  final String planKey;
  final int branch;
  final DocumentSnapshot<Map<String, dynamic>>? document;
  const _CatalogContinuation(this.planKey, this.branch, this.document);
}

class _CollectionPage {
  final List<DiscoveryListing> records;
  final Object? cursor;
  final bool done;
  const _CollectionPage(this.records, this.cursor, this.done);
}

class FirebaseDiscoverySource implements DiscoverySource {
  FirebaseDiscoverySource({
    FirebaseFirestore? firestore,
    CatalogService? catalog,
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _catalog = catalog ?? CatalogService(firestore: firestore);
  final FirebaseFirestore _db;
  final CatalogService _catalog;

  void _requireSameSession(String? memberId) {
    if (memberId != SecureInteractions.memberUid)
      throw StateError('Authentication changed');
  }

  Future<_CollectionPage> _page(
    DiscoveryKind kind,
    DiscoveryFilter filters,
    Object? cursor,
    bool done,
    String? memberId,
  ) async {
    if (done) return const _CollectionPage([], null, true);
    final plan = discoveryCatalogQueries(kind, filters);
    if (plan.isEmpty) return const _CollectionPage([], null, true);
    final planKey = plan.map((query) => query.key).join('\u0000');
    final continuation = cursor as _CatalogContinuation?;
    if (continuation != null && continuation.planKey != planKey)
      throw StateError('Catalog filters changed without resetting the cursor');
    final index = continuation?.branch ?? 0;
    if (index >= plan.length) return const _CollectionPage([], null, true);
    final query = plan[index];
    final page = await _catalog.fetchPage(
      query,
      cursor: continuation?.document,
    );
    _requireSameSession(memberId);
    if (page.queryKey != query.key || page.records.length > query.pageSize)
      throw StateError('Invalid catalog page');
    final rows = <DiscoveryListing>[];
    for (final data in page.records) {
      final id = data['id'];
      if (id is! String || data['interactionVersion'] != 2) continue;
      // CatalogService hydrates these two flags from the actor's private
      // listing_interactions docs. Never infer state from public identities.
      final listing = DiscoveryListing.decode(
        kind,
        id,
        data,
        memberId: memberId,
        selfSaved: data['isFavorite'] == true,
        selfLiked: data['isLiked'] == true,
      );
      if (listing != null) rows.add(listing);
    }
    if (page.hasMore) {
      if (page.nextCursor == null)
        throw StateError('Catalog page has no continuation');
      if (continuation?.document?.reference.path ==
          page.nextCursor!.reference.path)
        throw StateError('Catalog cursor did not advance');
      return _CollectionPage(
        rows,
        _CatalogContinuation(planKey, index, page.nextCursor),
        false,
      );
    }
    final nextBranch = index + 1;
    return _CollectionPage(
      rows,
      nextBranch < plan.length
          ? _CatalogContinuation(planKey, nextBranch, null)
          : null,
      nextBranch >= plan.length,
    );
  }

  @override
  Future<DiscoveryBatch> page(
    DiscoveryFilter filters,
    DiscoveryCursor cursor, {
    String? memberId,
  }) async {
    _requireSameSession(memberId);
    final pages = await Future.wait([
      _page(
        DiscoveryKind.products,
        filters,
        cursor.products,
        cursor.productsDone,
        memberId,
      ),
      _page(
        DiscoveryKind.services,
        filters,
        cursor.services,
        cursor.servicesDone,
        memberId,
      ),
    ]);
    _requireSameSession(memberId);
    return DiscoveryBatch(
      mergeDiscoveryListings(pages[0].records, pages[1].records),
      DiscoveryCursor(
        products: pages[0].cursor,
        services: pages[1].cursor,
        productsDone: pages[0].done,
        servicesDone: pages[1].done,
      ),
    );
  }

  @override
  Future<void> setSaved(
    DiscoveryListing listing,
    bool active, {
    required String memberId,
  }) async {
    _requireSameSession(memberId);
    final result = await SecureInteractions.listing(
      listing.collection,
      listing.id,
      'save',
      active: active,
    );
    _requireSameSession(memberId);
    if (result['ok'] != true || result['saved'] != active)
      throw StateError('Save was not acknowledged');
  }

  @override
  Future<void> recordView(
    DiscoveryListing listing, {
    required String memberId,
  }) async {
    _requireSameSession(memberId);
    await SecureInteractions.listing(listing.collection, listing.id, 'view');
    _requireSameSession(memberId);
  }

  @override
  Future<DiscoveryListing?> getListing(
    DiscoveryListing listing, {
    String? memberId,
  }) async {
    _requireSameSession(memberId);
    try {
      final doc = await _db
          .collection(listing.collection)
          .doc(listing.id)
          .get(const GetOptions(source: Source.server));
      _requireSameSession(memberId);
      final data = doc.data();
      if (data == null || data['interactionVersion'] != 2) return null;
      final state = memberId == null
          ? const ListingInteractionState()
          : await SecureInteractions.savedState(listing.collection, listing.id);
      _requireSameSession(memberId);
      return DiscoveryListing.decode(
        listing.kind,
        doc.id,
        data,
        memberId: memberId,
        selfSaved: state.saved,
        selfLiked: state.liked,
      );
    } on FirebaseException catch (error) {
      _requireSameSession(memberId);
      if (error.code == 'permission-denied' || error.code == 'not-found')
        return null;
      rethrow;
    }
  }

  @override
  Future<List<DiscoveryNotification>> notifications(String memberId) async {
    _requireSameSession(memberId);
    final snapshot = await _db
        .collection('users')
        .doc(memberId)
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .limit(25)
        .get(const GetOptions(source: Source.server));
    _requireSameSession(memberId);
    return snapshot.docs.map((doc) {
      final data = doc.data();
      final date = data['createdAt'];
      return DiscoveryNotification(
        id: doc.id,
        message: data['message'] is String ? data['message'] as String : '',
        date: date is Timestamp
            ? date.toDate()
            : date is String
            ? DateTime.tryParse(date)
            : null,
        isRead: data['isRead'] == true,
      );
    }).toList();
  }

  @override
  Future<void> markRead(String memberId, String id) async {
    _requireSameSession(memberId);
    await _db
        .collection('users')
        .doc(memberId)
        .collection('notifications')
        .doc(id)
        .update({'isRead': true});
    _requireSameSession(memberId);
  }
}
