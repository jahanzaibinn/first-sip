import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/bank_discount_model.dart';
import '../models/coffee_shop_model.dart';
import '../routes/app_routes.dart';
import '../services/cafes_service.dart';
import '../services/discounts_service.dart';
import '../services/location_service.dart';
import '../services/maps_service.dart';
import '../services/places_coffee_service.dart';

/// Loads Karachi coffee spots, joins each spot with the active bank card
/// discounts feed, and exposes the result reactively for the Spots tab.
///
/// Load order on first load and pull-to-refresh:
/// 1. Remote curated JSON (`data/cafes.json` on GitHub raw) so key Karachi
///    branches always appear with accurate ratings, PKR prices and offers.
/// 2. Geoapify Places API v2 (selected neighbourhood circle, or the Karachi
///    bounding box with `limit=200`) to discover more cafés and enrich
///    missing hours, phone or website on curated matches.
/// 3. Google Places API (New) fallback, only when Geoapify fails and a
///    Google key is configured.
/// 4. Bundled `assets/data/fallback_cafes.json` offline safety cache, only
///    when the remote requests fail or return nothing.
class ShopDirectoryController extends GetxController {
  ShopDirectoryController({
    CoffeePlacesProvider? geoapifyService,
    CoffeePlacesProvider? googleService,
    CafesService? cafesService,
    bool useGeoapifyPrimary = PlacesConfig.useGeoapifyPrimary,
    DiscountsService? discountsService,
    Future<String> Function(String key)? assetLoader,
    LocationService? locationService,
    MapsService? mapsService,
    void Function(String title, String message)? notify,
    DateTime Function()? clock,
  })  : _geoapify = geoapifyService ?? GeoapifyCoffeeService(),
        _google = googleService ?? GooglePlacesCoffeeService(),
        _cafes = cafesService ?? CafesService(assetLoader: assetLoader),
        _preferGeoapify = useGeoapifyPrimary,
        _discounts = discountsService ?? DiscountsService(),
        _location = locationService ?? const LocationService(),
        _maps = mapsService ?? MapsService.instance,
        _notify = notify ?? _showSnack,
        _clock = clock ?? DateTime.now;

  static const String fallbackCafesAsset = CafesService.offlineAsset;

  final CoffeePlacesProvider _geoapify;
  final CoffeePlacesProvider _google;
  final CafesService _cafes;
  final bool _preferGeoapify;
  final DiscountsService _discounts;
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

  /// User-facing notice when no live provider key is configured. The list can
  /// still show curated or offline spots, so this stays visible above them.
  final RxString missingKeyMessage = ''.obs;
  final Rx<DateTime?> lastSyncedAt = Rxn<DateTime>();

  /// Which provider supplied the current list: `Geoapify`,
  /// `Google Fallback`, or `Offline Cache`. Empty before the first load.
  final RxString activeSource = ''.obs;

  /// Filter state: open-now toggle, neighbourhood chip and free-text search.
  final RxBool openNowOnly = false.obs;
  final RxString neighborhood = ''.obs; // '' (or 'all') = all Karachi
  final RxString searchQuery = ''.obs;

  /// Name used by the UI to read the active neighbourhood chip.
  RxString get selectedNeighborhood => neighborhood;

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

  /// Pulls the curated café list, live café providers and the offline cache
  /// in the documented order, merges and deduplicates them, then joins the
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

    // 1. Remote curated JSON (never throws; empty when offline).
    final curated = await _cafes.fetchRemoteCafes();

    // 2. Geoapify, then 3. Google Places only if Geoapify fails.
    final hasAnyKey = hasLiveApiKey;
    missingKeyMessage.value =
        hasAnyKey ? '' : _missingKeyMessage(_providerOrder().first);
    List<CoffeeShopModel> live = const [];
    String? liveSource;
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
          live = result;
          liveSource = provider.sourceLabel;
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

