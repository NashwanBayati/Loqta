import 'package:flutter/material.dart';

import '../../../../core/constants/iraq_governorates.dart';
import '../../../../core/models/discovery_filter.dart';
import '../../../../core/models/service_cv_data.dart';

class FiltersPage extends StatefulWidget {
  const FiltersPage({super.key, this.initial = const DiscoveryFilter()});
  final DiscoveryFilter initial;
  @override
  State<FiltersPage> createState() => _FiltersPageState();
}

class _FiltersPageState extends State<FiltersPage> {
  final _form = GlobalKey<FormState>();
  late DiscoveryKind _kind;
  late String _city, _category, _currency;
  late final TextEditingController _min, _max;
  String? _error;
  bool get _ar => Localizations.localeOf(context).languageCode == 'ar';
  String tr(String ar, String en) => _ar ? ar : en;
  @override
  void initState() {
    super.initState();
    final input = widget.initial;
    _kind = input.kind;
    _city = input.governorate;
    _category = input.category;
    _currency = input.currency;
    _min = TextEditingController(text: input.minPrice?.toString() ?? '');
    _max = TextEditingController(text: input.maxPrice?.toString() ?? '');
  }

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _apply() {
    final min = discoveryAmount(_min.text), max = discoveryAmount(_max.text);
    if ((_min.text.trim().isNotEmpty && min == null) ||
        (_max.text.trim().isNotEmpty && max == null)) {
      setState(
        () => _error = tr(
          'أدخل مبالغ صحيحة وغير سالبة.',
          'Enter valid, non-negative amounts.',
        ),
      );
      return;
    }
    if ((min != null || max != null) && _currency.isEmpty) {
      setState(
        () => _error = tr(
          'اختر عملة واحدة لمقارنة الأسعار.',
          'Select one currency to compare prices.',
        ),
      );
      return;
    }
    if (min != null && max != null && min > max) {
      setState(
        () => _error = tr(
          'الحد الأدنى أكبر من الحد الأعلى.',
          'Minimum exceeds maximum.',
        ),
      );
      return;
    }
    Navigator.pop(
      context,
      DiscoveryFilter(
        kind: _kind,
        governorate: _city,
        category: _category,
        currency: _currency,
        query: widget.initial.query,
        minPrice: min,
        maxPrice: max,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = <String, String>{
      if (_kind != DiscoveryKind.services)
        for (final item in discoveryProductCategories.entries)
          item.key: categoryLabel(item.key, _ar),
      if (_kind != DiscoveryKind.products)
        for (final key in serviceCategories.keys) key: key,
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('تصفية الإعلانات', 'Filter listings')),
        actions: [
          TextButton(
            onPressed: () => setState(() {
              _kind = DiscoveryKind.all;
              _city = '';
              _category = '';
              _currency = '';
              _min.clear();
              _max.clear();
              _error = null;
            }),
            child: Text(tr('مسح الكل', 'Clear all')),
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              DropdownButtonFormField<DiscoveryKind>(
                key: ValueKey('filter-kind-$_kind'),
                initialValue: _kind,
                decoration: InputDecoration(
                  labelText: tr('نوع الإعلان', 'Listing type'),
                ),
                isExpanded: true,
                items: [
                  DropdownMenuItem(
                    value: DiscoveryKind.all,
                    child: Text(tr('الكل', 'All')),
                  ),
                  DropdownMenuItem(
                    value: DiscoveryKind.products,
                    child: Text(tr('المنتجات', 'Products')),
                  ),
                  DropdownMenuItem(
                    value: DiscoveryKind.services,
                    child: Text(tr('الخدمات', 'Services')),
                  ),
                ],
                onChanged: (value) => setState(() {
                  _kind = value ?? DiscoveryKind.all;
                  _category = '';
                  if (_kind == DiscoveryKind.services) {
                    _min.clear();
                    _max.clear();
                  }
                }),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                key: ValueKey('filter-city-$_city'),
                initialValue: _city,
                decoration: InputDecoration(
                  labelText: tr('المحافظة', 'Governorate'),
                ),
                isExpanded: true,
                items: [
                  DropdownMenuItem(
                    value: '',
                    child: Text(tr('كل العراق', 'All Iraq')),
                  ),
                  for (final city in IraqGovernorates.all)
                    DropdownMenuItem(
                      value: city.nameEnglish,
                      child: Text(_ar ? city.nameArabic : city.nameEnglish),
                    ),
                ],
                onChanged: (value) => setState(() => _city = value ?? ''),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                key: ValueKey('category-$_kind-$_category'),
                initialValue: categories.containsKey(_category)
                    ? _category
                    : '',
                isExpanded: true,
                decoration: InputDecoration(labelText: tr('الفئة', 'Category')),
                items: [
                  DropdownMenuItem(
                    value: '',
                    child: Text(tr('كل الفئات', 'All categories')),
                  ),
                  for (final item in categories.entries)
                    DropdownMenuItem(
                      value: item.key,
                      child: Text(item.value, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) => setState(() => _category = value ?? ''),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                key: ValueKey('filter-currency-$_currency'),
                initialValue: _currency,
                decoration: InputDecoration(
                  labelText: tr('العملة', 'Currency'),
                ),
                items: [
                  DropdownMenuItem(
                    value: '',
                    child: Text(tr('كل العملات', 'All currencies')),
                  ),
                  DropdownMenuItem(
                    value: 'IQD',
                    child: Text(tr('دينار عراقي (د.ع)', 'Iraqi dinar (IQD)')),
                  ),
                  DropdownMenuItem(
                    value: 'USD',
                    child: Text(tr('دولار أمريكي (USD)', 'US dollar (USD)')),
                  ),
                ],
                isExpanded: true,
                onChanged: (value) => setState(() => _currency = value ?? ''),
              ),
              const SizedBox(height: 16),
              Text(
                tr('السعر (اختياري)', 'Price (optional)'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              TextFormField(
                key: const ValueKey('filter-min'),
                controller: _min,
                enabled: _kind != DiscoveryKind.services,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: tr('الحد الأدنى', 'Minimum'),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('filter-max'),
                controller: _max,
                enabled: _kind != DiscoveryKind.services,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: tr('الحد الأعلى', 'Maximum'),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                tr(
                  'نطاق السعر للمنتجات فقط. لا يتم تحويل العملات أو مقارنة مبالغ بلا عملة محددة. تُصفّى عملة الخدمات من الصفحات المحمّلة فقط لأن تسعيرها نصّي.',
                  'Price ranges apply to products only. Currencies are not converted. Service currency is filtered on loaded pages only because service pricing is free text.',
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 22),
              FilledButton(
                key: const ValueKey('filter-apply'),
                onPressed: _apply,
                child: Text(tr('تطبيق التصفية', 'Apply filters')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
