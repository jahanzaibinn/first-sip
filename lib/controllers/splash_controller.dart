import 'dart:async';

import 'package:get/get.dart';

import '../routes/app_routes.dart';

/// Owns the splash life cycle: holds the brand animation on screen just long
/// enough to read the name, then swaps the whole stack for the dashboard.
class SplashController extends GetxController {
  SplashController({this.hold = Duration.zero});

  /// How long the splash stays before handing off to the shell.
  final Duration hold;

  /// Duration of the background colour journey, shared with the view.
  static const Duration colorJourney = Duration(milliseconds: 2800);

  Timer? _timer;
  final RxBool dismissed = false.obs;

  @override
  void onInit() {
    super.onInit();
    _timer = Timer(hold, _openDashboard);
  }

  void _openDashboard() {
    if (dismissed.value || isClosed) return;
    dismissed.value = true;
    Get.offAllNamed(AppRoutes.shell);
  }

  /// Skips the wait (used by tests and the "skip" tap target).
  void continueToDashboard() {
    _timer?.cancel();
    _openDashboard();
  }

  @override
  void onClose() {
    _timer?.cancel();
    super.onClose();
  }
}
