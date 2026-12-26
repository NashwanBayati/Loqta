import 'package:flutter/material.dart';

class FAQItem {
  const FAQItem({required this.question, required this.answer});
  final String question, answer;
}

class FAQPage extends StatefulWidget {
  const FAQPage({super.key, this.title, this.content});
  final String? title, content;
  @override
  State<FAQPage> createState() => _FAQPageState();
}

class _FAQPageState extends State<FAQPage> {
  String _query = '';
  bool get _ar => Localizations.localeOf(context).languageCode == 'ar';
  String tr(String ar, String en) => _ar ? ar : en;
  List<FAQItem> get items => [
    FAQItem(
      question: tr(
        'كيف أشتري منتجاً أو أطلب خدمة؟',
        'How do I buy an item or request a service?',
      ),
      answer: tr(
        'افتح الإعلان ثم راسل المعلن داخل التطبيق للاتفاق على السعر والمعاينة والاستلام. لقطة منصة إعلانات وليست متجراً؛ لا توجد سلة شراء أو دفع داخل التطبيق.',
        'Open the listing and message the seller to agree on price, inspection and collection. Loqta is a listings marketplace, not a store; it has no in-app checkout or payment.',
      ),
    ),
    FAQItem(
      question: tr(
        'هل يمكن التصفح بدون تسجيل؟',
        'Can I browse without an account?',
      ),
      answer: tr(
        'نعم. يمكنك تصفح الإعلانات العامة والبحث والتصفية كزائر. النشر والحفظ والمراسلة تتطلب حساباً مسجلاً.',
        'Yes. Browse and search public listings as a guest. Posting, saving and messaging require an account.',
      ),
    ),
    FAQItem(
      question: tr('كيف أنشر إعلاناً؟', 'How do I publish a listing?'),
      answer: tr(
        'اضغط انشر، اختر منتجاً أو خدمة، وأكمل تفاصيل الإعلان والمحافظة والسعر والصور. راجع الإعلان ثم أكد النشر.',
        'Tap Publish, choose a product or service, fill in listing details, governorate, price and photos, then review and confirm publication.',
      ),
    ),
    FAQItem(
      question: tr('كيف أحفظ إعلاناً؟', 'How do I save a listing?'),
      answer: tr(
        'بعد تسجيل الدخول اضغط رمز الحفظ على الإعلان، وستجده في المحفوظات.',
        'After sign-in, tap Save on the listing and find it in Saved.',
      ),
    ),
    FAQItem(
      question: tr(
        'ما المعلومات التي يراها الآخرون؟',
        'What can other people see?',
      ),
      answer: tr(
        'الإعلان العام يتضمن معلوماته والصور والمحافظة. لا تضف عنوان المنزل أو الهاتف أو المستندات الخاصة إلى الصور والوصف. التواصل داخل التطبيق.',
        'Listings include their details, photos and governorate. Do not include home addresses, phone numbers or private documents in photos or descriptions. Use in-app messaging.',
      ),
    ),
    FAQItem(
      question: tr(
        'كيف أتفق مع المعلن بأمان؟',
        'How do I deal safely with sellers?',
      ),
      answer: tr(
        'راجع الإعلان وعاين المنتج قبل الدفع. لا تحوّل أموالاً قبل التحقق والاتفاق، ولا تشارك رمز الدخول أو معلوماتك الحساسة. لا تقدم لقطة حالياً ضمان دفع أو استرداد.',
        'Inspect the item and verify the seller before paying. Do not send money before verification and agreement, or share sign-in codes or sensitive information. Loqta does not currently guarantee payment or refunds.',
      ),
    ),
    FAQItem(
      question: tr(
        'هل يوجد دعم مباشر أو إبلاغ؟',
        'Is live support or reporting available?',
      ),
      answer: tr(
        'يمكنك الإبلاغ عن الإعلان أو الحساب أو المحادثة من قائمة الخيارات، والحظر لإيقاف التواصل. يرسل البلاغ للمراجعة ولا يضمن إزالة فورية. لا نعرض أرقام دعم غير موثّقة.',
        'Report a listing, account, or conversation from its options; use block to stop contact. Reports are submitted for review, not guaranteed immediate removal. We do not display unverified support details.',
      ),
    ),
  ];
  @override
  Widget build(BuildContext context) {
    final results = items
        .where(
          (x) => ('${x.question} ${x.answer}').toLowerCase().contains(
            _query.toLowerCase().trim(),
          ),
        )
        .toList();
    final colors = Theme.of(context).colorScheme;
    final Widget content = widget.content != null
        ? SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Text(widget.content!),
          )
        : Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: tr('ابحث في المساعدة', 'Search help'),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: results.isEmpty
                    ? Center(
                        child: Text(
                          tr('لا توجد نتائج مطابقة.', 'No matching results.'),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        itemCount: results.length,
                        itemBuilder: (context, index) {
                          final item = results[index];
                          return Card(
                            child: ExpansionTile(
                              title: Text(
                                item.question,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Text(item.answer),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title ?? tr('المساعدة والأمان', 'Help and safety')),
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: content,
          ),
        ),
      ),
    );
  }
}
