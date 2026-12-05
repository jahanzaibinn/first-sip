import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// The Coffee Compass emblem: a top-down cup rim holding a gold compass
/// needle. Colours are injected so the mark can sit on cream or espresso.
class CoffeeCompassMark extends StatelessWidget {
  const CoffeeCompassMark({
    super.key,
    this.size = 88,
    this.rimColor = AppColors.cream,
    this.cupColor = AppColors.espresso,
    this.needleColor = AppColors.caramel,
    this.pinColor = AppColors.cream,
  });

  final double size;
  final Color rimColor;
  final Color cupColor;
  final Color needleColor;
  final Color pinColor;

  @override
  Widget build(BuildContext context) {
    final rim = size * 0.055;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: rimColor,
            ),
          ),
          Container(
            width: size - rim * 2,
            height: size - rim * 2,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: cupColor,
            ),
          ),
          Container(
            width: size * 0.74,
            height: size * 0.74,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: needleColor.withValues(alpha: 0.45),
                width: size * 0.014,
              ),
            ),
          ),
          Transform.rotate(
            angle: 0.9,
            child: Icon(
              Icons.navigation_rounded,
              size: size * 0.46,
              color: needleColor,
            ),
          ),
          Container(
            width: size * 0.11,
            height: size * 0.11,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: pinColor,
            ),
          ),
        ],
      ),
    );
  }
}
