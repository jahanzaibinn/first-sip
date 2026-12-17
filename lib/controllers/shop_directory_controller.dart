import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:get/get.dart';

import '../models/bank_discount_model.dart';
import '../models/coffee_shop_model.dart';
import '../routes/app_routes.dart';
import '../services/discounts_service.dart';
import '../services/location_service.dart';
import '../services/maps_service.dart';
import '../services/places_coffee_service.dart';

/// Loads live Karachi coffee spots from Google Places API (New), joins each
/// spot with the active bank card discounts feed, and exposes the result
/// reactively for the Spots tab.
///
/// When Places cannot be reached (or no API key is compiled in) the bundled
/// `assets/data/fallback_cafes.json` list is shown instead, still joined with
/// the discounts feed.
class ShopDirectoryController extends GetxController {
  ShopDirectoryController({
    PlacesCoffeeService? placesService,
    DiscountsService? discountsService,
    Future<String> Function(String key)? assetLoader,
    LocationService? locationService,
    MapsService? mapsService,
    void Function(String title, String message)? notify,
    DateTime Function()? clock,
  })  : _places = placesService ?? PlacesCoffeeService(),
        _discounts = discountsService ?? DiscountsService(),
        _assetLoader = assetLoader ?? rootBundle.loadString,
        _location = locationService ?? const LocationService(),
        _maps = mapsService ?? MapsService.instance,
        _notify = notify ?? _showSnack,
        _clock = clock ?? DateTime.now;

  static const String fallbackCafesAsset = 'assets/data/fallback_cafes.json';

  final PlacesCoffeeService _places;
  final DiscountsService _discounts;
  final Future<String> Function(String key) _assetLoader;
  final LocationService _location;
  final MapsService _maps;

  /// Overridable so unit tests do not need a widget tree for snackbars.
  final void Function(String title, String message) _notify;

  /// Overridable so the discount date check can be tested on a fixed day.
  final DateTime Function() _clock;

  static void _showSnack(String title, String message) {
    Get.snackbar(
      title,
      message,
      snackPosition: SnackPosition.BOTTOM,
      duration: const Duration(seconds: 5),
      margin: const EdgeInsets.all(16),
      borderRadius: 18,
    );
  }

  final RxList<CoffeeShopModel> shops = <CoffeeShopModel>[].obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final Rx<DateTime?> lastSyncedAt = Rxn<DateTime>();

  /// Filter state: open-now toggle, neighbourhood chip and free-text search.
  final RxBool openNowOnly = false.obs;
  final RxString neighborhood = ''.obs; // '' (or 'all') = all Karachi
  final RxString searchQuery = ''.obs;

  /// True while the list comes from the bundled fallback instead of Places.
  final RxBool usingFallback = false.obs;

  final Rxn<CoffeeShopModel> selectedShop = Rxn<CoffeeShopModel>();

  /// Live GPS fix, kept after the first lookup so distances stay on screen.
  final Rxn<GeoPoint> userLocation = Rxn<GeoPoint>();
  final RxBool isLocating = false.obs;
  final RxBool sortByDistance = false.obs;

  List<PlaceArea> get areas => PlacesCoffeeService.areas;

  PlaceArea? get selectedArea => PlacesCoffeeService.areaById(neighborhood.value);

  bool get hasData => shops.isNotEmpty;
  bool get hasError => errorMessage.value.isNotEmpty;
  bool get isInitialLoad => isLoading.value && shops.isEmpty;
  bool get nearMeActive => sortByDistance.value && userLocation.value != null;

  String get nearMeLabel {
    if (isLocating.value) return 'Locating…';
    return nearMeActive ? 'Nearest first' : 'Near me';
  }

  @override
  void onInit() {
    super.onInit();
    fetchDynamicShops();
  }

