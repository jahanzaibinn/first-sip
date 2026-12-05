import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karachi_coffee_compass/controllers/coffee_lab_controller.dart';

void main() {
  late CoffeeLabController controller;

  setUp(() => controller = CoffeeLabController());
  tearDown(() => controller.onClose());

  test('starts with an empty cup and water tint', () {
    expect(controller.isEmpty, isTrue);
    expect(controller.drinkName, 'Empty Cup');
    expect(controller.fillLevel, lessThan(0.12));
    expect(controller.liquidColor, CoffeeLabController.waterTint);
    expect(controller.ratioLabel, 'No ingredients yet');
  });

  test('coffee without milk brews pitch-black espresso', () {
    controller.addCoffee(2);

    expect(controller.drinkName, 'Double Espresso');
    expect(controller.liquidColor, const Color(0xFF1A0D08));
    expect(controller.tasteProfile, 'Unsweetened & Bold');
    expect(controller.tastingNotes, isNotEmpty);
  });

  test('a splash of milk stains espresso to macchiato brown', () {
    controller
      ..addCoffee(2)
      ..addMilk(50);

    expect(controller.drinkName, 'Macchiato');
    expect(controller.liquidColor, const Color(0xFF4E2A1E));
  });

  test('the standard build is a creamy latte tan', () {
    controller
      ..addCoffee(2)
      ..addSugar(1)
      ..addMilk(150);

    expect(controller.drinkName, 'Standard Creamy Latte');
    expect(controller.liquidColor, const Color(0xFFC89F7D));
    expect(controller.tasteProfile, 'Balanced Sweet');
    expect(controller.cremaOpacity, greaterThan(0));
  });

  test('one spoon with heavy milk pales to milky beige', () {
    controller
      ..addCoffee(1)
      ..addMilk(200);

    expect(controller.drinkName, 'Sweet Milk Coffee');
    expect(controller.liquidColor, const Color(0xFFE3CBB2));
  });

  test('sugar drives the taste profile', () {
    controller.addSugar(3);
    expect(controller.tasteProfile, 'Dessert Sweet');

    controller.addSugar(1);
    expect(controller.tasteProfile, 'Dessert Sweet');
  });

  test('ingredients clamp to their ranges', () {
    controller.addCoffee(9);
    controller.addSugar(9);
    controller.addMilk(1000);

    expect(controller.coffeeTablespoons.value, CoffeeLabController.maxCoffee);
    expect(controller.sugarSpoons.value, CoffeeLabController.maxSugar);
    expect(controller.milkMl.value, CoffeeLabController.maxMilk);

    controller.addCoffee(-99);
    controller.addSugar(-99);
    controller.addMilk(-1000);

    expect(controller.coffeeTablespoons.value, 0);
    expect(controller.sugarSpoons.value, 0);
    expect(controller.milkMl.value, 0);
  });

  test('reset drains every ingredient', () {
    controller
      ..addCoffee(3)
      ..addSugar(2)
      ..addMilk(125)
      ..resetIngredients();

    expect(controller.isEmpty, isTrue);
    expect(controller.cremaOpacity, 0);
    expect(controller.fillLevel, lessThan(0.12));
  });

  test('fill level rises with liquid volume', () {
    controller.addCoffee(2);
    final espressoFill = controller.fillLevel;

    controller.addMilk(200);
    expect(controller.fillLevel, greaterThan(espressoFill));
    expect(controller.fillLevel, lessThanOrEqualTo(0.88));
  });
}
