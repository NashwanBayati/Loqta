import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/models/discovery_filter.dart';

String listingPriceLabel(DiscoveryPrice price, bool arabic) {
  if (price.byAgreement) return arabic ? 'السعر بالاتفاق' : 'By agreement';
  if (price.amount == null) return arabic ? 'السعر غير محدد' : 'Price not specified';
  final formatted = NumberFormat('#,##0.##', 'en').format(price.amount);
  final currency = price.currency;
  if (currency == 'IQD') return arabic ? '$formatted د.ع' : '$formatted IQD';
  if (currency == 'USD') return '$formatted USD';
  return arabic ? '$formatted (عملة غير محددة)' : '$formatted (currency unspecified)';
}
String listingConditionLabel(DiscoveryListing listing, bool arabic) {
  if (listing.kind == DiscoveryKind.services) return arabic ? 'خدمة' : 'Service';
  final condition = listing.product?.condition.toLowerCase();
  if (condition == 'new' || condition == 'جديد') return arabic ? 'جديد' : 'New';
  if (condition == 'used' || condition == 'مستعمل') return arabic ? 'مستعمل' : 'Used';
  if (condition == 'needs_repair' || condition == 'يحتاج صيانة') return arabic ? 'يحتاج صيانة' : 'Needs repair';
  return arabic ? 'منتج' : 'Product';
}

class DiscoverListingTile extends StatelessWidget {
  const DiscoverListingTile({super.key, required this.listing, required this.onOpen, required this.onSave, this.saving = false});
  final DiscoveryListing listing;
  final VoidCallback onOpen, onSave;
  final bool saving;
  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final card = dark ? const Color(0xFF1A2A30) : Colors.white;
    final outline = dark ? const Color(0xFF34464E) : const Color(0xFFDEE6E9);
    final price = dark ? const Color(0xFFFFB77A) : const Color(0xFFB34300);
    final border = BorderRadius.circular(14);
    final saveLabel = listing.saved ? (ar ? 'إزالة من المحفوظات' : 'Remove from saved') : (ar ? 'حفظ الإعلان' : 'Save listing');
    return Material(color: card, shape: RoundedRectangleBorder(borderRadius: border, side: BorderSide(color: outline)),
      clipBehavior: Clip.antiAlias, child: InkWell(onTap: onOpen, child: Padding(padding: const EdgeInsets.all(6), child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: Stack(fit: StackFit.expand, children: [
            ClipRRect(borderRadius: BorderRadius.circular(11), child: listing.image.isEmpty
              ? _placeholder(scheme, listing.kind)
              : Image.network(listing.image, fit: BoxFit.cover,
                  loadingBuilder: (context, child, progress) => progress == null ? child : _placeholder(scheme, listing.kind),
                  errorBuilder: (context, error, stack) => _placeholder(scheme, listing.kind))),
            PositionedDirectional(top: 4, end: 4, child: Material(color: card, borderRadius: BorderRadius.circular(10),
              child: IconButton(key: ValueKey('save-${listing.key}'), tooltip: saveLabel, onPressed: saving ? null : onSave,
                color: listing.saved ? const Color(0xFFF97316) : scheme.onSurface,
                icon: saving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(listing.saved ? Icons.favorite : Icons.favorite_border, size: 22)))),
          ])),
          Padding(padding: const EdgeInsets.fromLTRB(5, 6, 5, 3), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(listing.title, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800, color: scheme.onSurface)),
            const SizedBox(height: 4),
            Text(listingPriceLabel(listing.price, ar), maxLines: 2, overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(color: price, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('${publicGovernorateLabel(listing.governorate, ar)} • ${listingConditionLabel(listing, ar)}', maxLines: 2, overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          ])),
        ],
      ))));
  }
  Widget _placeholder(ColorScheme scheme, DiscoveryKind kind) => Container(color: scheme.surfaceContainerHighest,
    alignment: Alignment.center, child: Icon(kind == DiscoveryKind.services ? Icons.home_repair_service_outlined : Icons.image_outlined,
      size: 46, color: scheme.onSurfaceVariant));
}
