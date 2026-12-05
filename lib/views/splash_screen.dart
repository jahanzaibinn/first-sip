import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/splash_controller.dart';
import '../theme/app_colors.dart';
import '../widgets/coffee_compass_mark.dart';

/// Full-screen brand moment: the backdrop travels from deep espresso, through
/// dark roast and caramel, into cream, while the foreground flips between
/// cream and espresso based on the current background luminance.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final SplashController controller;
  late final AnimationController _animation;
  late final Animation<Color?> _background;

  @override
  void initState() {
    super.initState();
    controller = Get.find<SplashController>();
    _animation = AnimationController(
      vsync: this,
      duration: SplashController.colorJourney,
    )..forward();

    _background = TweenSequence<Color?>([
      TweenSequenceItem(
        tween: ColorTween(
          begin: AppColors.espresso,
          end: const Color(0xFF3B2219),
        ),
        weight: 22,
      ),
      TweenSequenceItem(
        tween: ColorTween(
          begin: const Color(0xFF3B2219),
          end: AppColors.caramel,
        ),
        weight: 26,
      ),
      TweenSequenceItem(
        tween: ColorTween(
          begin: AppColors.caramel,
          end: AppColors.almond,
        ),
        weight: 28,
      ),
      TweenSequenceItem(
        tween: ColorTween(
          begin: AppColors.almond,
          end: AppColors.cream,
        ),
        weight: 24,
      ),
    ]).animate(
      CurvedAnimation(parent: _animation, curve: Curves.easeInOutCubic),
    );
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: AnimatedBuilder(
        animation: _background,
        builder: (context, _) {
          final background = _background.value ?? AppColors.espresso;
          // Caramel sits at ~0.35 luminance, so the espresso flip happens
          // earlier than the classic 0.5 midpoint to stay readable.
          final foreground = background.computeLuminance() > 0.2
              ? AppColors.espresso
              : AppColors.cream;
          final softForeground = foreground.withValues(alpha: 0.72);

          return AnimatedContainer(
            duration: Duration.zero,
            color: background,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
                child: Column(
                  children: [
                    const Spacer(flex: 3),
                    _Emblem(
                      animation: _animation,
                      rim: foreground,
                      cup: background.computeLuminance() > 0.2
                          ? AppColors.espresso
                          : AppColors.espressoSoft,
                      needle: AppColors.caramel,
                      pin: foreground,
                    ),
                    const SizedBox(height: 30),
                    Text(
                      'Karachi Coffee Compass',
                      textAlign: TextAlign.center,
                      style: textTheme.displayMedium?.copyWith(
                        color: foreground,
                        fontSize: 34,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Your Specialty Coffee & Café Guide',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: softForeground,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 26),
                    _BrewingLine(animation: _animation, color: foreground),
                    const Spacer(flex: 4),
                    Text(
                      'KARACHI COFFEE COMPASS',
                      style: textTheme.labelSmall?.copyWith(
                        color: softForeground,
                        letterSpacing: 2.2,
                        fontSize: 9.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'v1.0.0',
                      style: textTheme.labelSmall?.copyWith(
                        color: foreground.withValues(alpha: 0.45),
                        fontSize: 9.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Emblem extends StatelessWidget {
  const _Emblem({
    required this.animation,
    required this.rim,
    required this.cup,
    required this.needle,
    required this.pin,
  });

  final Animation<double> animation;
  final Color rim;
  final Color cup;
  final Color needle;
  final Color pin;

  @override
  Widget build(BuildContext context) {
    final progress = animation.value.clamp(0.0, 1.0).toDouble();
    final value = Curves.easeOutBack.transform(progress);

    return Transform.scale(
      scale: 0.82 + value * 0.18,
      child: Opacity(
        opacity: progress,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: rim.withValues(alpha: 0.28),
              width: 1.4,
            ),
          ),
          child: CoffeeCompassMark(
            size: 104,
            rimColor: rim,
            cupColor: cup,
            needleColor: needle,
            pinColor: pin,
          ),
        ),
      ),
    );
  }
}

class _BrewingLine extends StatelessWidget {
  const _BrewingLine({required this.animation, required this.color});

  final Animation<double> animation;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: 132,
          height: 4,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(color: color.withValues(alpha: 0.18)),
                ),
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: animation,
                    builder: (context, _) => Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor:
                            (animation.value * 1.1).clamp(0.0, 1.0).toDouble(),
                        heightFactor: 1,
                        child: const ColoredBox(color: AppColors.caramel),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Brewing your compass…',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: color.withValues(alpha: 0.6),
                letterSpacing: 0.6,
              ),
        ),
      ],
    );
  }
}
