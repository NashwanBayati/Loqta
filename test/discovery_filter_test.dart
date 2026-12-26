import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/models/discovery_filter.dart';
import 'package:nba_markt/core/services/discovery_repository.dart';

Map<String, dynamic> product(
  String name,
  String city,
  String currency,
  Object price, {
  String category = 'electronics',
}) => {
  'interactionVersion': 2,
  'name': name,
  'description': 'تجريبي',
  'city': city,
  'currency': currency,
  'price': price,
  'category': category,
  'brand': 'brand',
  'createdAt': '2026-01-02T00:00:00Z',
  'isInStock': true,
  'savedBy': ['member', 'other'],
  'likedBy': ['another'],
  'locationLat': 33.333,
  'locationLng': 44.444,
  'attributes': {
    'locationLat': 33.3,
    'locationLng': 44.4,
    'deliveryMode': 'pickup',
  },
};
Map<String, dynamic> service(
  String title,
  String salary, {
  String category = 'الكهرباء',
}) => {
  'interactionVersion': 2,
  'title': title,
  'salary': salary,
  'city': 'النجف',
  'categoryId': category,
  'postedAt': '2026-01-03T00:00:00Z',
  'contact': '07700000000',
  'age': 30,
  'name': 'private name',
  'locationLat': 31.2,
  'locationLng': 44.2,
  'ownerId': 'owner',
};
void main() {
  test('catalog plans scope each query to selected city/category/currency and structured price, no unsupported service ranges', () {
    const filters = DiscoveryFilter(
      governorate: 'Baghdad',
      category: 'electronics',
      currency: 'IQD',
      minPrice: 100,
      maxPrice: 500,
      query: 'rare',
    );
    final productPlan = discoveryCatalogQueries(
      DiscoveryKind.products,
      filters,
    );
    expect(
      productPlan.map((q) => q.city),
      containsAll(['Baghdad', 'بغداد', 'baghdad']),
    );
    expect(
      productPlan.every(
        (q) =>
            q.city != null &&
            q.category == 'electronics' &&
            q.currency == 'IQD' &&
            q.minPrice == 100 &&
            q.maxPrice == 500 &&
            q.pageSize <= 50,
      ),
      isTrue,
    );
    for (final q in productPlan) {
      q.validate();
    }
    expect(discoveryCatalogQueries(DiscoveryKind.services, filters), isEmpty);
    final servicePlan = discoveryCatalogQueries(
      DiscoveryKind.services,
      const DiscoveryFilter(
        kind: DiscoveryKind.services,
        category: 'الكهرباء',
        currency: 'USD',
        governorate: 'Najaf',
      ),
    );
    expect(servicePlan, isNotEmpty);
    expect(
      servicePlan.every(
        (q) =>
            q.category == 'الكهرباء' &&
            q.city != null &&
            q.currency == null &&
            !q.hasPriceRange,
      ),
      isTrue,
    );
    for (final q in servicePlan) {
      q.validate();
    }
    expect(
      discoveryCatalogQueries(
        DiscoveryKind.products,
        const DiscoveryFilter(governorate: 'unknown street address'),
      ),
      isEmpty,
    );
    expect(
      discoveryCatalogQueries(
        DiscoveryKind.products,
        const DiscoveryFilter(kind: DiscoveryKind.services),
      ),
      isEmpty,
    );
    expect(
      discoveryCatalogQueries(
        DiscoveryKind.services,
        const DiscoveryFilter(currency: 'IQD', minPrice: 100),
      ),
      isEmpty,
    );
  });

  test(
    'city display never echoes private legacy coordinates or arbitrary address',
    () {
      expect(canonicalGovernorate('بغداد'), 'Baghdad');
      expect(canonicalGovernorate('Baghdad'), 'Baghdad');
      expect(canonicalGovernorate('Mosul'), 'Nineveh');
      expect(
        publicGovernorateLabel('بغداد ـ الرصافة شارع 1 بيت 2', true),
        'محافظة غير محددة',
      );
      expect(
        governorateQueryValues('Baghdad'),
        containsAll(['Baghdad', 'بغداد', 'baghdad']),
      );
    },
  );
  test('decode only canonical city and self-only interaction status; no phone/age/name/coordinates retained', () {
    final raw = product('هاتف', 'بغداد', 'IQD', 385000);
    final row = DiscoveryListing.decode(
      DiscoveryKind.products,
      'actual-doc-id',
      raw,
      memberId: 'member',
      selfSaved: true,
    )!;
    expect(row.id, 'actual-doc-id');
    expect(row.governorate, 'Baghdad');
    expect(row.saved, isTrue);
    expect(row.product!.savedBy, ['member']);
    expect(row.product!.likedBy, isEmpty);
    expect(row.product!.locationLat, isNull);
    expect(row.product!.locationLng, isNull);
    expect(row.product!.attributes.containsKey('locationLat'), isFalse);
    final guest = DiscoveryListing.decode(
      DiscoveryKind.products,
      'p',
      raw,
      selfSaved: true,
      selfLiked: true,
    )!;
    expect(guest.saved, isFalse);
    expect(guest.product!.savedBy, isEmpty);
    final forged = DiscoveryListing.decode(DiscoveryKind.products, 'p', {
      ...raw,
      'isFavorite': true,
      'isLiked': true,
    }, memberId: 'member')!;
    expect(forged.saved, isFalse);
    expect(forged.product!.savedBy, isEmpty);
    expect(forged.product!.likedBy, isEmpty);
    final legacy = {...raw}..remove('interactionVersion');
    expect(
      DiscoveryListing.decode(
        DiscoveryKind.products,
        'legacy',
        legacy,
        memberId: 'member',
        selfSaved: true,
      ),
      isNull,
    );
    final item = DiscoveryListing.decode(
      DiscoveryKind.services,
      's',
      service('صيانة', 'حسب الاتفاق'),
    )!;
    expect(item.service!.contact, isEmpty);
    expect(item.service!.age, 0);
    expect(item.service!.name, isEmpty);
    expect(item.service!.locationLat, isNull);
    expect(item.category, 'الكهرباء');
    expect(item.price.byAgreement, isTrue);
  });
  test('currency and price range cannot mix currencies, free-text service or unspecified prices', () {
    final row = DiscoveryListing.decode(
      DiscoveryKind.products,
      'p',
      product('هاتف', 'بغداد', 'IQD', '٣٨٥٬٠٠٠'),
    )!;
    final usd = DiscoveryListing.decode(
      DiscoveryKind.products,
      'usd',
      product('هاتف', 'بغداد', 'USD', 385000),
    )!;
    final unknown = DiscoveryListing.decode(
      DiscoveryKind.products,
      'na',
      product('هاتف', 'بغداد', '', 385000),
    )!;
    final work = DiscoveryListing.decode(
      DiscoveryKind.services,
      's',
      service('صيانة', '385000 IQD'),
    )!;
    const filter = DiscoveryFilter(
      currency: 'IQD',
      minPrice: 200000,
      maxPrice: 400000,
    );
    expect(filter.matches(row), isTrue);
    expect(filter.matches(usd), isFalse);
    expect(filter.matches(unknown), isFalse);
    expect(filter.matches(work), isFalse);
    expect(DiscoveryPrice.service('٣٨٥٬٠٠٠ د.ع').amount, 385000);
    expect(DiscoveryPrice.service('200').currency, isNull);
    expect(DiscoveryPrice.service('100-200 USD').amount, isNull);
    expect(DiscoveryPrice.service(r'$150').currency, 'USD');
    expect(const DiscoveryFilter(minPrice: 100).matches(row), isFalse);
  });
  test('search, type, city, category and currency filters compose rather than overwrite', () {
    final item = DiscoveryListing.decode(
      DiscoveryKind.products,
      'p',
      product('هاتف أزرق', 'بغداد', 'IQD', 300000),
    )!;
    const filter = DiscoveryFilter(
      kind: DiscoveryKind.products,
      governorate: 'Baghdad',
      category: 'electronics',
      currency: 'IQD',
      query: 'هاتف ازرق',
    );
    expect(filter.matches(item), isTrue);
    expect(filter.withGovernorate('Najaf').matches(item), isFalse);
    final work = DiscoveryListing.decode(
      DiscoveryKind.services,
      's',
      service('صيانة مكيف', 'حسب الاتفاق'),
    )!;
    expect(
      const DiscoveryFilter(
        kind: DiscoveryKind.services,
        category: 'الكهرباء',
        query: 'صيانة',
      ).matches(work),
      isTrue,
    );
    expect(filter.withKind(DiscoveryKind.services).category, isEmpty);
    expect(
      const DiscoveryFilter(
        currency: 'IQD',
        minPrice: 200,
      ).withKind(DiscoveryKind.services).minPrice,
      isNull,
    );
  });
  test('invalid and expired rows are not presented as active; typed keys prevent cross-collection collision', () {
    final bad = product('x', 'Baghdad', 'IQD', 'unsupported');
    expect(
      DiscoveryListing.decode(DiscoveryKind.products, 'invalid', bad),
      isNull,
    );
    final exp = product('x', 'Baghdad', 'IQD', 100)
      ..['expiresAt'] = '2025-01-01T00:00:00Z';
    expect(
      DiscoveryListing.decode(
        DiscoveryKind.products,
        'expired',
        exp,
        now: DateTime.utc(2026),
      ),
      isNull,
    );
    final p = DiscoveryListing.decode(
      DiscoveryKind.products,
      'same',
      product('x', 'Baghdad', 'IQD', 100),
    )!;
    final s = DiscoveryListing.decode(
      DiscoveryKind.services,
      'same',
      service('work', 'حسب الاتفاق'),
    )!;
    expect(mergeDiscoveryListings([p], [s, p]).length, 2);
    expect(mergeDiscoveryListings([p], [s]).first.kind, DiscoveryKind.services);
  });
}
