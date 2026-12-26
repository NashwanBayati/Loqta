import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/listing_links.dart';

/// Open the external composer, never post on a user's behalf. Share previews
/// are provided by the canonical URL's server-rendered Open Graph metadata.
class ListingShareSheet extends StatelessWidget {
  const ListingShareSheet({
    super.key,
    required this.link,
    required this.title,
    required this.price,
    required this.city,
    this.linksEnabled = publicListingLinksEnabled,
    this.launch,
    this.copy,
  });

  final ListingLink link;
  final String title, price, city;
  final bool linksEnabled;
  final Future<bool> Function(Uri)? launch;
  final Future<void> Function(String)? copy;

  static Future<void> show(
    BuildContext context, {
    required ListingLink? link,
    required String title,
    required String price,
    required String city,
  }) async {
    if (link == null) {
      final ar = Localizations.localeOf(context).languageCode == 'ar';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ar
            ? 'لا يمكن مشاركة هذا الإعلان'
            : 'This listing cannot be shared'),
      ));
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (_) =>
          ListingShareSheet(link: link, title: title, price: price, city: city),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    String tr(String a, String e) => ar ? a : e;
    final text = listingShareText(
        link: link,
        title: title,
        price: price,
        city: city,
        arabic: ar,
        includeLink: linksEnabled);
    // Capture the route's messenger before dismissing the modal.
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    Future<void> open(Uri uri) async {
      bool ok = false;
      try {
        ok = await (launch?.call(uri) ??
            launchUrl(uri, webOnlyWindowName: '_blank'));
      } catch (_) {
        // Retain a copy option when no external handler is available.
      }
      if (!context.mounted) return;
      if (ok) {
        navigator.pop();
      } else {
        messenger.showSnackBar(SnackBar(
          content: Text(tr('تعذر فتح المشاركة، يمكنك نسخ الرابط.',
              'Could not open sharing. You can copy the link.')),
        ));
      }
    }

    Future<void> copyValue(String value) async {
      try {
        await (copy?.call(value) ??
            Clipboard.setData(ClipboardData(text: value)));
        if (!context.mounted) return;
        navigator.pop();
        messenger
            .showSnackBar(SnackBar(content: Text(tr('تم النسخ', 'Copied'))));
      } catch (_) {
        if (!context.mounted) return;
        messenger.showSnackBar(
            SnackBar(content: Text(tr('تعذر النسخ', 'Could not copy'))));
      }
    }

    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(context).dividerColor,
                    borderRadius: BorderRadius.circular(4),
                  )),
              const SizedBox(height: 16),
              Text(
                  link.isService
                      ? tr('مشاركة الخدمة', 'Share Service')
                      : tr('مشاركة المنتج', 'Share Product'),
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              if (!linksEnabled)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Text(
                    tr('روابط الإعلانات المباشرة قيد التجهيز. يمكنك نسخ التفاصيل فقط الآن.',
                        'Direct listing links are being prepared. You can copy the details for now.'),
                    textAlign: TextAlign.center,
                  ),
                ),
              if (linksEnabled)
                ListTile(
                  key: const ValueKey('listing-share-copy-link'),
                  leading: const Icon(Icons.link),
                  title: Text(tr('نسخ الرابط', 'Copy Link')),
                  onTap: () => copyValue(link.uri.toString()),
                ),
              ListTile(
                key: const ValueKey('listing-share-copy-details'),
                leading: const Icon(Icons.copy),
                title: Text(linksEnabled
                    ? tr('نسخ تفاصيل الإعلان والرابط',
                        'Copy listing details and link')
                    : tr('نسخ تفاصيل الإعلان', 'Copy listing details')),
                onTap: () => copyValue(text),
              ),
              if (linksEnabled)
                ListTile(
                  key: const ValueKey('listing-share-facebook'),
                  leading: const Icon(Icons.facebook),
                  title: Text(tr('مشاركة على Facebook', 'Share on Facebook')),
                  onTap: () => open(listingFacebookUrl(link)),
                ),
              if (linksEnabled)
                ListTile(
                  key: const ValueKey('listing-share-whatsapp'),
                  leading: const Icon(Icons.chat),
                  title: Text(tr('مشاركة على WhatsApp', 'Share on WhatsApp')),
                  onTap: () => open(listingWhatsAppUrl(text)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
