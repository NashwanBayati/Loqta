import 'package:flutter/material.dart';

/// Explicit owner confirmation before the existing 30-coin transaction.
Future<bool> confirmPaidBoost(BuildContext context, {int? balance}) async {
  final ar = Localizations.localeOf(context).languageCode == 'ar';
  String tr(String a, String e) => ar ? a : e;
  return await showDialog<bool>(context: context, builder: (context) =>
    AlertDialog(
      title: Text(tr('تأكيد الترويج المدفوع','Confirm paid promotion')),
      content: Column(mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('سيتم خصم 30 عملة لترويج المنشور لمدة 24 ساعة.',
            '30 coins will be deducted to promote this listing for 24 hours.')),
          if (balance != null) ...[
            const SizedBox(height: 8),
            Text('${tr('الرصيد الظاهر','Current displayed balance')}: $balance'),
          ],
          const SizedBox(height: 8),
          Text(tr('الترويج المدفوع منفصل عن الاختيار التحريري.',
            'Paid promotion is separate from editorial picks.')),
        ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context,false),
          child: Text(tr('إلغاء','Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(context,true),
          child: Text(tr('تأكيد خصم 30 عملة','Confirm 30 coins'))),
      ],
    )) ?? false;
}
