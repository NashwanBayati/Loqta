import 'package:cloud_firestore/cloud_firestore.dart';

import '../constants/iraq_governorates.dart';
import 'product.dart';
import 'service.dart';
import 'service_cv_data.dart';

enum DiscoveryKind { all, products, services }

const discoveryProductCategories = <String, (String, String)>{
  'cars': ('سيارات', 'Cars'),
  'houses': ('عقارات', 'Real estate'),
  'clothes': ('ملابس', 'Clothes'),
  'electronics': ('إلكترونيات', 'Electronics'),
  'home': ('منزل ومطبخ', 'Home & kitchen'),
  'other': ('أخرى', 'Other'),
};

String categoryLabel(String key, bool arabic) {
  final value = discoveryProductCategories[key];
  return value == null
      ? key
      : arabic
      ? value.$1
      : value.$2;
}

String normalizeDiscoveryText(String value) => value
    .toLowerCase()
    .trim()
    .replaceAll(RegExp(r'[\u064b-\u065f\u0670ـ]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp(r'\s+'), ' ');

const _cityAliases = <String, List<String>>{
  'Al Anbar': ['Anbar', 'الانبار'],
  'Nineveh': ['Mosul', 'الموصل'],
  'Dohuk': ['Duhok'],
  'Erbil': ['Irbil', 'اربيل'],
  'Maysan': ['Misan'],
  'Najaf': ['Al-Najaf', 'Al Najaf'],
  'Al-Qādisiyyah': [
    'Qadisiyyah',
    'Al-Qadisiyyah',
    'Al Qadisiyyah',
    'الديوانية',
  ],
  'Salah ad-Din': ['Saladin', 'Salah al-Din'],
  'Sulaymaniyah': ['Sulaimani'],
};

/// Public presentation never echoes an unrecognized location string (it might
/// be a street address in a legacy record). Only known governorate names.
String canonicalGovernorate(String raw) {
  final value = normalizeDiscoveryText(raw);
  for (final g in IraqGovernorates.all) {
    final names = [
      g.nameArabic,
      g.nameEnglish,
      ...?_cityAliases[g.nameEnglish],
    ];
    if (names.any((name) => normalizeDiscoveryText(name) == value))
      return g.nameEnglish;
  }
  return '';
}

String publicGovernorateLabel(String city, bool arabic) {
  final canonical = canonicalGovernorate(city);
  if (canonical.isEmpty)
    return arabic ? 'محافظة غير محددة' : 'Governorate not specified';
  return localizedIraqCity(canonical, arabic: arabic);
}

List<String> governorateQueryValues(String city) {
  final canonical = canonicalGovernorate(city);
  if (canonical.isEmpty) return const [];
  final governorate = IraqGovernorates.all.firstWhere(
    (g) => g.nameEnglish == canonical,
  );
  final names = [
    governorate.nameEnglish,
    governorate.nameArabic,
    ...?_cityAliases[canonical],
  ];
  return <String>{
    ...names,
    ...names.map((name) => name.toLowerCase()),
  }.take(20).toList();
}

String normalizeDiscoveryDigits(String raw) {
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  const eastern = '۰۱۲۳۴۵۶۷۸۹';
  return raw
      .split('')
      .map((character) {
        final index = arabic.indexOf(character);
        if (index >= 0) return '$index';
        final otherIndex = eastern.indexOf(character);
        return otherIndex >= 0 ? '$otherIndex' : character;
      })
      .join()
      .replaceAll('٬', ',')
      .replaceAll('٫', '.');
}

/// Only an unambiguous single amount, not a quoted range or descriptive text.
double? discoveryAmount(Object? input) {
  if (input is num)
    return input.isFinite && input >= 0 ? input.toDouble() : null;
  if (input is! String) return null;
  final raw = normalizeDiscoveryDigits(input.trim());
  if (!RegExp(r'^(?:\d+|\d{1,3}(?:,\d{3})+)(?:\.\d+)?$').hasMatch(raw))
    return null;
  final result = double.tryParse(raw.replaceAll(',', ''));
  return result != null && result.isFinite && result >= 0 ? result : null;
}

String? discoveryCurrency(Object? raw) {
  final s = raw?.toString().trim().toUpperCase();
  return s == 'IQD' || s == 'USD' ? s : null;
}

class DiscoveryPrice {
  final double? amount;
  final String? currency;
  final bool byAgreement;
  const DiscoveryPrice({this.amount, this.currency, this.byAgreement = false});
  factory DiscoveryPrice.service(String salary) {
    final raw = normalizeDiscoveryDigits(salary.trim());
    final normalized = normalizeDiscoveryText(raw);
    if (normalized.contains('اتفاق') ||
        normalized == 'negotiable' ||
        normalized == 'by agreement') {
      return const DiscoveryPrice(byAgreement: true);
    }
    final suffix = RegExp(
      r'^([0-9.,]+)\s*(IQD|USD|\$|د\.?\s*ع\.?|دينار عراقي|دولار)$',
      caseSensitive: false,
    ).firstMatch(raw);
    if (suffix != null) {
      final symbol = suffix.group(2)!.toUpperCase();
      final usd = symbol == 'USD' || symbol == r'$' || symbol == 'دولار';
      return DiscoveryPrice(
        amount: discoveryAmount(suffix.group(1)),
        currency: usd ? 'USD' : 'IQD',
      );
    }
    final prefix = RegExp(
      r'^(IQD|USD|\$)\s*([0-9.,]+)$',
      caseSensitive: false,
    ).firstMatch(raw);
    if (prefix != null) {
      return DiscoveryPrice(
        amount: discoveryAmount(prefix.group(2)),
        currency: prefix.group(1)!.toUpperCase() == 'IQD' ? 'IQD' : 'USD',
      );
    }
    return DiscoveryPrice(amount: discoveryAmount(raw));
  }
}

class DiscoveryFilter {
  final DiscoveryKind kind;
  final String governorate, category, currency, query;
  final double? minPrice, maxPrice;
  const DiscoveryFilter({
    this.kind = DiscoveryKind.all,
    this.governorate = '',
    this.category = '',
    this.currency = '',
    this.query = '',
    this.minPrice,
    this.maxPrice,
  });
  bool get hasFilters =>
      kind != DiscoveryKind.all ||
      governorate.isNotEmpty ||
      category.isNotEmpty ||
      currency.isNotEmpty ||
      query.trim().isNotEmpty ||
      minPrice != null ||
      maxPrice != null;
  DiscoveryFilter withQuery(String value) => DiscoveryFilter(
    kind: kind,
    governorate: governorate,
    category: category,
    currency: currency,
    query: value,
    minPrice: minPrice,
    maxPrice: maxPrice,
  );
  DiscoveryFilter withGovernorate(String value) => DiscoveryFilter(
    kind: kind,
    governorate: value,
    category: category,
    currency: currency,
    query: query,
    minPrice: minPrice,
    maxPrice: maxPrice,
  );
  DiscoveryFilter withKind(DiscoveryKind value) => DiscoveryFilter(
    kind: value,
    governorate: governorate,
    category:
        (value == DiscoveryKind.services &&
                !serviceCategories.containsKey(category)) ||
            (value == DiscoveryKind.products &&
                !discoveryProductCategories.containsKey(category))
        ? ''
        : category,
    currency: currency,
    query: query,
    minPrice: value == DiscoveryKind.services ? null : minPrice,
    maxPrice: value == DiscoveryKind.services ? null : maxPrice,
  );

  bool matches(DiscoveryListing listing) {
    if (kind != DiscoveryKind.all && listing.kind != kind) return false;
    if (governorate.isNotEmpty &&
        canonicalGovernorate(governorate) != listing.governorate)
      return false;
    if (category.isNotEmpty && listing.category != category) return false;
    if (currency.isNotEmpty && listing.price.currency != currency) return false;
    if (minPrice != null || maxPrice != null) {
      // A number without a currency is never comparable to another currency.
      if (listing.kind != DiscoveryKind.products ||
          currency.isEmpty ||
          listing.price.currency != currency ||
          listing.price.amount == null)
        return false;
      if (minPrice != null && listing.price.amount! < minPrice!) return false;
      if (maxPrice != null && listing.price.amount! > maxPrice!) return false;
    }
    final terms = normalizeDiscoveryText(query)
        .split(' ')
        .where((part) => part.isNotEmpty);
    final text = normalizeDiscoveryText(
      '${listing.title} ${listing.description} ${listing.governorate} '
      '${publicGovernorateLabel(listing.governorate, true)} ${listing.category} '
      '${categoryLabel(listing.category, true)} ${listing.product?.brand ?? ''}',
    );
    return terms.every(text.contains);
  }
}

String _text(Object? value) => value is String ? value.trim() : '';
List<String> _strings(Object? value) =>
    value is List ? value.whereType<String>().toList() : const [];
String safeDiscoveryImage(Object? value) {
  final text = _text(value);
  final uri = Uri.tryParse(text);
  return uri != null &&
          uri.scheme == 'https' &&
          uri.host.isNotEmpty &&
          uri.userInfo.isEmpty
      ? text
      : '';
}

DateTime? _date(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return value is String ? DateTime.tryParse(value) : null;
}

int _count(Object? value) =>
    value is num && value.isFinite && value >= 0 ? value.toInt() : 0;

/// Safe public card model. Raw private geography/contact and other members'
/// savedBy arrays are intentionally not retained in the display payload.
class DiscoveryListing {
  final DiscoveryKind kind;
  final String id, title, description, governorate, category, image;
  final DiscoveryPrice price;
  final DateTime? date;
  final Product? product;
  final Service? service;
  final bool saved;
  const DiscoveryListing({
    required this.kind,
    required this.id,
    required this.title,
    required this.description,
    required this.governorate,
    required this.category,
    required this.image,
    required this.price,
    required this.date,
    this.product,
    this.service,
    this.saved = false,
  });
  String get collection =>
      kind == DiscoveryKind.products ? 'products' : 'services';
  String get key => '$collection/$id';

  DiscoveryListing withSaved(bool value, String? memberId) => DiscoveryListing(
    kind: kind,
    id: id,
    title: title,
    description: description,
    governorate: governorate,
    category: category,
    image: image,
    price: price,
    date: date,
    product: product?.copyWith(
      isFavorite: value,
      savedBy: value && memberId != null ? [memberId] : [],
    ),
    service: service?.copyWith(
      isFavorite: value,
      savedBy: value && memberId != null ? [memberId] : [],
    ),
    saved: value,
  );

  static DiscoveryListing? decode(
    DiscoveryKind kind,
    String id,
    Map<String, dynamic> data, {
    String? memberId,
    bool selfSaved = false,
    bool selfLiked = false,
    DateTime? now,
  }) {
    if (kind == DiscoveryKind.all ||
        id.isEmpty ||
        data['interactionVersion'] != 2)
      return null;
    final productKind = kind == DiscoveryKind.products;
    final title = _text(data[productKind ? 'name' : 'title']);
    if (title.isEmpty) return null;
    final description = _text(data['description']);
    final governorate = canonicalGovernorate(_text(data['city']));
    final category = productKind
        ? _text(data['category'])
        : (serviceCategories.containsKey(_text(data['categoryId']))
              ? _text(data['categoryId'])
              : '');
    final date = _date(data[productKind ? 'createdAt' : 'postedAt']);
    final imageList = _strings(data['images'])
        .map(safeDiscoveryImage)
        .where((url) => url.isNotEmpty)
        .toList();
    final mainImage = productKind ? safeDiscoveryImage(data['imageUrl']) : '';
    final saved = memberId != null && selfSaved;
    final liked = memberId != null && selfLiked;
    // Do not trust public savedBy/likedBy/isFavorite/isLiked fields. The
    // authenticated catalog adapter provides self-only state explicitly.
    if (productKind) {
      final expires = _date(data['expiresAt']);
      if (expires != null && !expires.isAfter(now ?? DateTime.now()))
        return null;
      if (data['isInStock'] == false) return null;
      final amount = discoveryAmount(data['price']);
      if (amount == null)
        return null; // never invent a numeric price for malformed products
      final currency = discoveryCurrency(data['currency']);
      final attrs = data['attributes'];
      final publicAttrs = <String, dynamic>{};
      if (attrs is Map) {
        for (final field in [
          'listingMode',
          'deliveryMode',
          'deliveryPriceByAgreement',
          'deliveryPrice',
          'deliveryPriceCurrency',
          'km',
          'compatibleCars',
          'area',
          'rooms',
          'bathrooms',
          'size',
          'material',
          'sizes',
          'discoverThumbUrl',
        ]) {
          final value = attrs[field];
          if (value is String || value is num || value is bool)
            publicAttrs[field] = value;
          if (field == 'sizes' && value is List)
            publicAttrs[field] = _strings(value);
        }
      }
      final thumb = safeDiscoveryImage(publicAttrs['discoverThumbUrl']);
      if (publicAttrs.containsKey('discoverThumbUrl'))
        publicAttrs['discoverThumbUrl'] = thumb;
      final image = thumb.isNotEmpty
          ? thumb
          : mainImage.isNotEmpty
          ? mainImage
          : (imageList.isEmpty ? '' : imageList.first);
      final rawRating = data['rating'];
      final rating =
          rawRating is num &&
              rawRating.isFinite &&
              rawRating >= 0 &&
              rawRating <= 5
          ? rawRating.toDouble()
          : 0.0;
      final product = Product(
        categoryId: category,
        id: id,
        name: title,
        description: description,
        price: amount,
        imageUrl: mainImage.isNotEmpty
            ? mainImage
            : (imageList.isEmpty ? '' : imageList.first),
        images: imageList,
        category: category,
        brand: _text(data['brand']),
        city: governorate,
        sizes: _strings(data['sizes']),
        colors: _strings(data['colors']),
        rating: rating,
        reviewCount: _count(data['reviewCount']),
        isInStock: true,
        isFavorite: saved,
        isLiked: liked,
        tags: _strings(data['tags']),
        savedBy: saved ? [memberId!] : [],
        likedBy: liked ? [memberId!] : [],
        likeCount: _count(data['likeCount']),
        sellerId: _text(data['sellerId']),
        sellerName: _text(data['sellerName']),
        sellerAvatar: safeDiscoveryImage(data['sellerAvatar']),
        createdAt: date,
        expiresAt: expires,
        viewCount: _count(data['viewCount']),
        currency: currency ?? '',
        condition: _text(data['condition']),
        attributes: publicAttrs,
      );
      return DiscoveryListing(
        kind: kind,
        id: id,
        title: title,
        description: description,
        governorate: governorate,
        category: category,
        image: image,
        price: DiscoveryPrice(amount: amount, currency: currency),
        date: date,
        product: product,
        saved: saved,
      );
    }
    final salary = _text(data['salary']);
    final price = DiscoveryPrice.service(salary);
    final publicSalary = price.byAgreement
        ? 'حسب الاتفاق'
        : price.amount == null
        ? ''
        : '${price.amount!.toStringAsFixed(price.amount! % 1 == 0 ? 0 : 2)} ${price.currency ?? ''}'
              .trim();
    final thumb = safeDiscoveryImage(data['discoverThumbUrl']);
    final service = Service(
      categoryId: category.isEmpty ? null : category,
      id: id,
      ownerId: _text(data['ownerId']),
      images: imageList,
      title: title,
      description: description,
      name: '',
      city: governorate,
      age: 0,
      contact: '',
      experienceYears: _count(data['experienceYears']),
      hasTeam: data['hasTeam'] == true,
      hasCar: data['hasCar'] == true,
      salary: publicSalary,
      postedAt: date ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      discoverThumbUrl: thumb,
      isFavorite: saved,
      isLiked: liked,
      savedBy: saved ? [memberId!] : [],
      likedBy: liked ? [memberId!] : [],
      likeCount: _count(data['likeCount']),
      viewCount: _count(data['viewCount']),
    );
    return DiscoveryListing(
      kind: kind,
      id: id,
      title: title,
      description: description,
      governorate: governorate,
      category: category,
      image: thumb.isNotEmpty
          ? thumb
          : (imageList.isEmpty ? '' : imageList.first),
      price: price,
      date: date,
      service: service,
      saved: saved,
    );
  }
}

List<DiscoveryListing> mergeDiscoveryListings(
  Iterable<DiscoveryListing> current,
  Iterable<DiscoveryListing> more,
) {
  final unique = <String, DiscoveryListing>{
    for (final row in current) row.key: row,
  };
  for (final row in more) {
    unique[row.key] = row;
  }
  final result = unique.values.toList();
  result.sort((a, b) {
    final compare = (b.date?.millisecondsSinceEpoch ?? 0).compareTo(
      a.date?.millisecondsSinceEpoch ?? 0,
    );
    return compare != 0 ? compare : a.key.compareTo(b.key);
  });
  return result;
}
