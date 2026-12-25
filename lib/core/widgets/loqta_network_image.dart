import 'package:flutter/material.dart';

/// Network image with visible loading placeholder and graceful fallback.
/// Non-HTTP values (local paths, gs://) cannot load for other users, so
/// they immediately show the fallback instead of a black rectangle.
class LoqtaNetworkImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final int? cacheWidth;
  const LoqtaNetworkImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.cacheWidth = 520,
  });

  Widget _fallback(BuildContext context) => Container(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        alignment: Alignment.center,
        child: Icon(Icons.image_not_supported_outlined,
            color: Theme.of(context).colorScheme.onSurfaceVariant),
      );

  @override
  Widget build(BuildContext context) {
    final u = url.trim();
    if (!u.startsWith('http://') && !u.startsWith('https://')) {
      return _fallback(context);
    }
    return Image.network(
      u,
      fit: fit,
      cacheWidth: cacheWidth,
      filterQuality: FilterQuality.low,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return Container(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          alignment: Alignment.center,
          child: const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) => _fallback(context),
    );
  }
}

/// Approximate IQD per USD, only for price-filter buckets (not display).
const double kApproxIqdPerUsd = 1500;

double? priceInUsd(double amount, String currency) {
  if (amount <= 0) return null;
  return currency.toUpperCase() == 'IQD' ? amount / kApproxIqdPerUsd : amount;
}

/// Parse a free-text service salary (IQD) incl. Arabic-Indic digits.
double? parseSalaryIqdToUsd(String raw) {
  var s = raw.trim();
  if (s.isEmpty || s.contains('اتفاق')) return null;
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < arabic.length; i++) {
    s = s.replaceAll(arabic[i], '$i');
  }
  s = s.replaceAll(RegExp(r'[,،\s]'), '');
  final m = RegExp(r'\d+(\.\d+)?').firstMatch(s);
  if (m == null) return null;
  final v = double.tryParse(m.group(0)!);
  if (v == null || v <= 0) return null;
  // Small values are already USD-like; large values are IQD.
  return v >= 1000 ? v / kApproxIqdPerUsd : v;
}

/// Normalize Arabic/Latin text for search matching.
String normalizeSearchText(String input) {
  var s = input.toLowerCase().trim();
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < arabic.length; i++) {
    s = s.replaceAll(arabic[i], '$i');
  }
  s = s
      .replaceAll(RegExp(r'[ً-ٰٟ]'), '')
      .replaceAll('إ', 'ا')
      .replaceAll('أ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');
  return s;
}

bool matchesSearchQuery(String query, Iterable<String> fields) {
  final q = normalizeSearchText(query);
  if (q.isEmpty) return true;
  final hay = fields.map(normalizeSearchText).join(' ');
  return q.split(RegExp(r'\s+')).every((t) => hay.contains(t));
}
