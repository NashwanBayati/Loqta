import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/models/payment_method.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../l10n/app_localizations.dart';

class AddEditPaymentMethodPage extends StatefulWidget {
  final PaymentMethod? paymentMethod;

  const AddEditPaymentMethodPage({Key? key, this.paymentMethod})
      : super(key: key);

  @override
  State<AddEditPaymentMethodPage> createState() =>
      _AddEditPaymentMethodPageState();
}

class CardNumberInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.length <= 4) {
      return newValue;
    }

    final buffer = StringBuffer();
    for (int i = 0; i < text.length; i++) {
      buffer.write(text[i]);
      final nonZeroIndex = i + 1;
      if (nonZeroIndex % 4 == 0 && nonZeroIndex != text.length) {
        buffer.write(' ');
      }
    }

    final string = buffer.toString();
    return newValue.copyWith(
      text: string,
      selection: TextSelection.collapsed(offset: string.length),
    );
  }
}

class _AddEditPaymentMethodPageState extends State<AddEditPaymentMethodPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _cardNumberController = TextEditingController();
  final _cardHolderNameController = TextEditingController();
  final _expiryMonthController = TextEditingController();
  final _expiryYearController = TextEditingController();
  final _cvvController = TextEditingController();
  final _bankNameController = TextEditingController();
  final _accountNumberController = TextEditingController();
  final _routingNumberController = TextEditingController();

  PaymentType _selectedType = PaymentType.creditCard;
  bool _isDefault = false;
  bool _isLoading = false;

  final List<PaymentType> _availableTypes = [
    PaymentType.creditCard,
    PaymentType.debitCard,
    PaymentType.paypal,
    PaymentType.applePay,
    PaymentType.googlePay,
    PaymentType.bankTransfer,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isEditing = widget.paymentMethod != null;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: CustomAppBar(
        title: isEditing ? l10n.editPaymentMethod : l10n.addNewPaymentMethod,
        actions: [
          if (isEditing)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _deletePaymentMethod(l10n),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Payment Method Type
              Text(
                l10n.paymentMethod,
                style: AppTextStyles.titleMedium.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<PaymentType>(
                value: _selectedType,
                decoration: InputDecoration(
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.primary),
                  ),
                  filled: true,
                  fillColor: Theme.of(context).cardColor,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                ),
                items: _availableTypes.map((type) {
                  return DropdownMenuItem(
                    value: type,
                    child: Text(_getPaymentMethodTypeName(type, l10n)),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedType = value!;
                  });
                },
                validator: (value) {
                  if (value == null) {
                    return l10n.pleaseSelectPaymentMethod;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),

              // Payment Method Title
              Text(
                l10n.paymentMethodTitle,
                style: AppTextStyles.titleMedium.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              CustomTextField(
                controller: _titleController,
                hint: l10n.paymentMethodTitleHint,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return l10n.pleaseEnterPaymentMethodTitle;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),

              // Card-specific fields
              if (_selectedType == PaymentType.creditCard ||
                  _selectedType == PaymentType.debitCard) ...[
                // Card Number
                Text(
                  l10n.cardNumber,
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                CustomTextField(
                  controller: _cardNumberController,
                  hint: l10n.cardNumberHint,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(16),
                    CardNumberInputFormatter(),
                  ],
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return l10n.pleaseEnterCardNumber;
                    }
                    if (value.replaceAll(' ', '').length < 16) {
                      return 'Please enter a valid card number';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 24),

                // Cardholder Name
                Text(
                  l10n.cardHolderName,
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                CustomTextField(
                  controller: _cardHolderNameController,
                  hint: l10n.cardHolderNameHint,
                  textCapitalization: TextCapitalization.words,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return l10n.pleaseEnterCardHolderName;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 24),

                // Expiry Date Row
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.expiryMonth,
                            style: AppTextStyles.titleMedium.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          CustomTextField(
                            controller: _expiryMonthController,
                            hint: 'MM',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(2),
                            ],
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return l10n.pleaseEnterExpiryMonth;
                              }
                              final month = int.tryParse(value);
                              if (month == null || month < 1 || month > 12) {
                                return 'Please enter a valid month';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.expiryYear,
                            style: AppTextStyles.titleMedium.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          CustomTextField(
                            controller: _expiryYearController,
                            hint: 'YYYY',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(4),
                            ],
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return l10n.pleaseEnterExpiryYear;
                              }
                              final year = int.tryParse(value);
                              if (year == null || year < DateTime.now().year) {
                                return 'Please enter a valid year';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.cvv,
                            style: AppTextStyles.titleMedium.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          CustomTextField(
                            controller: _cvvController,
                            hint: l10n.cvvHint,
                            keyboardType: TextInputType.number,
                            obscureText: true,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(4),
                            ],
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return l10n.pleaseEnterCvv;
                              }
                              if (value.length < 3) {
                                return 'Please enter a valid CVV';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],

              // Bank Transfer fields
              if (_selectedType == PaymentType.bankTransfer) ...[
                // Bank Name
                Text(
                  l10n.bankName,
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                CustomTextField(
                  controller: _bankNameController,
                  hint: l10n.bankNameHint,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return l10n.pleaseEnterBankName;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 24),

                // Account Number
                Text(
                  l10n.accountNumber,
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                CustomTextField(
                  controller: _accountNumberController,
                  hint: l10n.accountNumberHint,
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return l10n.pleaseEnterAccountNumber;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 24),

                // Routing Number
                Text(
                  l10n.routingNumber,
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                CustomTextField(
                  controller: _routingNumberController,
                  hint: l10n.routingNumberHint,
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return l10n.pleaseEnterRoutingNumber;
                    }
                    return null;
                  },
                ),
              ],

              const SizedBox(height: 24),

              // Set as Default Checkbox
              Row(
                children: [
                  Checkbox(
                    value: _isDefault,
                    onChanged: (value) {
                      setState(() {
                        _isDefault = value ?? false;
                      });
                    },
                    activeColor: AppColors.primary,
                  ),
                  Expanded(
                    child: Text(
                      l10n.setAsDefaultPayment,
                      style: AppTextStyles.bodyMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),

              // Save Button
              CustomButton(
                text: isEditing
                    ? l10n.updatePaymentMethod
                    : l10n.savePaymentMethod,
                onPressed: _isLoading ? null : _savePaymentMethod,
                width: double.infinity,
                height: 50,
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _cardNumberController.dispose();
    _cardHolderNameController.dispose();
    _expiryMonthController.dispose();
    _expiryYearController.dispose();
    _cvvController.dispose();
    _bankNameController.dispose();
    _accountNumberController.dispose();
    _routingNumberController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (widget.paymentMethod != null) {
      _populateFields();
    }
  }

  void _deletePaymentMethod(AppLocalizations l10n) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deletePaymentMethod),
        content: Text(l10n.deletePaymentMethodConfirmation),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context, true); // Return true to indicate deletion
            },
            child: Text(
              l10n.delete,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }

  String _getPaymentMethodTypeName(PaymentType type, AppLocalizations l10n) {
    switch (type) {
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
      case PaymentType.cashOnDelivery:
        return l10n.cashOnDelivery;
    }
  }

  void _populateFields() {
    final paymentMethod = widget.paymentMethod!;
    _titleController.text = paymentMethod.title;
    _cardNumberController.text = paymentMethod.cardNumber ?? '';
    _cardHolderNameController.text = paymentMethod.cardHolderName ?? '';
    _expiryMonthController.text = paymentMethod.expiryMonth ?? '';
    _expiryYearController.text = paymentMethod.expiryYear ?? '';
    _cvvController.text = paymentMethod.cvv ?? '';
    _bankNameController.text = paymentMethod.bankName ?? '';
    _accountNumberController.text = paymentMethod.accountNumber ?? '';
    _routingNumberController.text = paymentMethod.routingNumber ?? '';
    _selectedType = paymentMethod.type;
    _isDefault = paymentMethod.isDefault;
  }

  void _savePaymentMethod() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Simulate API call
      await Future.delayed(const Duration(seconds: 1));

      // Create payment method object (in real app, this would be saved to backend)
      // ignore: unused_local_variable
      final newPaymentMethod = PaymentMethod(
        id: widget.paymentMethod?.id ??
            DateTime.now().millisecondsSinceEpoch.toString(),
        type: _selectedType,
        title: _titleController.text.trim(),
        cardNumber: _cardNumberController.text.trim().isEmpty
            ? null
            : _cardNumberController.text.trim(),
        cardHolderName: _cardHolderNameController.text.trim().isEmpty
            ? null
            : _cardHolderNameController.text.trim(),
        expiryMonth: _expiryMonthController.text.trim().isEmpty
            ? null
            : _expiryMonthController.text.trim(),
        expiryYear: _expiryYearController.text.trim().isEmpty
            ? null
            : _expiryYearController.text.trim(),
        cvv: _cvvController.text.trim().isEmpty
            ? null
            : _cvvController.text.trim(),
        isDefault: _isDefault,
        bankName: _bankNameController.text.trim().isEmpty
            ? null
            : _bankNameController.text.trim(),
        accountNumber: _accountNumberController.text.trim().isEmpty
            ? null
            : _accountNumberController.text.trim(),
        routingNumber: _routingNumberController.text.trim().isEmpty
            ? null
            : _routingNumberController.text.trim(),
      );

      // In a real app, you would save this to your backend/database
      // For now, we'll just show a success message and go back

      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.paymentMethod != null
                  ? l10n.paymentMethodUpdated
                  : l10n.paymentMethodSaved,
            ),
            backgroundColor: AppColors.success,
          ),
        );

        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }
}