  /// Pulls live coffee spots from Google Places and joins them with the
  /// active bank discounts.
  ///
  /// [showLoader] is false for pull-to-refresh, where [RefreshIndicator] owns
  /// the spinner; a failed refresh keeps the existing list and surfaces a
  /// snackbar instead of wiping the screen.
  Future<void> fetchDynamicShops({bool showLoader = true}) async {
    if (isLoading.value) return;
    if (showLoader) isLoading.value = true;
    errorMessage.value = '';

    final today = _clock();
    final hadShops = shops.isNotEmpty;
    final discountsFuture = _discounts.fetchActiveDiscounts(today: today);

    List<CoffeeShopModel>? next;
    String? failure;
    try {
      next = await _places.searchCoffeeShops(area: selectedArea?.queryArea);
    } on PlacesApiException catch (error) {
      failure = error.message;
    } catch (_) {
      failure =
          'Something went wrong loading live coffee spots. Please try again.';
    }

    final discounts = await discountsFuture;
    var fallback = false;

    if (next == null) {
      // Places failed (offline, bad key, quota): use the bundled list.
      try {
        final raw = await _assetLoader(fallbackCafesAsset);
        final saved = _parseFallback(raw);
        if (saved.isNotEmpty) {
          next = saved;
          fallback = true;
        }
      } catch (_) {
        // Keep the Places failure message below.
      }
    }

    if (next != null) {
      shops.assignAll(_attachDiscounts(next, discounts));
      usingFallback.value = fallback;
      lastSyncedAt.value = _clock();
      if (fallback && failure != null && hadShops && !showLoader) {
        _notify('Showing saved spots', failure);
      }
    } else if (hadShops) {
      _notify(
        'Could not refresh spots',
        failure ?? 'Check your connection and try again.',
      );
    } else {
      errorMessage.value =
          failure ?? 'Live coffee spots are unavailable right now.';
    }

    isLoading.value = false;
  }

  Future<void> refreshDirectory() => fetchDynamicShops(showLoader: false);

  void retry() => fetchDynamicShops();

  List<CoffeeShopModel> _parseFallback(String raw) {
    final dynamic decoded = jsonDecode(raw);
    final List<dynamic> entries;
    if (decoded is List) {
      entries = decoded;
    } else if (decoded is Map && decoded['shops'] is List) {
      entries = decoded['shops'] as List;
    } else {
      return const [];
    }

    final result = <CoffeeShopModel>[];
    for (final entry in entries) {
      if (entry is! Map) continue;
      final shop = CoffeeShopModel.fromJson(Map<String, dynamic>.from(entry));
      if (shop.name.isNotEmpty) result.add(shop);
    }
    return result;
  }

  /// Joins offers to shops: `places.id` first, then normalized café name when
  /// the scraper could not resolve a Places id.
  List<CoffeeShopModel> _attachDiscounts(
    List<CoffeeShopModel> source,
    List<BankDiscountModel> discounts,
  ) {
    if (discounts.isEmpty) return source;

    final byPlaceId = <String, List<BankDiscountModel>>{};
    final byName = <String, List<BankDiscountModel>>{};
    for (final offer in discounts) {
      final placeId = offer.matchedPlaceId;
      if (placeId != null && placeId.isNotEmpty) {
        byPlaceId.putIfAbsent(placeId, () => []).add(offer);
      }
      byName
          .putIfAbsent(BankDiscountModel.normalizeName(offer.cafeName), () => [])
          .add(offer);
    }

    return source.map((shop) {
      final matched = <BankDiscountModel>[];
      final placeId = shop.googlePlaceId;
      if (placeId != null && byPlaceId.containsKey(placeId)) {
        matched.addAll(byPlaceId[placeId]!);
      }
      if (matched.isEmpty) {
        final shopName = BankDiscountModel.normalizeName(shop.name);
        for (final entry in byName.entries) {
          if (BankDiscountModel.namesMatch(entry.key, shopName)) {
            matched.addAll(entry.value);
          }
        }
      }
      if (matched.isEmpty) return shop;

      // Drop duplicates that can appear when both keys match the same offer.
      final seen = <String>{};
      final unique = matched
          .where((offer) => seen.add(offer.summary.toLowerCase()))
          .toList()
        ..sort((a, b) {
          final byPercent = b.percent.compareTo(a.percent);
          return byPercent != 0 ? byPercent : a.bank.compareTo(b.bank);
        });
      return shop.copyWithDiscounts(unique);
    }).toList(growable: false);
  }

  /// Reactive result list — read inside an `Obx` for live filtering.
  ///
  /// Applies the "Open now" toggle, the neighbourhood chip and the search box.
  /// When "Near me" is on, the closest outlets come first.
  List<CoffeeShopModel> get visibleShops {
    final area = selectedArea;
    final result = shops.where((shop) {
      if (openNowOnly.value && shop.isOpenNow != true) return false;
      if (area != null && !area.matches(shop)) return false;
      return shop.matches(searchQuery.value);
    }).toList();

    if (sortByDistance.value && userLocation.value != null) {
      result.sort(
        (a, b) => (distanceKmFor(a) ?? double.infinity)
            .compareTo(distanceKmFor(b) ?? double.infinity),
      );
    }

    return List.unmodifiable(result);
  }

