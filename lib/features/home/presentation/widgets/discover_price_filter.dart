import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/models/product.dart';
import '../../../../core/models/service.dart';

enum DiscoverCurrency { iqd, usd }

extension DiscoverCurrencyCode on DiscoverCurrency {
  String get code => name.toUpperCase();
}

/// Accept exact, non-negative amounts only. Arabic-Indic/Persian digits and
/// standard grouping separators are supported; a range or free-form salary
/// must never be treated as a single number by stripping punctuation.
double? parseDiscoverAmount(String raw) {
  var text = raw.trim();
  const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
  const persianDigits = '۰۱۲۳۴۵۶۷۸۹';
  for (var i = 0; i < 10; i++) {
    text = text
        .replaceAll(arabicDigits[i], '$i')
        .replaceAll(persianDigits[i], '$i');
  }
  text = text.replaceAll('٫', '.').replaceAll('٬', ',');
  if (!RegExp(r'^(?:[0-9]+|[0-9]{1,3}(?:,[0-9]{3})+)(?:\.[0-9]+)?$')
      .hasMatch(text)) {
    return null;
  }
  final value = double.tryParse(text.replaceAll(',', ''));
  return value != null && value.isFinite && value >= 0 ? value : null;
}

String formatDiscoverAmount(num amount) {
  if (!amount.isFinite) return '—';
  return NumberFormat('#,##0.##', 'en_US').format(amount);
}

/// The service form's numeric input is labelled IQD. Old listings may also
/// explicitly include USD or IQD in their salary text. Do not compare a
/// negotiable, missing or ambiguous amount against numeric bounds.
({DiscoverCurrency currency, double amount})? discoverListingPrice(
    Object listing) {
  if (listing is Product) {
    final currency = switch (listing.currency.trim().toUpperCase()) {
      'IQD' => DiscoverCurrency.iqd,
      'USD' => DiscoverCurrency.usd,
      _ => null,
    };
    if (currency == null || !listing.price.isFinite || listing.price < 0)
      return null;
    return (currency: currency, amount: listing.price);
  }
  if (listing is! Service) return null;
  var text = listing.salary.trim();
  if (text.isEmpty) return null;
  var currency = DiscoverCurrency.iqd;
  final usd = RegExp(r'(^\s*(USD|\$|دولار)\s*|\s*(USD|\$|دولار)\s*$)',
      caseSensitive: false);
  final iqd = RegExp(
      r'(^\s*(IQD|د\.?\s*ع\.?|دينار(?: عراقي)?)\s*|\s*(IQD|د\.?\s*ع\.?|دينار(?: عراقي)?)\s*$)',
      caseSensitive: false);
  if (usd.hasMatch(text)) {
    currency = DiscoverCurrency.usd;
    text = text.replaceAll(usd, '').trim();
  } else {
    text = text.replaceAll(iqd, '').trim();
  }
  final amount = parseDiscoverAmount(text);
  return amount == null ? null : (currency: currency, amount: amount);
}

class DiscoverPriceRange {
  const DiscoverPriceRange(
      {required this.currency, this.minimum, this.maximum});
  final DiscoverCurrency currency;
  final double? minimum, maximum;

  bool matches(Object listing) {
    final price = discoverListingPrice(listing);
    if (price == null || price.currency != currency) return false;
    return (minimum == null || price.amount >= minimum!) &&
        (maximum == null || price.amount <= maximum!);
  }
}

