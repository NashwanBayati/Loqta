import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../constants/iraq_governorates.dart';

String listingTr(BuildContext c, String ar, String en) =>
    Localizations.localeOf(c).languageCode == 'ar' ? ar : en;
String listingText(Object? value) => value is String ? value.trim() : '';
bool listingHttps(String value) {
  final u = Uri.tryParse(value);
  return u != null && u.scheme == 'https' && u.host.isNotEmpty;
}

String? listingPhoto(Object? value) {
  final v = listingText(value);
  return listingHttps(v) ? v : null;
}

/// The UI trusts only public data, never a private user document or a listing's claimed seller rating.
class PublicSeller {
  const PublicSeller({
    required this.name,
    this.photo,
    this.followers,
    this.rating,
    this.ratingCount,
  });
  final String name;
  final String? photo;
  final int? followers;
  final double? rating;
  final int? ratingCount;
  factory PublicSeller.fromData(Map<String, dynamic> data) {
    final count = data['sellerRatingCount'];
    final average = data['sellerRatingAvg'];
    final followers = data['followerCount'];
    final validCount = count is int && count > 0;
    final validRating = validCount &&
        average is num &&
        average.isFinite &&
        average >= 1 &&
        average <= 5;
    return PublicSeller(
      name: listingText(data['name']),
      photo: listingPhoto(data['profileImageUrl']),
      followers: followers is int && followers >= 0 ? followers : null,
      rating: validRating ? average.toDouble() : null,
      ratingCount: validRating ? count : null,
    );
  }
}

class ListingPresentation {
  const ListingPresentation({
    required this.title,
    required this.description,
    required this.price,
    required this.city,
    required this.images,
    required this.tags,
  });
  final String title, description, price, city;
  final List<String> images, tags;
  factory ListingPresentation.fromData(
    BuildContext context,
    Map<String, dynamic> data,
    bool service,
  ) {
    String tr(String ar, String en) => listingTr(context, ar, en);
    final price = data['price'];
    final currency = listingText(data['currency']);
    final priceText = service
        ? listingText(data['salary'])
        : price is num && price.isFinite && price >= 0
            ? '${NumberFormat('#,##0.##').format(price)}${currency == 'IQD' ? tr(' د.ع', ' IQD') : currency == 'USD' ? ' USD' : ''}'
            : '';
    final images = <String>{};
    final raw = data['images'] ?? data['imagePaths'];
    if (raw is List) {
      for (final item in raw) {
        final photo = listingPhoto(item);
        if (photo != null) images.add(photo);
      }
    }
    if (!service) {
      final main = listingPhoto(data['imageUrl']);
      if (main != null) images.add(main);
    }
    final tags = <String>[];
    if (!service) {
      final condition = listingText(data['condition']);
      if (condition.isNotEmpty)
        tags.add(
          condition == 'new'
              ? tr('جديد', 'New')
              : condition == 'used'
                  ? tr('مستعمل', 'Used')
                  : condition,
        );
      if (data['isInStock'] is bool)
        tags.add(
          data['isInStock'] == true
              ? tr('متوفر', 'Available')
              : tr('غير متوفر', 'Unavailable'),
        );
      final attrs = data['attributes'];
      if (attrs is Map) {
        final mode = attrs['listingMode'];
        if (mode == 'sell') tags.add(tr('للبيع', 'For sale'));
        if (mode == 'rent') tags.add(tr('للإيجار', 'For rent'));
        if (mode == 'both') tags.add(tr('بيع أو إيجار', 'Sale or rent'));
        if (attrs['deliveryMode'] == 'delivery_available')
          tags.add(tr('توصيل متاح', 'Delivery available'));
        if (attrs['deliveryMode'] == 'no_delivery')
          tags.add(tr('بدون توصيل', 'No delivery'));
        if (attrs['negotiable'] == true)
          tags.add(tr('قابل للتفاوض', 'Negotiable'));
      }
      for (final key in ['sizes', 'colors']) {
        final values = data[key];
        if (values is List) {
          final clean = values
              .whereType<String>()
              .where((s) => s.trim().isNotEmpty)
              .take(8)
              .join('، ');
          if (clean.isNotEmpty)
            tags.add(
              '${key == 'sizes' ? tr('القياسات', 'Sizes') : tr('الألوان', 'Colors')}: $clean',
            );
        }
      }
      for (final key in ['category', 'brand']) {
        final value = listingText(data[key]);
        if (value.isNotEmpty) tags.add(value);
      }
    } else {
      final experience = data['experienceYears'];
      if (experience is int && experience > 0)
        tags.add(tr('خبرة $experience سنة', '$experience years experience'));
      if (data['hasTeam'] == true) tags.add(tr('فريق عمل', 'Work team'));
      if (data['hasCar'] == true) tags.add(tr('سيارة', 'Car'));
    }
    final city = listingText(data['city']);
    return ListingPresentation(
      title: listingText(service ? data['title'] : data['name']).isNotEmpty
          ? listingText(service ? data['title'] : data['name'])
          : listingText(data['title']),
      description: listingText(data['description']),
      price: priceText,
      city: city.isEmpty
          ? ''
          : localizedIraqCity(
              city,
              arabic: Localizations.localeOf(context).languageCode == 'ar',
            ),
      images: images.take(12).toList(),
      tags: tags,
    );
  }
}

