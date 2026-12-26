import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../features/product/presentation/pages/product_details_page.dart';
import '../../features/services/presentation/pages/service_details_page.dart';
import '../models/product.dart';
import '../models/service.dart';
import '../services/listing_links.dart';

/// Route that resolves the original app's public product/service details.
/// Never render a cached record until the server confirms it is still active.
class ExternalListingPage extends StatefulWidget {
  const ExternalListingPage({
    super.key,
    required this.link,
    this.fetch,
    this.productBuilder,
    this.serviceBuilder,
    this.clock,
  });

  final ListingLink link;
  final Future<Map<String, dynamic>?> Function(ListingLink)? fetch;
  final Widget Function(Product)? productBuilder;
  final Widget Function(Service)? serviceBuilder;
  final DateTime Function()? clock;

  @override
  State<ExternalListingPage> createState() => _ExternalListingPageState();
}

class _ExternalListingPageState extends State<ExternalListingPage> {
  late Future<Object?> _future;
  Timer? _expiryTimer;

  DateTime get _now => widget.clock?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>?> _serverFetch(ListingLink link) async {
    final snap = await FirebaseFirestore.instance
        .collection(link.collection)
        .doc(link.id)
        .get(const GetOptions(source: Source.server));
    return snap.data();
  }

  Future<Object?> _load() async {
    _expiryTimer?.cancel();
    _expiryTimer = null;
    Map<String, dynamic>? raw;
    try {
      raw = await (widget.fetch ?? _serverFetch)(widget.link)
          .timeout(const Duration(seconds: 12));
    } on FirebaseException catch (error) {
      // Treat unreadable or removed listings as unavailable; do not reveal
      // private existence or leave stale details visible.
      if (error.code == 'permission-denied' || error.code == 'not-found') {
        return null;
      }
      rethrow;
    }
    if (raw == null || !isPublicListing(widget.link, raw, now: _now)) {
      return null;
    }
    // A few older service documents do not duplicate their Firestore ID.
    // Always use the actual path and reject a conflicting embedded ID above.
    final mapped = <String, dynamic>{...raw, 'id': widget.link.id};
    final Object listing;
    try {
      listing = widget.link.isService
          ? Service.fromJson(mapped)
          : Product.fromJson(mapped);
    } catch (_) {
      // Malformed legacy documents should never crash navigation or show the
      // wrong listing/zero values as if they were real.
      return null;
    }
    final expiry = listingExpiry(raw['expiresAt']);
    if (expiry != null && mounted) {
      final duration = expiry.difference(_now);
      if (duration <= Duration.zero) return null;
      // Long durations are tested again when this route is opened/refreshed.
      // Avoid JavaScript timers exceeding the signed 32-bit delay limit.
      if (duration <= const Duration(days: 20)) {
        _expiryTimer = Timer(duration, () {
          if (mounted)
            setState(() {
              _future = Future<Object?>.value(null);
            });
        });
      }
    }
    return listing;
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Object?>(
        future: _future,
        builder: (context, snap) {
          final ar = Localizations.localeOf(context).languageCode == 'ar';
          if (snap.connectionState != ConnectionState.done) {
            return Scaffold(
              appBar:
                  AppBar(title: Text(ar ? 'تحميل الإعلان' : 'Loading listing')),
              body: const Center(child: CircularProgressIndicator()),
            );
          }
          if (snap.hasError) {
            return UnavailableListingPage(
              temporary: true,
              onRetry: () => setState(() {
                _future = _load();
              }),
            );
          }
          final data = snap.data;
          if (data is Product) {
            return widget.productBuilder?.call(data) ??
                ProductDetailsPage(product: data);
          }
          if (data is Service) {
            return widget.serviceBuilder?.call(data) ??
                ServiceDetailsPage(service: data);
          }
          return const UnavailableListingPage();
        },
      );
}

class UnavailableListingPage extends StatelessWidget {
  const UnavailableListingPage({
    super.key,
    this.invalidLink = false,
    this.temporary = false,
    this.onRetry,
  });

  final bool invalidLink, temporary;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    String tr(String a, String e) => ar ? a : e;
    final title = temporary
        ? tr(
            'تعذر تحميل الإعلان حالياً', 'Could not load the listing right now')
        : tr('الإعلان غير متاح', 'Listing unavailable');
    final message = temporary
        ? tr('تأكد من اتصالك وحاول مرة أخرى.',
            'Check your connection and try again.')
        : invalidLink
            ? tr('رابط الإعلان غير صحيح.', 'This listing link is invalid.')
            : tr('ربما تم حذف الإعلان أو انتهت صلاحيته.',
                'This listing may have been deleted or expired.');
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.info_outline,
                  size: 52, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 16),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              if (onRetry != null)
                FilledButton(
                    onPressed: onRetry,
                    child: Text(tr('إعادة المحاولة', 'Try again'))),
              OutlinedButton(
                onPressed: () =>
                    Navigator.of(context).popUntil((route) => route.isFirst),
                child: Text(tr('العودة للرئيسية', 'Back to home')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
