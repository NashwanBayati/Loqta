import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../l10n/app_localizations.dart';
import 'checkout_page.dart';

class PaymentSelectionPage extends StatefulWidget {
  const PaymentSelectionPage({Key? key}) : super(key: key);

  @override
  State<PaymentSelectionPage> createState() => _PaymentSelectionPageState();
}

class _PaymentSelectionPageState extends State<PaymentSelectionPage> {
  List<PaymentMethod> _paymentMethods = [];
  PaymentMethod? _selectedPaymentMethod;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: CustomAppBar(
        title: l10n.selectPaymentMethod,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _paymentMethods.length,
              itemBuilder: (context, index) {
                final paymentMethod = _paymentMethods[index];
                return _buildPaymentMethodCard(paymentMethod, l10n);
              },
            ),
          ),

          // Select Button
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              border: Border(
                top: BorderSide(color: AppColors.border),
              ),
            ),
            child: CustomButton(
              text: l10n.selectPaymentMethod,
              onPressed:
                  _selectedPaymentMethod != null ? _selectPaymentMethod : null,
              width: double.infinity,
            ),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadPaymentMethods();
  }

  Widget _buildPaymentMethodCard(
      PaymentMethod paymentMethod, AppLocalizations l10n) {
    final isSelected = _selectedPaymentMethod?.id == paymentMethod.id;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? AppColors.primary : AppColors.border,
          width: isSelected ? 2 : 1,
        ),
      ),
      child: RadioListTile<PaymentMethod>(
        value: paymentMethod,
        groupValue: _selectedPaymentMethod,
        onChanged: (value) {
          setState(() {
            _selectedPaymentMethod = value;
          });
        },
        title: Row(
          children: [
            _getPaymentIcon(paymentMethod.type),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    paymentMethod.displayName,
                    style: AppTextStyles.bodyLarge.copyWith(
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).textTheme.bodyMedium?.color,
                    ),
                  ),
                  Text(
                    paymentMethod.details,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (paymentMethod.isDefault)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  l10n.defaultPayment,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        secondary: null,
        activeColor: AppColors.primary,
      ),
    );
  }

  Widget _getPaymentIcon(PaymentType type) {
    switch (type) {
      case PaymentType.card:
        return Container(
          width: 40,
          height: 24,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(4),
          ),
          child: const Icon(
            Icons.credit_card,
            color: AppColors.white,
            size: 16,
          ),
        );
      case PaymentType.wallet:
        return Container(
          width: 40,
          height: 24,
          decoration: BoxDecoration(
            color: AppColors.success,
            borderRadius: BorderRadius.circular(4),
          ),
          child: const Icon(
            Icons.account_balance_wallet,
            color: AppColors.white,
            size: 16,
          ),
        );
      case PaymentType.cash:
        return Container(
          width: 40,
          height: 24,
          decoration: BoxDecoration(
            color: AppColors.warning,
            borderRadius: BorderRadius.circular(4),
          ),
          child: const Icon(
            Icons.money,
            color: AppColors.white,
            size: 16,
          ),
        );
    }
  }

  void _loadPaymentMethods() {
    // Only cash on delivery available
    setState(() {
      _paymentMethods = [
        PaymentMethod(
          id: '1',
          type: PaymentType.cash,
          displayName: 'Cash on Delivery',
          details: 'Pay when you receive your order',
          isDefault: true,
        ),
      ];
      _selectedPaymentMethod = _paymentMethods.first;
    });
  }

  void _selectPaymentMethod() {
    if (_selectedPaymentMethod != null) {
      Navigator.pop(context, _selectedPaymentMethod);
    }
  }
}