  int get openNowCount => shops.where((shop) => shop.isOpenNow == true).length;

  int get discountedCount => shops.where((shop) => shop.hasDiscounts).length;

  /// Short label for the status line above the list.
  String get lastSyncLabel {
    if (usingFallback.value) {
      return 'Saved spots · Google Maps unavailable';
    }
    final time = lastSyncedAt.value;
    if (time == null) return 'Google Maps';
    final diff = _clock().difference(time);
    if (diff.inSeconds < 60) return 'Live from Google Maps · just updated';
    if (diff.inMinutes < 60) {
      return 'Live from Google Maps · ${diff.inMinutes} min ago';
    }
    if (diff.inHours < 24) {
      return 'Live from Google Maps · ${diff.inHours} h ago';
    }
    return 'Live from Google Maps · ${time.day}/${time.month}';
  }

  /// Straight-line distance from the device to [shop], or null while the
  /// location is unknown.
  double? distanceKmFor(CoffeeShopModel shop) {
    final origin = userLocation.value;
    if (origin == null || !shop.hasCoordinates) return null;
    return LocationService.distanceKm(
      origin,
      GeoPoint(shop.latitude!, shop.longitude!),
    );
  }

  /// e.g. `850 m` or `4.2 km`, for the card and detail badges.
  String? distanceLabelFor(CoffeeShopModel shop) {
    final km = distanceKmFor(shop);
    if (km == null) return null;
    return LocationService.formatDistance(km);
  }

  /// Asks for a GPS fix; a second tap toggles the nearest-first ordering.
  Future<void> toggleNearMe() async {
    if (isLocating.value) return;

    if (userLocation.value != null) {
      sortByDistance.value = !sortByDistance.value;
      return;
    }

    isLocating.value = true;
    final result = await _location.currentLocation();
    isLocating.value = false;

    final point = result.point;
    if (point == null) {
      _notify('Location needed', result.message);
      return;
    }

    userLocation.value = point;
    sortByDistance.value = true;
  }

  void toggleOpenNow() => openNowOnly.value = !openNowOnly.value;

  /// Switches the neighbourhood filter and re-queries Places with that area.
  Future<void> selectNeighborhood(String areaId) async {
    final next = areaId.trim().toLowerCase() == 'all' ? '' : areaId.trim();
    if (neighborhood.value == next) return;
    neighborhood.value = next;
    await fetchDynamicShops();
  }

  void setQuery(String value) => searchQuery.value = value;

  void clearSearch() => searchQuery.value = '';

  void resetFilters() {
    final hadArea = neighborhood.value.isNotEmpty;
    openNowOnly.value = false;
    searchQuery.value = '';
    neighborhood.value = '';
    if (hadArea && !isLoading.value) {
      unawaited(fetchDynamicShops());
    }
  }

  /// Opens the shop's canonical Google Maps link from Places, falling back to
  /// a name-and-address Maps search for offline spots.
  Future<void> openInGoogleMaps(CoffeeShopModel shop) async {
    final raw = shop.googleMapsUri?.trim() ?? '';
    final uri = raw.isEmpty ? null : Uri.tryParse(raw);
    final opened = uri != null
        ? await _maps.openUri(uri)
        : await _maps.openMap(shop);
    if (opened) return;
    _notify(
      'Could not open Google Maps',
      'No app on this phone can open map links. Install Google Maps and try '
          'again.',
    );
  }

  /// Hands the shop to Google Maps for turn-by-turn directions.
  Future<void> openDirections(CoffeeShopModel shop) async {
    final opened = await _maps.openDirections(shop);
    if (opened) return;
    _notify(
      'Could not open Google Maps',
      'No app on this phone can open map links. Install Google Maps and try '
          'again.',
    );
  }

  void openShop(CoffeeShopModel shop) {
    selectedShop.value = shop;
    Get.toNamed(AppRoutes.shopDetail, arguments: shop);
  }

  @override
  void onClose() {
    _places.dispose();
    _discounts.dispose();
    super.onClose();
  }
}
