import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/product.dart';
import '../../../../core/services/coin_service.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/widgets/listing_detail_widgets.dart';

class ProductDetailsPage extends StatelessWidget {
  const ProductDetailsPage({super.key, required this.product});
  final Product product;
  @override
  Widget build(BuildContext context) => MarketplaceListingPage(
    collection: 'products',
    id: product.id,
    ownerEdit: _edit,
    ownerBoost: _boost,
  );
  Future<void> _edit(BuildContext context, Map<String, dynamic> data) async {
    final title = TextEditingController(text: listingText(data['name']));
    final description = TextEditingController(
      text: listingText(data['description']),
    );
    final price = TextEditingController(text: '${data['price'] ?? ''}');
    final form = GlobalKey<FormState>();
    final agreed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(listingTr(c, 'تعديل المنتج', 'Edit product')),
        content: Form(
          key: form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: title,
                  decoration: InputDecoration(
                    labelText: listingTr(c, 'العنوان', 'Title'),
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? listingTr(c, 'حقل مطلوب', 'Required')
                      : null,
                ),
                TextFormField(
                  controller: description,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: listingTr(c, 'الوصف', 'Description'),
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? listingTr(c, 'حقل مطلوب', 'Required')
                      : null,
                ),
                TextFormField(
                  controller: price,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: listingTr(c, 'السعر', 'Price'),
                  ),
                  validator: (v) {
                    final p = double.tryParse(v ?? '');
                    return p == null || !p.isFinite || p <= 0
                        ? listingTr(c, 'سعر غير صحيح', 'Invalid price')
                        : null;
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(listingTr(c, 'إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(c, true);
            },
            child: Text(listingTr(c, 'حفظ', 'Save')),
          ),
        ],
      ),
    );
    final name = title.text.trim(),
        desc = description.text.trim(),
        amount = double.tryParse(price.text.trim());
    title.dispose();
    description.dispose();
    price.dispose();
    if (agreed != true || !context.mounted || amount == null) return;
    await FirebaseFirestore.instance
        .collection('products')
        .doc(product.id)
        .update({
          'name': name,
          'title': name,
          'description': desc,
          'price': amount,
          'locationSource': null,
          'locationLat': null,
          'locationLng': null,
          'updatedAt': FieldValue.serverTimestamp(),
        });
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            listingTr(context, 'تم تحديث الإعلان', 'Listing updated'),
          ),
        ),
      );
  }

  Future<void> _boost(BuildContext context, Map<String, dynamic> data) async {
    final auth = context.read<EnhancedAuthService>();
    if (auth.user == null || auth.isGuest) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(listingTr(c, 'ترويج الإعلان؟', 'Boost listing?')),
        content: Text(
          listingTr(
            c,
            'سيتم استخدام رصيد النقاط إذا كانت العملية متاحة.',
            'This uses your coin balance if the operation is available.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(listingTr(c, 'إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(listingTr(c, 'ترويج', 'Boost')),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final result = await context.read<CoinService>().boostProductPost(
      userId: auth.user!.uid,
      productId: product.id,
    );
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.success
                ? listingTr(context, 'تم الترويج', 'Boosted')
                : listingTr(context, 'تعذر الترويج', 'Boost unavailable'),
          ),
        ),
      );
  }
}
