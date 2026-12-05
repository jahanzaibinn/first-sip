import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/coffee_lab_controller.dart';
import '../theme/app_colors.dart';
import '../widgets/soft_card.dart';

/// The Coffee Color Lab: three reactive ingredients drive a live cup, its
/// liquid colour and fill height, and the brewed drink's name and notes.
class CoffeeLabScreen extends GetView<CoffeeLabController> {
  const CoffeeLabScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.caramel, AppColors.caramelDeep],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.science_rounded,
                    color: AppColors.espresso,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'COFFEE COLOR LAB',
                        style: theme.textTheme.labelSmall?.copyWith(
                          letterSpacing: 1.5,
                          color: AppColors.caramelDeep,
                          fontSize: 9.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text('Brew Lab', style: theme.textTheme.headlineSmall),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: controller.resetIngredients,
                  style: TextButton.styleFrom(
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('Reset'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Mix coffee, milk and sugar — watch the cup blend in real time.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Obx(
              () => _CupStage(
                liquid: controller.liquidColor,
                fill: controller.fillLevel,
                crema: controller.cremaOpacity,
                hasCoffee: controller.coffeeTablespoons.value > 0,
                isDarkLiquid:
                    controller.liquidColor.computeLuminance() < 0.28,
                caption: controller.ratioLabel,
              ),
            ),
            const SizedBox(height: 16),
            Obx(
              () => _BrewResultCard(
                name: controller.drinkName,
                notes: controller.tastingNotes,
                taste: controller.tasteProfile,
                sugar: controller.sugarSpoons.value,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Ingredients',
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                Text(
                  'Standard',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.caramelDeep,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Obx(
              () => Column(
                children: [
                  _IngredientCard(
                    icon: Icons.coffee_rounded,
                    title: 'Coffee',
                    value: '${controller.coffeeTablespoons.value} tbsp',
                    standard: '${CoffeeLabController.standardCoffee} tbsp',
                    progress: controller.coffeeTablespoons.value /
                        CoffeeLabController.maxCoffee,
                    onMinus: () => controller.addCoffee(-1),
                    onPlus: () => controller.addCoffee(1),
                    canMinus: controller.coffeeTablespoons.value > 0,
                    canPlus: controller.coffeeTablespoons.value <
                        CoffeeLabController.maxCoffee,
                  ),
                  const SizedBox(height: 10),
                  _IngredientCard(
                    icon: Icons.grain_rounded,
                    title: 'Sugar',
                    value: '${controller.sugarSpoons.value} tsp',
                    standard: '${CoffeeLabController.standardSugar} tsp',
                    progress: controller.sugarSpoons.value /
                        CoffeeLabController.maxSugar,
                    onMinus: () => controller.addSugar(-1),
                    onPlus: () => controller.addSugar(1),
                    canMinus: controller.sugarSpoons.value > 0,
                    canPlus: controller.sugarSpoons.value <
                        CoffeeLabController.maxSugar,
                  ),
                  const SizedBox(height: 10),
                  _IngredientCard(
                    icon: Icons.local_drink_rounded,
                    title: 'Milk',
                    value: controller.milkMl.value == 0
                        ? 'Black'
                        : '${controller.milkMl.value} ml',
                    standard: '${CoffeeLabController.standardMilk} ml',
                    progress: controller.milkMl.value /
                        CoffeeLabController.maxMilk,
                    onMinus: () => controller.addMilk(
                      -CoffeeLabController.milkStep,
                    ),
                    onPlus: () => controller.addMilk(
                      CoffeeLabController.milkStep,
                    ),
                    canMinus: controller.milkMl.value > 0,
                    canPlus: controller.milkMl.value <
                        CoffeeLabController.maxMilk,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const _StandardBadge(),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: controller.resetIngredients,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Reset cup'),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                'Tap + to pour. Every ingredient shifts the brew colour, '
                'body and name.',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CupStage extends StatelessWidget {
  const _CupStage({
    required this.liquid,
    required this.fill,
    required this.crema,
    required this.hasCoffee,
    required this.isDarkLiquid,
    required this.caption,
  });

  final Color liquid;
  final double fill;
  final double crema;
  final bool hasCoffee;
  final bool isDarkLiquid;
  final String caption;

  static const double _cupWidth = 196;
  static const double _cupHeight = 236;
  static const double _lipPadding = 14;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const innerHeight = _cupHeight - _lipPadding * 2;
    final liquidHeight =
        (innerHeight * fill).clamp(6.0, innerHeight).toDouble();

    return Column(
      children: [
        SizedBox(
          height: 300,
          child: Center(
            child: SizedBox(
              width: 300,
              height: 300,
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  // Handle, tucked behind the glass.
                  Positioned(
                    right: 16,
                    top: 82,
                    child: Container(
                      width: 78,
                      height: 112,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: AppColors.crema,
                          width: 10,
                        ),
                        borderRadius: BorderRadius.circular(44),
                      ),
                    ),
                  ),
                  // Steam.
                  Positioned(
                    top: 2,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 400),
                      opacity: hasCoffee ? 1 : 0,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: const [
                          _Wisp(height: 20),
                          SizedBox(width: 10),
                          _Wisp(height: 30),
                          SizedBox(width: 10),
                          _Wisp(height: 16),
                        ],
                      ),
                    ),
                  ),
                  // Glass.
                  Positioned(
                    left: (300 - _cupWidth) / 2,
                    top: 34,
                    child: Container(
                      width: _cupWidth,
                      height: _cupHeight,
                      decoration: BoxDecoration(
                        color: AppColors.white.withValues(alpha: 0.45),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(20),
                          bottom: Radius.circular(46),
                        ),
                        border: Border.all(
                          color: AppColors.crema,
                          width: 1.6,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.shadow,
                            blurRadius: 26,
                            offset: const Offset(0, 14),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(19),
                          bottom: Radius.circular(45),
                        ),
                        child: Stack(
                          children: [
                            // Liquid.
                            Align(
                              alignment: Alignment.bottomCenter,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 400),
                                curve: Curves.easeOutCubic,
                                width: double.infinity,
                                height: liquidHeight,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color.lerp(liquid, AppColors.espresso,
                                          0.18)!,
                                      liquid,
                                    ],
                                  ),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(6),
                                    bottom: Radius.circular(44),
                                  ),
                                ),
                                child: Stack(
                                  children: [
                                    // Sugar crema sheen.
                                    Align(
                                      alignment: Alignment.topCenter,
                                      child: AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 400,
                                        ),
                                        width: double.infinity,
                                        height: 26,
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              AppColors.crema.withValues(
                                                alpha: crema,
                                              ),
                                              AppColors.crema.withValues(
                                                alpha: 0,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            // Glass highlight.
                            Positioned(
                              left: 16,
                              top: 26,
                              child: Container(
                                width: 9,
                                height: 104,
                                decoration: BoxDecoration(
                                  color: AppColors.white.withValues(
                                    alpha: 0.5,
                                  ),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                              ),
                            ),
                            // Measurement ticks on the right.
                            Positioned(
                              right: 12,
                              bottom: 30,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (var i = 0; i < 3; i++) ...[
                                    Container(
                                      width: i == 1 ? 16 : 10,
                                      height: 2,
                                      color: isDarkLiquid
                                          ? AppColors.cream.withValues(
                                              alpha: 0.35,
                                            )
                                          : AppColors.espresso.withValues(
                                              alpha: 0.22,
                                            ),
                                    ),
                                    if (i < 2) const SizedBox(height: 26),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.almond,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            caption,
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppColors.espresso,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ],
    );
  }
}

class _Wisp extends StatelessWidget {
  const _Wisp({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 5,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.crema,
        borderRadius: BorderRadius.circular(99),
      ),
    );
  }
}

class _BrewResultCard extends StatelessWidget {
  const _BrewResultCard({
    required this.name,
    required this.notes,
    required this.taste,
    required this.sugar,
  });

  final String name;
  final String notes;
  final String taste;
  final int sugar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SoftCard(
      color: AppColors.espresso,
      padding: const EdgeInsets.all(18),
      showShadow: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'YOUR BREW',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppColors.caramel,
                  letterSpacing: 1.4,
                  fontSize: 9.5,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.caramel.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < sugar.clamp(0, 4); i++) ...[
                      const Icon(
                        Icons.grain_rounded,
                        size: 9,
                        color: AppColors.caramel,
                      ),
                      const SizedBox(width: 2),
                    ],
                    if (sugar == 0)
                      const Icon(
                        Icons.block_rounded,
                        size: 9,
                        color: AppColors.caramel,
                      ),
                    const SizedBox(width: 4),
                    Text(
                      taste,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.caramel,
                        fontSize: 9.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            child: Text(
              name,
              key: ValueKey(name),
              style: theme.textTheme.headlineMedium?.copyWith(
                color: AppColors.cream,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            notes,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.cream.withValues(alpha: 0.7),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _IngredientCard extends StatelessWidget {
  const _IngredientCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.standard,
    required this.progress,
    required this.onMinus,
    required this.onPlus,
    required this.canMinus,
    required this.canPlus,
  });

  final IconData icon;
  final String title;
  final String value;
  final String standard;
  final double progress;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final bool canMinus;
  final bool canPlus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SoftCard(
      color: AppColors.cream,
      borderRadius: 20,
      padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.almond,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 18, color: AppColors.caramelDeep),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: AppColors.espresso,
                      ),
                    ),
                    Text(
                      'Standard $standard',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                value,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: AppColors.espresso,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 8),
              _StepperButton(
                icon: Icons.remove_rounded,
                enabled: canMinus,
                onTap: onMinus,
              ),
              const SizedBox(width: 6),
              _StepperButton(
                icon: Icons.add_rounded,
                enabled: canPlus,
                onTap: onPlus,
                filled: true,
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 6,
              width: double.infinity,
              child: Stack(
                children: [
                  const Positioned.fill(
                    child: ColoredBox(color: AppColors.almond),
                  ),
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor:
                            progress.clamp(0.0, 1.0).toDouble(),
                        heightFactor: 1,
                        child: const ColoredBox(color: AppColors.caramel),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled
          ? (enabled ? AppColors.espresso : AppColors.almond)
          : (enabled ? AppColors.almond : AppColors.almond.withValues(alpha: 0.5)),
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: enabled ? onTap : null,
        child: SizedBox(
          width: 32,
          height: 32,
          child: Icon(
            icon,
            size: 17,
            color: filled
                ? (enabled ? AppColors.caramel : AppColors.mutedGray)
                : (enabled ? AppColors.espresso : AppColors.mutedGray),
          ),
        ),
      ),
    );
  }
}

class _StandardBadge extends StatelessWidget {
  const _StandardBadge();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SoftCard(
      color: AppColors.almond,
      borderRadius: 18,
      showShadow: false,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          const Icon(
            Icons.workspace_premium_rounded,
            size: 18,
            color: AppColors.caramelDeep,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'STANDARD POUR',
                  style: theme.textTheme.labelSmall?.copyWith(
                    letterSpacing: 1.2,
                    color: AppColors.caramelDeep,
                    fontSize: 9.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '2 tbsp coffee • 1 tsp sugar • 150 ml milk',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.espresso,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
