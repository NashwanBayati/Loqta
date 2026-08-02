import 'package:flutter/material.dart';
import 'loqta_colors.dart';

class LoqtaIcon extends StatelessWidget {
  final IconData icon;
  final bool isPrimary; // true: orange, false: blue
  final double size;

  const LoqtaIcon({
    super.key,
    required this.icon,
    this.isPrimary = false,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) {
    return Icon(
      icon,
      color: isPrimary ? LoqtaColors.orange : LoqtaColors.blue,
      size: size,
    );
  }
}
