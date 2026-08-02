import 'package:flutter/material.dart';
import 'loqta_colors.dart';

class Loqta3DButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  final bool isPrimary; // true: orange, false: blue
  final double borderRadius;
  final double height;
  final double fontSize;
  final IconData? icon;

  const Loqta3DButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isPrimary = true,
    this.borderRadius = 16,
    this.height = 48,
    this.fontSize = 16,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final gradient = isPrimary
        ? const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              LoqtaColors.lightOrange, // top
              LoqtaColors.orange,      // middle
              LoqtaColors.darkOrange,  // bottom
            ],
          )
        : const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              LoqtaColors.blue,
              Color(0xFF4EA6B9), // darker blue for depth
              Color(0xFF357A8A), // even darker blue for bottom
            ],
          );

    return Container(
      height: height,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.25),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Glossy highlight
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              height: height * 0.35,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(borderRadius),
                ),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withOpacity(0.25),
                    Colors.white.withOpacity(0.05),
                  ],
                ),
              ),
            ),
          ),
          // Button content
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, color: Colors.white, size: fontSize + 4),
                  const SizedBox(width: 8),
                ],
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: fontSize,
                  ),
                ),
              ],
            ),
          ),
          // InkWell for tap effect
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(borderRadius),
              onTap: onPressed,
              splashColor: Colors.white.withOpacity(0.15),
              highlightColor: Colors.white.withOpacity(0.08),
            ),
          ),
        ],
      ),
    );
  }
}
