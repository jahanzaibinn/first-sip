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

/// Loads live Karachi coffee spots, joins each spot with the active bank
/// card discounts feed, and exposes the result reactively for the Spots tab.
///
/// Provider order comes from [PlacesConfig.useGeoapifyPrimary]: Geoapify
/// Places API v2 first, then Google Places API (New) as a fallback when a
/// Google key is present. If Geoapify fails (timeout, non-200, quota, empty
/// result) or no key is set, the controller tries the next provider.
///
/// When every provider fails (offline, bad keys) the bundled
/// `assets/data/fallback_cafes.json` list is shown instead, still joined with
/// the discounts feed.
class ShopDirectoryController extends GetxController {
  ShopDirectoryController({
    CoffeePlacesProvider? geoapifyService,
    CoffeePlacesProvider? googleService,
    bool useGeoapifyPrimary = PlacesConfig.useGeoapifyPrimary,
    DiscountsService? discountsService,
    Future<String> Function(String key)? assetLoader,
    LocationService? locationService,
    MapsService? mapsService,
    void Function(String title, String message)? notify,
    DateTime Function()? clock,
  })  : _geoapify = geoapifyService ?? GeoapifyCoffeeService(),
        _google = googleService ?? GooglePlacesCoffeeService(),
        _preferGeoapify = useGeoapifyPrimary,
        _discounts = discountsService ?? DiscountsService(),
        _assetLoader = assetLoader ?? rootBundle.loadString,
        _location = locationService ?? const LocationService(),
        _maps = mapsService ?? MapsService.instance,
        _notify = notify ?? _showSnack,
        _clock = clock ?? DateTime.now;

  static const String fallbackCafesAsset = 'assets/data/fallback_cafes.json';

  final CoffeePlacesProvider _geoapify;
  final CoffeePlacesProvider _google;
  final bool _preferGeoapify;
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

  /// Which provider supplied the current list: `Geoapify`,
  /// `Google Fallback`, or `Offline Cache`. Empty before the first load.
  final RxString activeSource = ''.obs;

  /// Filter state: open-now toggle, neighbourhood chip and free-text search.
  final RxBool openNowOnly = false.obs;
  final RxString neighborhood = ''.obs; // '' (or 'all') = all Karachi
  final RxString searchQuery = ''.obs;

  /// True while the list comes from the bundled fallback instead of a live
  /// provider.
  final RxBool usingFallback = false.obs;

  final Rxn<CoffeeShopModel> selectedShop = Rxn<CoffeeShopModel>();

  /// Live GPS fix, kept after the first lookup so distances stay on screen.
  final Rxn<GeoPoint> userLocation = Rxn<GeoPoint>();
  final RxBool isLocating = false.obs;
  final RxBool sortByDistance = false.obs;

  List<PlaceArea> get areas => PlaceArea.areas;

  PlaceArea? get selectedArea => PlaceArea.areaById(neighborhood.value);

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

  /// Pulls live coffee spots from the provider chain (Geoapify first, Google
  /// Places fallback next, bundled list last) and joins them with the active
  /// bank discounts.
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
    String? nextSource;
    String? failure;

    for (final provider in _providerOrder()) {
      if (!provider.hasApiKey) {
        failure ??= _missingKeyMessage(provider);
        continue;
      }
      try {
        final result = await provider.searchCoffeeShops(
          area: selectedArea?.queryArea,
        );
        if (result.isNotEmpty) {
          next = result;
          nextSource = provider.sourceLabel;
          break;
        }
        failure ??= '${provider.sourceLabel} returned no coffee spots.';
      } on PlacesApiException catch (error) {
        failure ??= error.message;
      } catch (_) {
        failure ??=
            'Something went wrong loading live coffee spots. Please try again.';
      }
    }

    final discounts = await discountsFuture;

    if (next == null) {
      // Every live provider failed: use the bundled list.
      try {
        final raw = await _assetLoader(fallbackCafesAsset);
        final saved = _parseFallback(raw);
        if (saved.isNotEmpty) {
          next = saved;
          nextSource = PlacesSource.offlineCache;
        }
      } catch (_) {
        // Keep the provider failure message below.
      }
    }

    if (next != null) {
      final fallback = nextSource == PlacesSource.offlineCache;
      shops.assignAll(_attachDiscounts(next, discounts));
      activeSource.value = nextSource!;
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

  /// Geoapify first when [PlacesConfig.useGeoapifyPrimary] is true; the
  /// Google Places provider is always next so it can act as the fallback.
  List<CoffeePlacesProvider> _providerOrder() => _preferGeoapify
      ? [_geoapify, _google]
      : [_google, _geoapify];

  static String _missingKeyMessage(CoffeePlacesProvider provider) {
    if (provider is GeoapifyCoffeeService) {
      return 'Geoapify API key is not set. Add GEOAPIFY_API_KEY with '
          '--dart-define to load live coffee spots.';
    }
    return 'Google Places API key is not set. Add GOOGLE_PLACES_API_KEY with '
        '--dart-define to use the Google fallback.';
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
    final source = activeSource.value;
    if (source == PlacesSource.offlineCache) {
      return 'Offline Cache · saved spots';
    }
    final label = source.isEmpty ? 'Live' : 'Live from $source';
    final time = lastSyncedAt.value;
    if (time == null) return label;
    final diff = _clock().difference(time);
    if (diff.inSeconds < 60) return '$label · just updated';
    if (diff.inMinutes < 60) return '$label · ${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '$label · ${diff.inHours} h ago';
    return '$label · ${time.day}/${time.month}';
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

  /// Switches the neighbourhood filter and re-queries the live providers with
  /// that area.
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

  /// Opens the shop's Google Maps link: the canonical Places link when Google
  /// supplied it, the coordinate link built by Geoapify, or a name-and-address
  /// Maps search for offline spots.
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
    _geoapify.dispose();
    _google.dispose();
    _discounts.dispose();
    super.onClose();
  }
}
