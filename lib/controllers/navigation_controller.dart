import 'package:get/get.dart';

/// Bottom-navigation state shared by the home dashboard and the shell.
class NavigationController extends GetxController {
  final RxInt tabIndex = 0.obs;

  static const int tabCount = 5;

  void goToTab(int index) {
    if (index < 0 || index >= tabCount) return;
    tabIndex.value = index;
  }

  void openBeanGuide() => goToTab(1);
  void openOrderBuilder() => goToTab(2);
  void openSpots() => goToTab(3);
  void openCoffeeLab() => goToTab(4);
}
