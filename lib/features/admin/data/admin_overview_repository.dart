import 'package:cloud_firestore/cloud_firestore.dart';

enum AdminMetric {
  users('users', 'createdAt'),
  products('products', 'createdAt'),
  services('services', 'postedAt');

  const AdminMetric(this.collection, this.dateField);
  final String collection;
  final String dateField;
}

/// The last seven Baghdad calendar dates, including the current partial day.
/// UTC boundaries are independent of the administrator's device time zone.
class AdminWeek {
  static const baghdadOffset = Duration(hours: 3);
  final DateTime asOf;
  final List<DateTime> starts;

  AdminWeek(DateTime now)
      : asOf = now.toUtc(),
        starts = _starts(now);

  static List<DateTime> _starts(DateTime now) {
    final local = now.toUtc().add(baghdadOffset);
    final midnight = DateTime.utc(local.year, local.month, local.day)
        .subtract(baghdadOffset);
    return List.generate(7, (i) => midnight.subtract(Duration(days: 6 - i)));
  }

  DateTime end(int index) => index == 6 ? asOf : starts[index + 1];

  static DateTime baghdad(DateTime instant) =>
      instant.toUtc().add(baghdadOffset);

  static String dateLabel(DateTime instant) {
    final d = baghdad(instant);
    return '${d.day}/${d.month}';
  }
}

class AdminDay {
  final DateTime startsAt;
  final int users, products, services;
  const AdminDay(this.startsAt, this.users, this.products, this.services);
  int get posts => products + services;
}

class AdminRecentListing {
  const AdminRecentListing({
    required this.kind,
    required this.id,
    required this.title,
    required this.date,
    this.imageUrl = '',
    this.city = '',
  });

  final AdminMetric kind;
  final String id, title, imageUrl, city;
  final DateTime date;

  static AdminRecentListing? parse(
      AdminMetric kind, String id, Map<String, dynamic> data) {
    if (kind == AdminMetric.users) return null;
    final rawDate = data[kind.dateField];
    // Match the exact timestamp queries used by the dashboard. Do not invent
    // dates for older records with missing or non-timestamp dates.
    if (rawDate is! Timestamp) return null;
    final rawTitle = data[kind == AdminMetric.products ? 'name' : 'title'];
    final title = rawTitle is String ? rawTitle.trim() : '';
    final urls = <Object?>[
      data['discoverThumbUrl'],
      data['imageUrl'],
      if (data['images'] is List) ...(data['images'] as List),
    ];
    String url = '';
    for (final candidate in urls) {
      if (candidate is! String) continue;
      final uri = Uri.tryParse(candidate);
      if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) {
        url = candidate;
        break;
      }
    }
    return AdminRecentListing(
      kind: kind,
      id: id,
      title: title.isEmpty ? 'بدون عنوان' : title,
      date: rawDate.toDate(),
      imageUrl: url,
      city: data['city'] is String ? data['city'] as String : '',
    );
  }
}

class AdminOverviewData {
  const AdminOverviewData({
    required this.week,
    required this.days,
    required this.recent,
  });

  final AdminWeek week;
  final List<AdminDay> days;
  final List<AdminRecentListing> recent;
  int get users => days.fold(0, (n, d) => n + d.users);
  int get products => days.fold(0, (n, d) => n + d.products);
  int get services => days.fold(0, (n, d) => n + d.services);
  int get posts => products + services;

  static List<AdminRecentListing> latest(
      Iterable<AdminRecentListing> candidates,
      {int limit = 6}) {
    final sorted = candidates.toList()
      ..sort((a, b) {
        final date = b.date.compareTo(a.date);
        if (date != 0) return date;
        final kind = a.kind.index.compareTo(b.kind.index);
        return kind != 0 ? kind : a.id.compareTo(b.id);
      });
    return sorted.take(limit).toList(growable: false);
  }
}

/// Reads existing records only. Aggregations avoid downloading user profiles.
/// No writes, new collections, tracking events, functions or composite indexes.
class AdminOverviewRepository {
  AdminOverviewRepository(this._firestore);
  final FirebaseFirestore _firestore;

  Query<Map<String, dynamic>> _range(
          AdminMetric metric, DateTime start, DateTime end) =>
      _firestore
          .collection(metric.collection)
          .where(metric.dateField,
              isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where(metric.dateField, isLessThan: Timestamp.fromDate(end));

  Future<int> _count(AdminMetric metric, DateTime start, DateTime end) async {
    if (!start.isBefore(end)) return 0;
    final result = await _range(metric, start, end).count().get();
    if (result.count == null) throw StateError('Aggregation unavailable');
    return result.count!;
  }

  Future<List<AdminRecentListing>> _recent(
      AdminMetric metric, AdminWeek week) async {
    final result = await _range(metric, week.starts.first, week.asOf)
        .orderBy(metric.dateField, descending: true)
        .limit(6)
        .get(const GetOptions(source: Source.server));
    return result.docs
        .map((d) => AdminRecentListing.parse(metric, d.id, d.data()))
        .whereType<AdminRecentListing>()
        .toList(growable: false);
  }

  Future<AdminOverviewData> load({DateTime? now}) async {
    final week = AdminWeek(now ?? DateTime.now());
    // Batched by day at most 21 aggregation reads, plus at most 12 listings.
    // Avoid a full collection stream and never substitute errors with zero.
    final daily = Future.wait(List.generate(7, (i) async {
      final counts = await Future.wait(AdminMetric.values
          .map((metric) => _count(metric, week.starts[i], week.end(i))));
      return AdminDay(week.starts[i], counts[0], counts[1], counts[2]);
    }));
    final latest = Future.wait([
      _recent(AdminMetric.products, week),
      _recent(AdminMetric.services, week),
    ]);
    final results = await Future.wait<Object>([daily, latest]);
    return AdminOverviewData(
      week: week,
      days: results[0] as List<AdminDay>,
      recent: AdminOverviewData.latest(
          (results[1] as List<List<AdminRecentListing>>).expand((e) => e)),
    );
  }
}
