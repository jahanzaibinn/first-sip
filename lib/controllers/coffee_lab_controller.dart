import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Reactive state for the Coffee Color Lab.
///
/// The ingredients are the only mutable state; every colour, fill height,
/// label and tasting note is derived from them, so the view can rebuild
/// everything inside a single [Obx].
class CoffeeLabController extends GetxController {
  static const int maxCoffee = 4;
  static const int maxSugar = 4;
  static const int maxMilk = 200;
  static const int milkStep = 25;

  static const int standardCoffee = 2;
  static const int standardSugar = 1;
  static const int standardMilk = 150;

  /// Millilitres of brewed coffee contributed by one tablespoon of grounds.
  static const double _mlPerTablespoon = 50;

  final RxInt coffeeTablespoons = 0.obs;
  final RxInt sugarSpoons = 0.obs;
  final RxInt milkMl = 0.obs;

  static const List<(double, Color)> _milkStops = [
    (0.0, Color(0xFF1A0D08)),
    (0.2, Color(0xFF4E2A1E)),
    (0.5, Color(0xFF4E2A1E)),
    (1.0, Color(0xFFA67B5B)),
    (1.5, Color(0xFFC89F7D)),
    (2.75, Color(0xFFD8B796)),
    (4.0, Color(0xFFE3CBB2)),
  ];

  static const Color waterTint = Color(0xFFE9E3D8);
  static const Color milkyWaterTint = Color(0xFFF1E7DA);

  bool get isEmpty => coffeeTablespoons.value == 0 && milkMl.value == 0;

  /// 0 tbsp coffee + 0 ml milk is an almost-empty glass; everything else
  /// fills proportionally to its liquid volume.
  double get fillLevel {
    if (isEmpty) return 0.08;
    final volume =
        coffeeTablespoons.value * _mlPerTablespoon + milkMl.value;
    return (0.18 + (volume / 420) * 0.68).clamp(0.12, 0.88).toDouble();
  }

  /// Milk per tablespoon of coffee drives the roast-to-milk colour ramp.
  double get milkRatio {
    final coffee = coffeeTablespoons.value;
    if (coffee == 0) return 0;
    return milkMl.value / (coffee * _mlPerTablespoon);
  }

  Color get liquidColor {
    if (coffeeTablespoons.value == 0) {
      return milkMl.value == 0 ? waterTint : milkyWaterTint;
    }
    return _blendMilkStops(milkRatio);
  }

  static Color _blendMilkStops(double ratio) {
    if (ratio <= _milkStops.first.$1) return _milkStops.first.$2;
    for (var i = 1; i < _milkStops.length; i++) {
      final (upperStop, upperColor) = _milkStops[i];
      final (lowerStop, lowerColor) = _milkStops[i - 1];
      if (ratio <= upperStop) {
        final t = ((ratio - lowerStop) / (upperStop - lowerStop))
            .clamp(0.0, 1.0)
            .toDouble();
        return Color.lerp(lowerColor, upperColor, t)!;
      }
    }
    return _milkStops.last.$2;
  }

  /// Sugar adds a glossy crema sheen on top of the liquid.
  double get cremaOpacity {
    if (sugarSpoons.value == 0) return 0;
    return (0.08 + sugarSpoons.value * 0.055).clamp(0.0, 0.32).toDouble();
  }

  String get tasteProfile {
    final sugar = sugarSpoons.value;
    if (sugar == 0) return 'Unsweetened & Bold';
    if (sugar <= 2) return 'Balanced Sweet';
    return 'Dessert Sweet';
  }

  String get drinkName {
    final coffee = coffeeTablespoons.value;
    final milk = milkMl.value;

    if (coffee == 0) return milk == 0 ? 'Empty Cup' : 'Steamed Milk';
    if (milk == 0) {
      return switch (coffee) {
        1 => 'Solo Espresso',
        2 => 'Double Espresso',
        3 => 'Triple Espresso',
        _ => 'Quad Espresso',
      };
    }
    if (coffee == standardCoffee && milk >= 100 && milk <= 175) {
      return 'Standard Creamy Latte';
    }
    if (coffee == 1 && milk >= 175) return 'Sweet Milk Coffee';

    final perSpoon = milk / coffee;
    if (perSpoon <= 35) return 'Macchiato';
    if (perSpoon <= 60) return 'Cortado';
    if (perSpoon <= 110) return 'Cappuccino';
    if (perSpoon <= 160) return 'Creamy Latte';
    return 'Milky Coffee';
  }

  String get tastingNotes {
    if (isEmpty) {
      return 'Nothing in the cup yet — pour coffee, milk or sugar to start '
          'blending.';
    }
    switch (drinkName) {
      case 'Steamed Milk':
        return 'Pure steamed milk: soft, warm and naturally sweet.';
      case 'Solo Espresso':
        return 'A short, sharp shot with a thick crema and a cocoa finish.';
      case 'Double Espresso':
        return 'Double the body: dark chocolate, toasted sugar and a long, '
            'bitter finish.';
      case 'Triple Espresso':
        return 'Serious caffeine. Dense, syrupy and unapologetically bitter.';
      case 'Quad Espresso':
        return 'A wall of roast — rich, smoky and almost chewy. Sip slowly.';
      case 'Standard Creamy Latte':
        return 'The classic 2 tbsp to 150 ml build: silky, balanced and '
            'reliably good.';
      case 'Sweet Milk Coffee':
        return 'Milky and gentle, like a café-style milk coffee at home.';
      case 'Macchiato':
        return 'A bold espresso cut with just a stain of milk.';
      case 'Cortado':
        return 'Equal parts espresso and milk — nutty, balanced and short.';
      case 'Cappuccino':
        return 'Foamy and rounded: toasted hazelnut over a bold espresso base.';
      case 'Creamy Latte':
        return 'Silky milk carries the roast into a smooth, mellow cup.';
      default:
        return 'Milk-forward and comforting, with the coffee in the '
            'background.';
    }
  }

  String get ratioLabel {
    final coffee = coffeeTablespoons.value;
    final milk = milkMl.value;
    if (coffee == 0 && milk == 0) return 'No ingredients yet';
    final parts = <String>[
      '$coffee tbsp coffee',
      if (milk > 0) '$milk ml milk',
      if (sugarSpoons.value > 0) '${sugarSpoons.value} tsp sugar',
    ];
    return parts.join(' · ');
  }

  void addCoffee(int delta) {
    coffeeTablespoons.value =
        (coffeeTablespoons.value + delta).clamp(0, maxCoffee).toInt();
  }

  void addSugar(int delta) {
    sugarSpoons.value =
        (sugarSpoons.value + delta).clamp(0, maxSugar).toInt();
  }

  void addMilk(int delta) {
    milkMl.value = (milkMl.value + delta).clamp(0, maxMilk).toInt();
  }

  void resetIngredients() {
    coffeeTablespoons.value = 0;
    sugarSpoons.value = 0;
    milkMl.value = 0;
  }
}