    List<CoffeeShopModel>? next;
    String? nextSource;
    final merged = _mergeCurated(curated, live);
    if (merged.isNotEmpty) {
      next = merged;
      if (curated.isNotEmpty) {
        nextSource = liveSource == null
            ? CafesService.curatedSource
            : '${CafesService.curatedSource} + $liveSource';
      } else {
        nextSource = liveSource;
      }
    } else {
      // 4. Offline safety cache when remote requests fail or return nothing.
      final saved = await _cafes.fetchOfflineCafes();
      if (saved.isNotEmpty) {
        next = saved;
        nextSource = PlacesSource.offlineCache;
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

  /// Joins curated cafés with live cafés.
  ///
  /// Curated spots come first and keep their rating, PKR menu and offers.
  /// A live café matches a curated one when the normalized lowercase names are
  /// equal (punctuation and spaces removed) and the pins are within about
  /// 150 m. Missing hours, phone and website are filled from the match.
  /// Unmatched live cafés are appended.
  static List<CoffeeShopModel> _mergeCurated(
    List<CoffeeShopModel> curated,
    List<CoffeeShopModel> live,
  ) {
    final merged = <CoffeeShopModel>[];
    final usedLive = <int>{};
    for (final base in curated) {
      var result = base;
      for (var i = 0; i < live.length; i++) {
        if (usedLive.contains(i)) continue;
        final candidate = live[i];
        if (!sameShop(base, candidate)) continue;
        usedLive.add(i);
        result = result.copyWith(
          openingHours: result.openingHours ?? candidate.openingHours,
          phone: result.phone ?? candidate.phone,
          website: result.website ?? candidate.website,
        );
        break;
      }
      merged.add(result);
    }
    for (var i = 0; i < live.length; i++) {
      if (usedLive.contains(i)) continue;
      final candidate = live[i];
      // Drop live duplicates that point at a café already in the list, so
      // each card maps to one exact shop.
      if (merged.any((existing) => sameShop(existing, candidate))) continue;
      merged.add(candidate);
    }
    return merged;
  }

  /// Match radius for the curated/live dedupe, in metres.
  static const double mergeRadiusMeters = 150;

  /// Normalized name: lowercase, with punctuation and spaces removed.
  static String normalizeShopName(String name) =>
      name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  /// True when two shops share a normalized name and sit within about 150 m.
  static bool sameShop(CoffeeShopModel a, CoffeeShopModel b) {
    if (normalizeShopName(a.name) != normalizeShopName(b.name)) return false;
    if (!a.hasCoordinates || !b.hasCoordinates) return false;
    final km = LocationService.distanceKm(
      GeoPoint(a.latitude!, a.longitude!),
      GeoPoint(b.latitude!, b.longitude!),
    );
    return km * 1000 <= mergeRadiusMeters;
  }

  /// True when at least one live provider has a usable API key.
  bool get hasLiveApiKey =>
      _providerOrder().any((provider) => provider.hasApiKey);

  /// Geoapify first when [PlacesConfig.useGeoapifyPrimary] is true; the
  /// Google Places provider is always next so it can act as the fallback.
  List<CoffeePlacesProvider> _providerOrder() =>
      _preferGeoapify ? [_geoapify, _google] : [_google, _geoapify];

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
          .putIfAbsent(
              BankDiscountModel.normalizeName(offer.cafeName), () => [])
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

    // Distances come from curated spots when no live key is set. Tell the user
    // why live spots are missing instead of failing silently.
    if (!hasLiveApiKey) {
      _notify(
        'Live café key missing',
        _missingKeyMessage(_providerOrder().first),
      );
    }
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

  /// Opens the shop's Google Maps link.
  ///
  /// `MapsService.launchUriFor` builds the link from this exact shop: a
  /// canonical Places link for Google Fallback spots, otherwise a name search
  /// from the shop's own name and area. Coordinates are used only after they
  /// pass validation.
  Future<void> openInGoogleMaps(CoffeeShopModel shop) async {
    final uri = _maps.launchUriFor(shop);
    final opened = await _maps.openUri(uri, shop: shop);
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
    _cafes.dispose();
    _discounts.dispose();
    super.onClose();
  }
}
