import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../l10n/app_localizations.dart';

class FAQItem {
  final String question;
  final String answer;

  FAQItem({
    required this.question,
    required this.answer,
  });
}

class FAQPage extends StatefulWidget {
  final String? title;
  final String? content;

  const FAQPage({
    Key? key,
    this.title,
    this.content,
  }) : super(key: key);

  @override
  State<FAQPage> createState() => _FAQPageState();
}

class _FAQPageState extends State<FAQPage> {
  final List<FAQItem> _faqs = [];
  bool _isLoading = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: CustomAppBar(
        title: widget.title ?? l10n.frequentlyAskedQuestions,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : widget.title != null
              ? _buildSingleFAQ(l10n)
              : _buildFAQList(l10n),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadFAQs();
  }

  Widget _buildFAQItem(FAQItem faq, AppLocalizations l10n) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: ExpansionTile(
        title: Text(
          faq.question,
          style: AppTextStyles.bodyLarge.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Text(
              faq.answer,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
                height: 1.6,
              ),
            ),
          ),
        ],
        iconColor: AppColors.primary,
        collapsedIconColor: AppColors.textSecondary,
      ),
    );
  }

  Widget _buildFAQList(AppLocalizations l10n) {
    return Column(
      children: [
        // Search Bar
        Container(
          padding: const EdgeInsets.all(16),
          child: TextField(
            decoration: InputDecoration(
              hintText: l10n.searchFAQs,
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: AppColors.primary),
              ),
            ),
          ),
        ),

        // FAQ List
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _faqs.length,
            itemBuilder: (context, index) {
              final faq = _faqs[index];
              return _buildFAQItem(faq, l10n);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSingleFAQ(AppLocalizations l10n) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title!,
                  style: AppTextStyles.titleLarge.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  widget.content!,
                  style: AppTextStyles.bodyLarge.copyWith(
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                l10n.backToHelpCenter,
                style: AppTextStyles.bodyLarge.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _loadFAQs() {
    // Mock FAQ data - in real app, this would come from a service
    setState(() {
      _isLoading = true;
    });

    Future.delayed(const Duration(milliseconds: 500), () {
      setState(() {
        _faqs.addAll([
          FAQItem(
            question: 'How do I place an order?',
            answer:
                'To place an order, simply browse our products, add items to your cart, and proceed to checkout. You can pay with cash on delivery when your order arrives.',
          ),
          FAQItem(
            question: 'How can I track my order?',
            answer:
                'Once your order is shipped, you will receive a tracking number via email or SMS. You can use this number to track your package on our website or contact our customer service.',
          ),
          FAQItem(
            question: 'What payment methods do you accept?',
            answer:
                'We currently accept cash on delivery only. You can pay when your order is delivered to your doorstep.',
          ),
          FAQItem(
            question: 'How long does shipping take?',
            answer:
                'Standard shipping takes 3-5 business days. Express shipping is available for an additional fee and takes 1-2 business days.',
          ),
          FAQItem(
            question: 'Can I return or exchange items?',
            answer:
                'Yes, you can return items within 30 days of delivery. Items must be in original condition with tags attached. Contact our customer service to initiate a return.',
          ),
          FAQItem(
            question: 'How do I change my delivery address?',
            answer:
                'You can update your delivery address in your account settings or contact our customer service before your order is shipped.',
          ),
          FAQItem(
            question: 'What if my order is damaged?',
            answer:
                'If your order arrives damaged, please contact us immediately. We will arrange for a replacement or full refund.',
          ),
          FAQItem(
            question: 'Do you offer international shipping?',
            answer:
                'Currently, we only ship within the country. International shipping will be available soon.',
          ),
          FAQItem(
            question: 'How can I contact customer service?',
            answer:
                'You can reach us via phone at +1 (555) 123-4567 or email at support@ecommerce.com.',
          ),
          FAQItem(
            question: 'What are your business hours?',
            answer:
                'Our customer service is available 24/7. You can reach us anytime for assistance.',
          ),
        ]);
        _isLoading = false;
      });
    });
  }
}
