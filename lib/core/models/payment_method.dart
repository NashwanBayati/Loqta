enum PaymentType {
  cashOnDelivery,
  creditCard,
  debitCard,
  paypal,
  applePay,
  googlePay,
  bankTransfer,
}

class PaymentMethod {
  final String id;
  final PaymentType type;
  final String title;
  final String? cardNumber;
  final String? cardHolderName;
  final String? expiryMonth;
  final String? expiryYear;
  final String? cvv;
  final bool isDefault;
  final String? bankName;
  final String? accountNumber;
  final String? routingNumber;

  const PaymentMethod({
    required this.id,
    required this.type,
    required this.title,
    this.cardNumber,
    this.cardHolderName,
    this.expiryMonth,
    this.expiryYear,
    this.cvv,
    this.isDefault = false,
    this.bankName,
    this.accountNumber,
    this.routingNumber,
  });

  PaymentMethod copyWith({
    String? id,
    PaymentType? type,
    String? title,
    String? cardNumber,
    String? cardHolderName,
    String? expiryMonth,
    String? expiryYear,
    String? cvv,
    bool? isDefault,
    String? bankName,
    String? accountNumber,
    String? routingNumber,
  }) {
    return PaymentMethod(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      cardNumber: cardNumber ?? this.cardNumber,
      cardHolderName: cardHolderName ?? this.cardHolderName,
      expiryMonth: expiryMonth ?? this.expiryMonth,
      expiryYear: expiryYear ?? this.expiryYear,
      cvv: cvv ?? this.cvv,
      isDefault: isDefault ?? this.isDefault,
      bankName: bankName ?? this.bankName,
      accountNumber: accountNumber ?? this.accountNumber,
      routingNumber: routingNumber ?? this.routingNumber,
    );
  }

  String get displayTitle {
    switch (type) {
      case PaymentType.cashOnDelivery:
        return 'Cash on Delivery';
      case PaymentType.creditCard:
        return cardNumber != null
            ? '**** **** **** ${cardNumber!.substring(cardNumber!.length - 4)}'
            : 'Credit Card';
      case PaymentType.debitCard:
        return cardNumber != null
            ? '**** **** **** ${cardNumber!.substring(cardNumber!.length - 4)}'
            : 'Debit Card';
      case PaymentType.paypal:
        return 'PayPal';
      case PaymentType.applePay:
        return 'Apple Pay';
      case PaymentType.googlePay:
        return 'Google Pay';
      case PaymentType.bankTransfer:
        return bankName ?? 'Bank Transfer';
    }
  }

  String get iconPath {
    switch (type) {
      case PaymentType.cashOnDelivery:
        return 'assets/icons/cash.png';
      case PaymentType.creditCard:
        return 'assets/icons/credit_card.png';
      case PaymentType.debitCard:
        return 'assets/icons/debit_card.png';
      case PaymentType.paypal:
        return 'assets/icons/paypal.png';
      case PaymentType.applePay:
        return 'assets/icons/apple_pay.png';
      case PaymentType.googlePay:
        return 'assets/icons/google_pay.png';
      case PaymentType.bankTransfer:
        return 'assets/icons/bank.png';
    }
  }

  @override
  String toString() {
    return 'PaymentMethod(id: $id, type: $type, title: $title, isDefault: $isDefault)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PaymentMethod && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
