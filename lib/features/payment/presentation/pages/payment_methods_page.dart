import 'package:flutter/material.dart';

import '../../../../core/models/payment_method.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../l10n/app_localizations.dart';
import 'add_edit_payment_method_page.dart';

class PaymentMethodsPage extends StatefulWidget {
  const PaymentMethodsPage({Key? key}) : super(key: key);

  @override
  State<PaymentMethodsPage> createState() => _PaymentMethodsPageState();
}

class _PaymentMethodsPageState extends State<PaymentMethodsPage> {
  List<PaymentMethod> _paymentMethods = [];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: CustomAppBar(
        title: l10n.paymentMethods,
        // actions: [
        //   IconButton(
        //     icon: const Icon(Icons.add),
        //     onPressed: () => _navigateToAddEditPaymentMethod(),
        //   ),
        // ],
      ),
      body: _paymentMethods.isEmpty
          ? _buildEmptyState(l10n)
          : _buildPaymentMethodsList(l10n),
      // floatingActionButton: FloatingActionButton(
      //   onPressed: () => _navigateToAddEditPaymentMethod(),
      //   backgroundColor: AppColors.primary,
      //   child: const Icon(Icons.add, color: AppColors.white),
      // ),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadPaymentMethods();
  }

  Widget _buildEmptyState(AppLocalizations l10n) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.payment_outlined,
              size: 80,
              color: AppColors.textSecondary.withOpacity(0.5),
            ),
            const SizedBox(height: 24),
            Text(
              l10n.noPaymentMethods,
              style: AppTextStyles.headlineSmall.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.noPaymentMethodsMessage,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            CustomButton(
              text: l10n.addYourFirstPaymentMethod,
              onPressed: () => _navigateToAddEditPaymentMethod(),
              width: 200,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentMethodCard(
      PaymentMethod paymentMethod, AppLocalizations l10n) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: paymentMethod.isDefault ? AppColors.primary : AppColors.border,
          width: paymentMethod.isDefault ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with title and default badge
            Row(
              children: [
                // Payment method icon
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    _getPaymentMethodIcon(paymentMethod.type),
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        paymentMethod.title,
                        style: AppTextStyles.titleMedium.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        _getPaymentMethodTypeName(paymentMethod.type, l10n),
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (paymentMethod.isDefault)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    width: 120,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      l10n.defaultPaymentMethod,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 10,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            // Payment method details
            if (paymentMethod.type == PaymentType.creditCard ||
                paymentMethod.type == PaymentType.debitCard) ...[
              Text(
                paymentMethod.displayTitle,
                style: AppTextStyles.bodyMedium.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                paymentMethod.cardHolderName ?? '',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Expires ${paymentMethod.expiryMonth}/${paymentMethod.expiryYear}',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ] else if (paymentMethod.type == PaymentType.bankTransfer) ...[
              Text(
                paymentMethod.bankName ?? '',
                style: AppTextStyles.bodyMedium.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Account: ****${paymentMethod.accountNumber?.substring(paymentMethod.accountNumber!.length - 4) ?? ''}',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ] else ...[
              Text(
                _getPaymentMethodDescription(paymentMethod.type, l10n),
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
            // const SizedBox(height: 16),
            // Action buttons
            // Row(
            //   children: [
            //     Expanded(
            //       child: CustomButton(
            //         text: l10n.editPaymentMethod,
            //         onPressed: () => _navigateToAddEditPaymentMethod(
            //             paymentMethod: paymentMethod),
            //         type: ButtonType.outline,
            //         height: 40,
            //       ),
            //     ),
            //     const SizedBox(width: 12),
            //     if (!paymentMethod.isDefault)
            //       Expanded(
            //         child: CustomButton(
            //           text: l10n.makeDefaultPayment,
            //           onPressed: () => _setAsDefault(paymentMethod),
            //           height: 40,
            //         ),
            //       ),
            //     const SizedBox(width: 12),
            //     IconButton(
            //       onPressed: () => _deletePaymentMethod(paymentMethod, l10n),
            //       icon: const Icon(
            //         Icons.delete_outline,
            //         color: AppColors.error,
            //       ),
            //     ),
            //   ],
            // ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentMethodsList(AppLocalizations l10n) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _paymentMethods.length,
      itemBuilder: (context, index) {
        final paymentMethod = _paymentMethods[index];
        return _buildPaymentMethodCard(paymentMethod, l10n);
      },
    );
  }

  String _getPaymentMethodDescription(PaymentType type, AppLocalizations l10n) {
    switch (type) {
      case PaymentType.cashOnDelivery:
        return 'Pay with cash when your order is delivered';
      case PaymentType.paypal:
        return 'Pay securely with your PayPal account';
      case PaymentType.applePay:
        return 'Pay with Touch ID or Face ID';
      case PaymentType.googlePay:
        return 'Pay with your Google account';
      default:
        return '';
    }
  }

  IconData _getPaymentMethodIcon(PaymentType type) {
    switch (type) {
      case PaymentType.cashOnDelivery:
        return Icons.money;
      case PaymentType.creditCard:
      case PaymentType.debitCard:
        return Icons.credit_card;
      case PaymentType.paypal:
        return Icons.payment;
      case PaymentType.applePay:
        return Icons.apple;
      case PaymentType.googlePay:
        return Icons.g_mobiledata;
      case PaymentType.bankTransfer:
        return Icons.account_balance;
    }
  }

  String _getPaymentMethodTypeName(PaymentType type, AppLocalizations l10n) {
    switch (type) {
      case PaymentType.cashOnDelivery:
        return l10n.cashOnDelivery;
      case PaymentType.creditCard:
        return l10n.creditCard;
      case PaymentType.debitCard:
        return l10n.debitCard;
      case PaymentType.paypal:
        return l10n.paypal;
      case PaymentType.applePay:
        return l10n.applePay;
      case PaymentType.googlePay:
        return l10n.googlePay;
      case PaymentType.bankTransfer:
        return l10n.bankTransfer;
    }
  }

  void _loadPaymentMethods() {
    // Mock payment methods - in real app, this would come from a service
    setState(() {
      _paymentMethods = [
        const PaymentMethod(
          id: '1',
          type: PaymentType.cashOnDelivery,
          title: 'Cash on Delivery',
          isDefault: true,
        ),
        // const PaymentMethod(
        //   id: '2',
        //   type: PaymentType.creditCard,
        //   title: 'My Visa Card',
        //   cardNumber: '1234567890123456',
        //   cardHolderName: 'John Doe',
        //   expiryMonth: '12',
        //   expiryYear: '2025',
        //   cvv: '123',
        //   isDefault: false,
        // ),
      ];
    });
  }

  void _navigateToAddEditPaymentMethod({PaymentMethod? paymentMethod}) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            AddEditPaymentMethodPage(paymentMethod: paymentMethod),
      ),
    );

    if (result != null) {
      _loadPaymentMethods();
    }
  }
}
