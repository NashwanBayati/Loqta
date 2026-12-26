import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/product.dart';
import '../models/service.dart';

enum EditorialListingKind { product, service }

class EditorialPick {
  static const collection = 'editorial_picks';
  static const maximumDuration = Duration(days: 30);
  static final _idPattern = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

  final EditorialListingKind kind;
  final String listingId;
  final DateTime startsAt;
  final DateTime expiresAt;

  const EditorialPick({
    required this.kind,
    required this.listingId,
    required this.startsAt,
    required this.expiresAt,
  });

  String get key => keyFor(kind, listingId);
  static String keyFor(EditorialListingKind kind, String id) => '${kind.name}_$id';
  static bool validId(String id) => _idPattern.hasMatch(id);

  bool isActive(DateTime now) =>
      !startsAt.isAfter(now) && expiresAt.isAfter(now);

  Map<String, Object> toFirestore() => {
        'listingType': kind.name,
        'listingId': listingId,
        'startsAt': Timestamp.fromDate(startsAt),
        'expiresAt': Timestamp.fromDate(expiresAt),
      };

  static EditorialPick? decode(String docId, Map<String, dynamic>? value) {
    if (value == null || value.length != 4) return null;
    final id = value['listingId'];
    final kind = switch (value['listingType']) {
      'product' => EditorialListingKind.product,
      'service' => EditorialListingKind.service,
      _ => null,
    };
    final start = value['startsAt'];
    final end = value['expiresAt'];
    if (kind == null || id is! String || !validId(id) ||
        start is! Timestamp || end is! Timestamp ||
        docId != keyFor(kind, id)) {
      return null;
    }
    final starts = start.toDate();
    final expires = end.toDate();
    if (!expires.isAfter(starts) ||
        expires.difference(starts) > maximumDuration) return null;
    return EditorialPick(kind: kind, listingId: id, startsAt: starts,
        expiresAt: expires);
  }
  static String? itemKey(Object item) => switch (item) {
        Product p when validId(p.id) => keyFor(EditorialListingKind.product, p.id),
        Service s when validId(s.id) => keyFor(EditorialListingKind.service, s.id),
        _ => null,
      };
  static bool eligible(Object item, DateTime now) => switch (item) {
        Product p => p.name.trim().isNotEmpty &&
            p.isInStock && (p.expiresAt == null || p.expiresAt!.isAfter(now)),
        Service s => s.title.trim().isNotEmpty,
        _ => false,
      };
  /// Only objects already admitted by the caller's filters may be selected.
  /// Paid boost data never participates in editorial membership.
  static List<Object> select(
      Iterable<EditorialPick> picks, Iterable<Object> items, DateTime now) {
    final active = picks.where((p) => p.isActive(now)).toList()
      ..sort((a, b) {
        final byStart = b.startsAt.compareTo(a.startsAt);
        return byStart != 0 ? byStart : a.key.compareTo(b.key);
      });
    final available = <String, Object>{
      for (final item in items)
        if (eligible(item, now) && itemKey(item) != null) itemKey(item)!: item,
    };
    return [
      for (final pick in active)
        if (available.containsKey(pick.key)) available.remove(pick.key)!,
    ];
  }
}

/// Minimal, independently refreshed source availability. Never exposes raw
/// document fields or uses the seller's boost data.
class EditorialSourceStatus {
  final bool available;
  final DateTime? expiresAt;
  const EditorialSourceStatus({required this.available, this.expiresAt});
  bool visibleAt(DateTime now) =>
      available && (expiresAt == null || expiresAt!.isAfter(now));

  static EditorialSourceStatus decode(EditorialListingKind kind,
      Map<String, dynamic>? data) {
    if (data == null) return const EditorialSourceStatus(available: false);
    final title = data[kind == EditorialListingKind.product ? 'name' : 'title'];
    final expiry = data['expiresAt'];
    final validExpiry = expiry == null || expiry is Timestamp;
    return EditorialSourceStatus(
      available: title is String && title.trim().isNotEmpty &&
          validExpiry &&
          (kind != EditorialListingKind.product ||
              (data['isInStock'] ?? true) == true),
      expiresAt: expiry is Timestamp ? expiry.toDate() : null,
    );
  }
}

enum EditorialSourceIssue { missing, unavailable, expired, oldDateFormat }

class EditorialSourceException implements Exception {
  const EditorialSourceException(this.issue);
  final EditorialSourceIssue issue;
}