class ListingPanel extends StatelessWidget {
  const ListingPanel({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border.all(color: Theme.of(context).dividerColor),
          borderRadius: BorderRadius.circular(20),
        ),
        child: child,
      );
}

class ListingImage extends StatelessWidget {
  const ListingImage({super.key, required this.url});
  final String? url;
  @override
  Widget build(BuildContext context) => url == null
      ? const Center(child: Icon(Icons.image_not_supported_outlined, size: 42))
      : Image.network(
          url!,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) =>
              const Center(child: Icon(Icons.broken_image_outlined, size: 42)),
          loadingBuilder: (c, w, p) =>
              p == null ? w : const Center(child: CircularProgressIndicator()),
        );
}

class ListingGallery extends StatefulWidget {
  const ListingGallery({super.key, required this.images});
  final List<String> images;
  @override
  State<ListingGallery> createState() => _ListingGalleryState();
}

class _ListingGalleryState extends State<ListingGallery> {
  int index = 0;
  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: AspectRatio(
        aspectRatio: 1.45,
        child: ColoredBox(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (images.isEmpty)
                const ListingImage(url: null)
              else
                PageView.builder(
                  itemCount: images.length,
                  onPageChanged: (v) => setState(() => index = v),
                  itemBuilder: (c, i) => GestureDetector(
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (_) => Dialog(
                        child: InteractiveViewer(
                          child: ListingImage(url: images[i]),
                        ),
                      ),
                    ),
                    child: ListingImage(url: images[i]),
                  ),
                ),
              if (images.isNotEmpty)
                PositionedDirectional(
                  top: 10,
                  end: 10,
                  child: Chip(
                    label: Text(
                      '${index.clamp(0, images.length - 1) + 1} / ${images.length}',
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class ListingSummary extends StatelessWidget {
  const ListingSummary({super.key, required this.data});
  final ListingPresentation data;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListingPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            data.title.isEmpty
                ? listingTr(context, 'إعلان', 'Listing')
                : data.title,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            data.price.isEmpty
                ? listingTr(context, 'السعر غير محدد', 'Price not specified')
                : data.price,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (data.city.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Icon(Icons.location_on_outlined, size: 19),
                Text(data.city),
              ],
            ),
          ],
          if (data.tags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: data.tags.map((v) => Chip(label: Text(v))).toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class SellerIdentityCard extends StatelessWidget {
  const SellerIdentityCard({
    super.key,
    required this.seller,
    required this.onOpen,
    required this.status,
  });
  final PublicSeller? seller;
  final VoidCallback? onOpen;
  final String status;
  @override
  Widget build(BuildContext context) {
    final s = seller;
    return ListingPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 25,
                child: ClipOval(
                  child: SizedBox(
                    width: 50,
                    height: 50,
                    child: s?.photo == null
                        ? const Icon(Icons.person_outline)
                        : ListingImage(url: s!.photo),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s?.name.isNotEmpty == true ? s!.name : status,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    if (s?.rating != null)
                      Text(
                        '★ ${s!.rating!.toStringAsFixed(1)} (${s.ratingCount})',
                      ),
                    if (s?.followers != null)
                      Text(
                        '${s!.followers} ${listingTr(context, 'متابع', 'followers')}',
                      ),
                  ],
                ),
              ),
              if (onOpen != null)
                IconButton(
                  onPressed: onOpen,
                  tooltip: listingTr(context, 'الملف الشخصي', 'Seller profile'),
                  icon: const Icon(Icons.chevron_right),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            listingTr(
              context,
              'رقم الهاتف غير معروض. تواصل داخل التطبيق.',
              'Phone is not displayed. Use in-app chat.',
            ),
          ),
        ],
      ),
    );
  }
}