/// One explicit currency at a time; no arbitrary conversion or salary guesses.
class DiscoverPriceFilter extends StatelessWidget {
  const DiscoverPriceFilter(
      {super.key, required this.value, required this.onChanged});
  final DiscoverPriceRange? value;
  final ValueChanged<DiscoverPriceRange?> onChanged;

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final label = ar ? 'السعر' : 'Price';
    final active = value;
    return OutlinedButton.icon(
      key: const ValueKey('discover-price-filter'),
      onPressed: () async {
        final selected = await showModalBottomSheet<_PriceFilterResult>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => _PriceFilterSheet(initial: active),
        );
        if (context.mounted && selected != null) onChanged(selected.range);
      },
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        visualDensity: VisualDensity.compact,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      icon: const Icon(Icons.payments_outlined, size: 14),
      label: Text(active == null ? label : '$label: ${active.currency.code}',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

class _PriceFilterResult {
  const _PriceFilterResult(this.range);
  final DiscoverPriceRange? range;
}

class _PriceFilterSheet extends StatefulWidget {
  const _PriceFilterSheet({this.initial});
  final DiscoverPriceRange? initial;

  @override
  State<_PriceFilterSheet> createState() => _PriceFilterSheetState();
}

class _PriceFilterSheetState extends State<_PriceFilterSheet> {
  final _form = GlobalKey<FormState>();
  late DiscoverCurrency _currency =
      widget.initial?.currency ?? DiscoverCurrency.iqd;
  late final _min = TextEditingController(
      text: widget.initial?.minimum == null
          ? ''
          : formatDiscoverAmount(widget.initial!.minimum!));
  late final _max = TextEditingController(
      text: widget.initial?.maximum == null
          ? ''
          : formatDiscoverAmount(widget.initial!.maximum!));

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    String tr(String arabic, String english) => ar ? arabic : english;
    String? validate(String? value) {
      if (value == null || value.trim().isEmpty) return null;
      return parseDiscoverAmount(value) == null
          ? tr('أدخل مبلغاً صحيحاً', 'Enter a valid amount')
          : null;
    }

    return SafeArea(
        child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tr('تصفية السعر', 'Filter by price'),
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(tr(
                  'اختر عملة واحدة. المنتجات والخدمات بدون سعر رقمي لا تدخل في التصفية.',
                  'Choose one currency. Listings without a numeric price are excluded when filtering.')),
              const SizedBox(height: 12),
              DropdownButtonFormField<DiscoverCurrency>(
                key: const ValueKey('discover-price-currency'),
                initialValue: _currency,
                isExpanded: true,
                decoration:
                    InputDecoration(labelText: tr('العملة', 'Currency')),
                items: [
                  DropdownMenuItem(
                      value: DiscoverCurrency.iqd,
                      child: Text(
                          tr('الدينار العراقي (IQD)', 'Iraqi dinar (IQD)'))),
                  DropdownMenuItem(
                      value: DiscoverCurrency.usd,
                      child: Text(
                          tr('الدولار الأمريكي (USD)', 'US dollar (USD)'))),
                ],
                onChanged: (v) {
                  if (v == null || v == _currency) return;
                  // Bounds are expressed in the old currency, so never reuse them.
                  setState(() {
                    _currency = v;
                    _min.clear();
                    _max.clear();
                  });
                },
              ),
              const SizedBox(height: 8),
              TextFormField(
                key: const ValueKey('discover-price-min'),
                controller: _min,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                    labelText:
                        tr('الحد الأدنى (اختياري)', 'Minimum (optional)'),
                    suffixText: _currency.code),
                validator: validate,
              ),
              const SizedBox(height: 8),
              TextFormField(
                key: const ValueKey('discover-price-max'),
                controller: _max,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                    labelText:
                        tr('الحد الأعلى (اختياري)', 'Maximum (optional)'),
                    suffixText: _currency.code),
                validator: (value) {
                  final error = validate(value);
                  if (error != null) return error;
                  final min = parseDiscoverAmount(_min.text);
                  final max = parseDiscoverAmount(value ?? '');
                  if (min != null && max != null && max < min) {
                    return tr('الحد الأعلى أقل من الحد الأدنى',
                        'Maximum is less than minimum');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const ValueKey('discover-price-apply'),
                onPressed: () {
                  if (!_form.currentState!.validate()) return;
                  Navigator.pop(
                      context,
                      _PriceFilterResult(DiscoverPriceRange(
                        currency: _currency,
                        minimum: parseDiscoverAmount(_min.text),
                        maximum: parseDiscoverAmount(_max.text),
                      )));
                },
                child: Text(tr('تطبيق', 'Apply')),
              ),
              TextButton(
                key: const ValueKey('discover-price-clear'),
                onPressed: () =>
                    Navigator.pop(context, const _PriceFilterResult(null)),
                child: Text(tr('إلغاء تصفية السعر', 'Clear price filter')),
              ),
            ],
          )),
    ));
  }
}
