import 'package:flutter/material.dart';
import 'loqta_colors.dart';

class LoqtaPriceText extends StatelessWidget {
  final String price;
  final double fontSize;
  final FontWeight fontWeight;

  const LoqtaPriceText({
    super.key,
    required this.price,
    this.fontSize = 18,
    this.fontWeight = FontWeight.bold,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      price,
      style: TextStyle(
        color: LoqtaColors.orange,
        fontWeight: fontWeight,
        fontSize: fontSize,
      ),
    );
  }
}