/// Give admins a useful explanation before attempting a write the server will
/// reject. Legacy string expiry is interpreted for the explanation only: the
/// Firestore rule still requires a genuine Timestamp for an active listing.
EditorialSourceIssue? editorialSourceIssue(
    EditorialListingKind kind, Map<String, dynamic>? data, DateTime now) {
  if (data == null) return EditorialSourceIssue.missing;
  final title = data[kind == EditorialListingKind.product ? 'name' : 'title'];
  if (title is! String || title.trim().isEmpty ||
      (kind == EditorialListingKind.product && (data['isInStock'] ?? true) != true)) {
    return EditorialSourceIssue.unavailable;
  }
  final rawExpiry = data['expiresAt'];
  if (rawExpiry == null) return null;
  final expiry = rawExpiry is Timestamp ? rawExpiry.toDate()
      : rawExpiry is String ? DateTime.tryParse(rawExpiry) : null;
  if (expiry != null && !expiry.isAfter(now)) return EditorialSourceIssue.expired;
  if (rawExpiry is! Timestamp) return EditorialSourceIssue.oldDateFormat;
  return null;
}

class EditorialPicksService {
  final FirebaseFirestore _db;
  EditorialPicksService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _collection =>
      _db.collection(EditorialPick.collection);

  Stream<List<EditorialPick>> watchPicks() => _collection
      .where('expiresAt', isGreaterThan: Timestamp.now())
      .snapshots(includeMetadataChanges: true)
      .map((snap) => (snap.metadata.isFromCache || snap.metadata.hasPendingWrites)
          ? const <EditorialPick>[]
          : [
              for (final doc in snap.docs)
                if (EditorialPick.decode(doc.id, doc.data()) case final pick?)
                  pick,
            ]);

  Stream<EditorialPick?> watchOne(EditorialListingKind kind, String id) =>
      _collection.doc(EditorialPick.keyFor(kind, id))
          .snapshots(includeMetadataChanges: true)
          .where((snap) => !snap.metadata.isFromCache && !snap.metadata.hasPendingWrites)
          .map((snap) => EditorialPick.decode(snap.id, snap.data()));

  /// Verify the actual listing independently of ProductService's cached list
  /// (which does not stream other sellers' deletions/availability changes).
  Stream<EditorialSourceStatus> watchSource(EditorialPick pick) {
    if (!EditorialPick.validId(pick.listingId)) {
      return Stream.value(const EditorialSourceStatus(available: false));
    }
    final collection = pick.kind == EditorialListingKind.product
        ? 'products' : 'services';
    return _db.collection(collection).doc(pick.listingId)
        .snapshots(includeMetadataChanges: true)
        .map((snap) => snap.metadata.isFromCache || snap.metadata.hasPendingWrites
            ? const EditorialSourceStatus(available: false)
            : EditorialSourceStatus.decode(pick.kind, snap.data()));
  }

  /// Compare against the confirmed record so a concurrent editor cannot
  /// unknowingly overwrite a schedule after seeing an old dialog.
  Future<void> put(EditorialPick pick, {EditorialPick? expected}) {
    if (!EditorialPick.validId(pick.listingId) ||
        !pick.expiresAt.isAfter(pick.startsAt) ||
        pick.expiresAt.difference(pick.startsAt) > EditorialPick.maximumDuration) {
      throw ArgumentError('Invalid editorial schedule');
    }
    return _db.runTransaction((transaction) async {
      final ref = _collection.doc(pick.key);
      final current = await transaction.get(ref);
      final sourceCollection = pick.kind == EditorialListingKind.product
          ? 'products' : 'services';
      final source = await transaction.get(
          _db.collection(sourceCollection).doc(pick.listingId));
      final issue = editorialSourceIssue(pick.kind, source.data(), DateTime.now());
      if (issue != null) throw EditorialSourceException(issue);
      if (!_same(EditorialPick.decode(current.id, current.data()), expected) ||
          (current.exists && expected == null)) {
        throw StateError('Editorial schedule changed; reopen the editor');
      }
      transaction.set(ref, pick.toFirestore());
    });
  }

  Future<void> remove(EditorialPick expected) => _db.runTransaction((tx) async {
    final ref = _collection.doc(expected.key);
    final current = await tx.get(ref);
    if (!_same(EditorialPick.decode(current.id, current.data()), expected)) {
      throw StateError('Editorial schedule changed; reopen the editor');
    }
    tx.delete(ref);
  });

  static bool _same(EditorialPick? a, EditorialPick? b) =>
      a == null && b == null || a != null && b != null &&
      a.key == b.key && a.startsAt.isAtSameMomentAs(b.startsAt) &&
      a.expiresAt.isAtSameMomentAs(b.expiresAt);
}
