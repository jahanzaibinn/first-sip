import 'package:flutter/foundation.dart' show debugPrint;

import 'bank_discount_model.dart';

/// Categories powering the Karachi spot finder filter chips.
enum ShopCategory {
  specialtyCoffee,
  workspaceFriendly,
  lateNight,
  budgetFriendly
}

extension ShopCategoryX on ShopCategory {
  String get id => switch (this) {
        ShopCategory.specialtyCoffee => 'specialty',
        ShopCategory.workspaceFriendly => 'workspace',
        ShopCategory.lateNight => 'late_night',
        ShopCategory.budgetFriendly => 'budget',
      };

  String get label => switch (this) {
        ShopCategory.specialtyCoffee => 'Specialty Coffee',
        ShopCategory.workspaceFriendly => 'Workspace Friendly',
        ShopCategory.lateNight => 'Late Night',
        ShopCategory.budgetFriendly => 'Budget Friendly',
      };

  String get shortLabel => switch (this) {
        ShopCategory.specialtyCoffee => 'Specialty',
        ShopCategory.workspaceFriendly => 'Workspace',
        ShopCategory.lateNight => 'Late Night',
        ShopCategory.budgetFriendly => 'Budget',
      };

  /// Maps an API category id onto the enum, ignoring unknown values.
  static ShopCategory? fromId(String id) => switch (id.trim().toLowerCase()) {
        'specialty' ||
        'specialty_coffee' ||
        'specialtycoffee' =>
          ShopCategory.specialtyCoffee,
        'workspace' ||
        'workspace_friendly' ||
        'workspacefriendly' =>
          ShopCategory.workspaceFriendly,
        'late_night' || 'latenight' || 'late-night' => ShopCategory.lateNight,
        'budget' ||
        'budget_friendly' ||
        'budgetfriendly' =>
          ShopCategory.budgetFriendly,
        _ => null,
      };
}

/// A single priced item from a shop's live menu.
class CoffeeMenuItemModel {
  const CoffeeMenuItemModel({
    required this.name,
    required this.price,
    this.note,
  });

  final String name;

  /// Price in PKR.
  final int price;
  final String? note;

  factory CoffeeMenuItemModel.fromJson(Map<String, dynamic> json) {
    return CoffeeMenuItemModel(
      name: (json['name'] as Object?)?.toString().trim() ?? '',
      price: (json['price'] as num?)?.round() ?? 0,
      note: (json['note'] as Object?)?.toString(),
    );
  }
}

/// A Karachi coffee outlet, parsed from the remote directory payload.
class CoffeeShopModel {
  const CoffeeShopModel({
    required this.id,
    required this.name,
    required this.area,
    required this.tagline,
    required this.description,
    required this.vibeTag,
    this.openingHours,
    this.rating,
    this.website,
    this.phone,
    this.source = 'Offline Cache',
    required this.categories,
    required this.signatureDrinks,
    required this.mustTry,
    required this.addressHint,
    required this.badges,
    this.menu = const [],
    this.latitude,
    this.longitude,
    this.googlePlaceId,
    this.googleMapsUri,
    this.isOpenNow,
    this.discounts = const [],
    String fallbackPriceRange = '',
  }) : _fallbackPriceRange = fallbackPriceRange;

  final String id;
  final String name;
  final String area;
  final String tagline;
  final String description;
  final String vibeTag;

  /// Opening hours text. Null when the source does not publish hours.
  final String? openingHours;

  /// Star rating. Null for Geoapify/OpenStreetMap spots, which carry none.
  final double? rating;

  /// Public website, with `https://` added when the source omits it.
  final String? website;

  /// Contact phone number, when published.
  final String? phone;

  /// Which provider supplied this spot: `Geoapify`, `Google Fallback`, or
  /// `Offline Cache`.
  final String source;
  final List<ShopCategory> categories;
  final List<String> signatureDrinks;
  final List<String> mustTry;
  final String addressHint;
  final List<String> badges;
  final List<CoffeeMenuItemModel> menu;

  /// Live coordinates from the remote payload, used for distances and
  /// turn-by-turn directions. Older payloads may omit them.
  final double? latitude;
  final double? longitude;

  /// Google Places `places.id`, the join key for active bank discounts.
  final String? googlePlaceId;

  /// Canonical Google Maps link from Places (`places.googleMapsUri`).
  final String? googleMapsUri;

  /// Live open state from `places.currentOpeningHours.openNow`.
  /// Null when the source does not publish hours.
  final bool? isOpenNow;

  /// Active bank card offers attached by [ShopDirectoryController].
  final List<BankDiscountModel> discounts;

  /// Only used when the payload carries no priced menu items.
  final String _fallbackPriceRange;

  /// True when the shop has sane coordinates inside Karachi's rough bounds.
  /// `0.0` defaults and `[lon, lat]` swaps are rejected before this is true.
  bool get hasCoordinates => isKnownKarachiCoordinate(latitude, longitude);

  bool get hasDiscounts => discounts.isNotEmpty;

  bool get hasGoogleMapsUri =>
      googleMapsUri != null && googleMapsUri!.trim().isNotEmpty;

  /// Compact coordinate tag for cards, e.g. `24.8188, 67.0395`.
  String? get coordinatesLabel {
    if (!hasCoordinates) return null;
    return '${latitude!.toStringAsFixed(4)}, ${longitude!.toStringAsFixed(4)}';
  }

  /// `Open now`, `Closed now`, or `Hours not listed` when unknown.
  String get openNowLabel => switch (isOpenNow) {
        true => 'Open now',
        false => 'Closed now',
        null => 'Hours not listed',
      };

  /// Full address when known, otherwise the neighbourhood.
  String get displayAddress {
    final hint = addressHint.trim();
    if (hint.isNotEmpty) return hint;
    final areaName = area.trim();
    if (areaName.isNotEmpty && areaName.toLowerCase() != 'karachi') {
      return '$areaName, Karachi';
    }
    return 'Karachi';
  }

  CoffeeShopModel copyWithDiscounts(List<BankDiscountModel> entries) {
    return CoffeeShopModel(
      id: id,
      name: name,
      area: area,
      tagline: tagline,
      description: description,
      vibeTag: vibeTag,
      openingHours: openingHours,
      rating: rating,
      categories: categories,
      signatureDrinks: signatureDrinks,
      mustTry: mustTry,
      addressHint: addressHint,
      badges: badges,
      menu: menu,
      latitude: latitude,
      longitude: longitude,
      googlePlaceId: googlePlaceId,
      googleMapsUri: googleMapsUri,
      isOpenNow: isOpenNow,
      website: website,
      phone: phone,
      source: source,
      discounts: List.unmodifiable(entries),
      fallbackPriceRange: _fallbackPriceRange,
    );
  }

  /// Merges curated local details (rating, hours, website, phone) onto a spot
  /// without touching the live provider fields.
  CoffeeShopModel copyWith({
    double? rating,
    String? openingHours,
    String? website,
    String? phone,
    String? source,
  }) {
    return CoffeeShopModel(
      id: id,
      name: name,
      area: area,
      tagline: tagline,
      description: description,
      vibeTag: vibeTag,
      openingHours: openingHours ?? this.openingHours,
      rating: rating ?? this.rating,
      categories: categories,
      signatureDrinks: signatureDrinks,
      mustTry: mustTry,
      addressHint: addressHint,
      badges: badges,
      menu: menu,
      latitude: latitude,
      longitude: longitude,
      googlePlaceId: googlePlaceId,
      googleMapsUri: googleMapsUri,
      isOpenNow: isOpenNow,
      website: website ?? this.website,
      phone: phone ?? this.phone,
      source: source ?? this.source,
      discounts: discounts,
      fallbackPriceRange: _fallbackPriceRange,
    );
  }

  /// What Google Maps is asked to find. A name and address resolves to the
  /// real place, which is more reliable than an approximate coordinate pair.
  String get mapsQuery {
    final hint = addressHint.trim();
    final areaName = area.trim();
    final generic = hint.toLowerCase().startsWith('branches') ||
        areaName.toLowerCase().contains('multiple');
    final locality = generic
        ? ''
        : hint.isNotEmpty
            ? hint
            : areaName;
    final parts = <String>[name.trim()];
    if (locality.isNotEmpty) parts.add(locality);
    final joined = parts.where((part) => part.isNotEmpty).join(', ');
    if (!joined.toLowerCase().contains('karachi')) {
      parts.add('Karachi');
    }
    return parts.where((part) => part.isNotEmpty).join(', ');
  }

  bool get isLateNight => categories.contains(ShopCategory.lateNight);
  bool get isWorkspaceFriendly =>
      categories.contains(ShopCategory.workspaceFriendly);

  int get startingPrice {
    if (menu.isEmpty) return 0;
    var low = menu.first.price;
    for (final item in menu) {
      if (item.price > 0 && item.price < low) low = item.price;
    }
    return low;
  }

  int get topPrice {
    if (menu.isEmpty) return 0;
    var high = menu.first.price;
    for (final item in menu) {
      if (item.price > high) high = item.price;
    }
    return high;
  }

  /// Price band derived from the live menu, e.g. `PKR 500 – 900`.
  String get priceRange {
    if (menu.isEmpty) {
      return _fallbackPriceRange.isEmpty
          ? 'Price on request'
          : _fallbackPriceRange;
    }
    final low = startingPrice;
    final high = topPrice;
    if (low <= 0 && high <= 0) return 'Price on request';
    if (low == high) return 'PKR ${formatPkr(low)}';
    return 'PKR ${formatPkr(low)} – ${formatPkr(high)}';
  }

  /// `1250` → `1,250`.
  static String formatPkr(int amount) {
    final digits = amount.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return '${amount < 0 ? '-' : ''}$buffer';
  }

  bool hasCategory(String categoryId) {
    if (categoryId == 'all') return true;
    return categories.any((category) => category.id == categoryId);
  }

  bool matches(String query) {
    if (query.trim().isEmpty) return true;
    final needle = query.toLowerCase();
    return name.toLowerCase().contains(needle) ||
        area.toLowerCase().contains(needle) ||
        vibeTag.toLowerCase().contains(needle) ||
        signatureDrinks.any((drink) => drink.toLowerCase().contains(needle)) ||
        menu.any((item) => item.name.toLowerCase().contains(needle)) ||
        categories
            .any((category) => category.label.toLowerCase().contains(needle));
  }

  // Karachi's rough bounding box, used to reject swapped or zero coordinates.
  static const double karachiMinLat = 24.5;
  static const double karachiMaxLat = 25.3;
  static const double karachiMinLon = 66.6;
  static const double karachiMaxLon = 67.6;

  /// True for a finite lat/lon pair in the global WGS84 range, and not `0,0`.
  static bool isValidLatLon(double? lat, double? lon) {
    if (lat == null || lon == null) return false;
    if (!lat.isFinite || !lon.isFinite) return false;
    if (lat.abs() < 1e-9 && lon.abs() < 1e-9) return false;
    return lat >= -90 && lat <= 90 && lon >= -180 && lon <= 180;
  }

  /// True when [lat]/[lon] are valid and inside Karachi's rough bounds.
  static bool isKnownKarachiCoordinate(double? lat, double? lon) {
    if (!isValidLatLon(lat, lon)) return false;
    return lat! >= karachiMinLat &&
        lat <= karachiMaxLat &&
        lon! >= karachiMinLon &&
        lon <= karachiMaxLon;
  }

  /// True when [value] is a plain `lat,lon` coordinate query.
  static bool isCoordinatePair(String value) =>
      RegExp(r'^-?\d+(\.\d+)?\s*,\s*-?\d+(\.\d+)?$').hasMatch(value.trim());

  /// Returns verified coordinates inside Karachi, or null.
  ///
  /// Fixes an obvious `[lon, lat]` axis swap and rejects `0,0` defaults and
  /// points outside Karachi, so a map link never opens at a random pin.
  static ({double lat, double lon})? verifyCoordinates(
    double? lat,
    double? lon,
  ) {
    if (!isValidLatLon(lat, lon)) return null;
    if (isKnownKarachiCoordinate(lat, lon)) {
      return (lat: lat!, lon: lon!);
    }
    if (isKnownKarachiCoordinate(lon, lat)) {
      debugPrint(
        '[CoffeeShopModel] fixed swapped coordinates: '
        'lat=$lat lon=$lon -> lat=$lon lon=$lat',
      );
      return (lat: lon!, lon: lat!);
    }
    return null;
  }

  static String? _safeGoogleMapsUri(Object? value, double? lat, double? lon) {
    final raw = _nullableString(value);
    if (raw == null) return null;
    final uri = Uri.tryParse(raw);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      return null;
    }
    final query = uri.queryParameters['query']?.trim() ?? '';
    if (isCoordinatePair(query) && !isKnownKarachiCoordinate(lat, lon)) {
      return null;
    }
    return raw;
  }

  static String _nameMapsUri(String name) =>
      'https://www.google.com/maps/search/?api=1&query='
      '${Uri.encodeComponent('$name, Karachi')}';

  factory CoffeeShopModel.fromJson(Map<String, dynamic> json) {
    final name = _string(json['name']);
    final categories = _stringList(json['categories'])
        .map(ShopCategoryX.fromId)
        .whereType<ShopCategory>()
        .toList(growable: false);

    final menu = <CoffeeMenuItemModel>[];
    final rawMenu = json['menu'];
    if (rawMenu is List) {
      for (final entry in rawMenu) {
        if (entry is! Map) continue;
        final item = CoffeeMenuItemModel.fromJson(
          Map<String, dynamic>.from(entry),
        );
        if (item.name.isNotEmpty) menu.add(item);
      }
    }

    final coords = verifyCoordinates(
      _nullableDouble(json['lat'] ?? json['latitude']),
      _nullableDouble(json['lng'] ?? json['lon'] ?? json['longitude']),
    );

    return CoffeeShopModel(
      id: _string(json['id']).isEmpty ? _slug(name) : _string(json['id']),
      name: name,
      area: _string(json['area']),
      tagline: _string(json['tagline']),
      description: _string(json['description']),
      vibeTag: _string(json['vibeTag'] ?? json['vibe']),
      openingHours: _nullableString(json['openingHours'] ?? json['hours']),
      rating: _nullableDouble(json['rating']),
      website: _nullableString(json['website']),
      phone: _nullableString(json['phone']),
      categories: categories.isEmpty
          ? const [ShopCategory.specialtyCoffee]
          : categories,
      signatureDrinks: _stringList(json['signatureDrinks']),
      mustTry: _stringList(json['mustTry']),
      addressHint: _string(json['addressHint'] ?? json['address']),
      badges: _stringList(json['badges']),
      menu: List.unmodifiable(menu),
      latitude: coords?.lat,
      longitude: coords?.lon,
      googlePlaceId: _nullableString(
        json['placeId'] ?? json['googlePlaceId'] ?? json['google_place_id'],
      ),
      googleMapsUri: _safeGoogleMapsUri(
        json['googleMapsUri'],
        coords?.lat,
        coords?.lon,
      ),
      isOpenNow: json['openNow'] is bool ? json['openNow'] as bool : null,
      discounts: _discountsFromJson(json['discounts']),
      fallbackPriceRange: _string(json['priceRange']),
    );
  }

  /// Geoapify category ids that mark a feature as a café.
  static const Set<String> cafeCategories = {
    'catering.cafe',
    'catering.cafe.coffee_shop',
    'catering.cafe.coffee',
  };

  /// Strict café check for one Geoapify GeoJSON feature.
  ///
  /// Rejects unnamed features and anything that is not a café: a feature must
  /// carry a café category, or its OpenStreetMap raw tags must say
  /// `amenity=cafe`, `shop=coffee`, or a cuisine that mentions coffee. Shops,
  /// car dealers, jewellers, salons and other non-café places fail this check.
  static bool isValidCafeFeature(Map<String, dynamic> feature) {
    final rawProps = feature['properties'];
    if (rawProps is! Map) return false;
    final props = Map<String, dynamic>.from(rawProps);
    if (_string(props['name']).isEmpty) return false;

    final categories = props['categories'];
    if (categories is List &&
        categories.any(
          (entry) => entry is String && cafeCategories.contains(entry),
        )) {
      return true;
    }

    final datasource = props['datasource'];
    if (datasource is Map) {
      final raw = datasource['raw'];
      if (raw is Map) {
        if (raw['amenity']?.toString().trim().toLowerCase() == 'cafe') {
          return true;
        }
        if (raw['shop']?.toString().trim().toLowerCase() == 'coffee') {
          return true;
        }
        final cuisine = raw['cuisine'];
        if (cuisine is String && cuisine.toLowerCase().contains('coffee')) {
          return true;
        }
        if (cuisine is List &&
            cuisine.any(
              (entry) =>
                  entry?.toString().toLowerCase().contains('coffee') ?? false,
            )) {
          return true;
        }
      }
    }
    return false;
  }

  /// Parses one GeoJSON feature from a Geoapify Places API v2 reply.
  ///
  /// Returns null unless [isValidCafeFeature] passes and the feature carries
  /// coordinates. Geoapify/OpenStreetMap has no star ratings, so [rating] is
  /// null; hours, website and phone are read from the properties or the raw
  /// OpenStreetMap tags.
  static CoffeeShopModel? fromGeoapify(Map<String, dynamic> feature) {
    if (!isValidCafeFeature(feature)) return null;

    final rawProps = feature['properties'];
    final props = rawProps is Map
        ? Map<String, dynamic>.from(rawProps)
        : const <String, dynamic>{};

    final datasource = props['datasource'];
    Map<String, dynamic> raw = const <String, dynamic>{};
    if (datasource is Map && datasource['raw'] is Map) {
      raw = Map<String, dynamic>.from(datasource['raw'] as Map);
    }

    final id = _string(props['place_id']);
    final name = _string(props['name']);
    var address = _string(props['formatted']);
    if (address.isEmpty) address = _string(props['address_line2']);

    double? rawLat = _nullableDouble(props['lat']);
    double? rawLon = _nullableDouble(props['lon']);
    if (rawLat == null || rawLon == null || !isValidLatLon(rawLat, rawLon)) {
      final geometry = feature['geometry'];
      if (geometry is Map) {
        final coordinates = geometry['coordinates'];
        if (coordinates is List && coordinates.length >= 2) {
          // GeoJSON order is [lon, lat].
          rawLon ??= _nullableDouble(coordinates[0]);
          rawLat ??= _nullableDouble(coordinates[1]);
        }
      }
    }
    final verified = verifyCoordinates(rawLat, rawLon);
    if (verified == null) return null;
    final latitude = verified.lat;
    final longitude = verified.lon;

    final openingHours =
        _text(props['opening_hours']) ?? _text(raw['opening_hours']);

    var website = _text(props['website']) ?? _text(raw['website']);
    if (website != null &&
        !RegExp(r'^https?://', caseSensitive: false).hasMatch(website)) {
      website = 'https://$website';
    }

    final contact = props['contact'];
    final phone = (contact is Map ? _text(contact['phone']) : null) ??
        _text(raw['phone']) ??
        _text(raw['mobile']);

    final area = _areaFromAddress(address);

    return CoffeeShopModel(
      id: id.isEmpty ? _slug(name) : id,
      name: name,
      area: area,
      tagline: area.isEmpty
          ? 'Specialty coffee · Karachi'
          : 'Specialty coffee · $area',
      description:
          'Live listing from Geoapify. Check the address, coordinates and '
          'card discounts before you head out.',
      vibeTag: 'Geoapify listing',
      openingHours: openingHours,
      rating: null,
      website: website,
      phone: phone,
      source: 'Geoapify',
      categories: const [ShopCategory.specialtyCoffee],
      signatureDrinks: const [],
      mustTry: const [],
      addressHint: address,
      badges: const [],
      latitude: latitude,
      longitude: longitude,
      googleMapsUri: _nameMapsUri(name),
      isOpenNow: null,
    );
  }

  /// Parses every `features` entry of a Geoapify reply, dropping invalid or
  /// non-café features (null entries).
  static List<CoffeeShopModel> listFromGeoapifyResponse(
    Map<String, dynamic> json,
  ) {
    final features = json['features'];
    if (features is! List) return const [];
    final shops = <CoffeeShopModel>[];
    for (final entry in features) {
      if (entry is! Map) continue;
      final shop = CoffeeShopModel.fromGeoapify(
        Map<String, dynamic>.from(entry),
      );
      if (shop != null) shops.add(shop);
    }
    return List.unmodifiable(shops);
  }

  /// Parses one place from a Google Places API (New) `places:searchText` reply.
  factory CoffeeShopModel.fromGooglePlaces(Map<String, dynamic> json) {
    return CoffeeShopModel._fromPlaceJson(json);
  }

  /// Old name for [CoffeeShopModel.fromGooglePlaces], kept for callers and
  /// tests that predate the Geoapify provider.
  factory CoffeeShopModel.fromPlaceJson(Map<String, dynamic> json) {
    return CoffeeShopModel._fromPlaceJson(json);
  }

  static CoffeeShopModel _fromPlaceJson(Map<String, dynamic> json) {
    final id = _string(json['id']);
    final name = _string(_displayName(json['displayName']));
    final address = _string(json['formattedAddress']);

    final hours = json['currentOpeningHours'];
    final hoursMap = hours is Map ? Map<String, dynamic>.from(hours) : null;
    final openingHours = <String>[];
    final rawWeek = hoursMap?['weekdayDescriptions'];
    if (rawWeek is List) {
      for (final entry in rawWeek) {
        final line = entry?.toString().trim() ?? '';
        if (line.isNotEmpty) openingHours.add(line);
      }
    }

    double? rawLat;
    double? rawLon;
    final location = json['location'];
    if (location is Map) {
      rawLat = _nullableDouble(location['latitude']);
      rawLon = _nullableDouble(location['longitude']);
    }
    final verified = verifyCoordinates(rawLat, rawLon);

    final area = _areaFromAddress(address);
    final openNow = hoursMap?['openNow'];

    return CoffeeShopModel(
      id: id.isEmpty ? _slug(name) : id,
      googlePlaceId: id.isEmpty ? null : id,
      name: name,
      area: area,
      tagline: area.isEmpty
          ? 'Specialty coffee · Karachi'
          : 'Specialty coffee · $area',
      description:
          'Live listing from Google Places. Check today\'s hours, rating and '
          'card discounts before you head out.',
      vibeTag: 'Google Places listing',
      openingHours: openingHours.isEmpty ? null : openingHours.join('\n'),
      rating: _nullableDouble(json['rating']),
      website: _nullableString(json['websiteUri']),
      phone: _nullableString(json['nationalPhoneNumber']),
      source: 'Google Fallback',
      categories: const [ShopCategory.specialtyCoffee],
      signatureDrinks: const [],
      mustTry: const [],
      addressHint: address,
      badges: const [],
      latitude: verified?.lat,
      longitude: verified?.lon,
      googleMapsUri: _safeGoogleMapsUri(
        json['googleMapsUri'],
        verified?.lat,
        verified?.lon,
      ),
      isOpenNow: openNow is bool ? openNow : null,
    );
  }

  static Object? _displayName(Object? value) {
    if (value is Map) return value['text'];
    return value;
  }

  static List<BankDiscountModel> _discountsFromJson(Object? value) {
    if (value is! List) return const [];
    final offers = <BankDiscountModel>[];
    for (final entry in value) {
      if (entry is! Map) continue;
      final offer =
          BankDiscountModel.fromJson(Map<String, dynamic>.from(entry));
      if (offer.isValid) offers.add(offer);
    }
    return List.unmodifiable(offers);
  }

  /// Neighbourhoods recognised inside a Google formatted address, longest
  /// names first so `DHA Phase 6` wins over `DHA`.
  static const List<String> _knownAreas = [
    'DHA Phase 8',
    'DHA Phase 7',
    'DHA Phase 6',
    'DHA Phase 5',
    'DHA Phase 4',
    'DHA Phase 2',
    'DHA Phase 1',
    'DHA',
    'Clifton',
    'North Nazimabad',
    'Bahadurabad',
    'Tipu Sultan',
    'Gulshan-e-Iqbal',
    'Gulshan',
    'Shahbaz Commercial',
    'PECHS',
    'Saddar',
    'Tariq Road',
    'Korangi',
    'Malir',
    'Gulistan-e-Johar',
    'Federal B Area',
    'Nazimabad',
    'Bath Island',
  ];

  static String _areaFromAddress(String address) {
    final lower = address.toLowerCase();
    if (lower.isNotEmpty) {
      for (final area in _knownAreas) {
        if (lower.contains(area.toLowerCase())) return area;
      }
      final parts = address
          .split(',')
          .map((part) => part.trim())
          .where((part) => part.isNotEmpty)
          .toList();
      for (var i = 0; i < parts.length; i++) {
        if (parts[i].toLowerCase() == 'karachi' && i > 0) return parts[i - 1];
      }
      if (parts.isNotEmpty) return parts.first;
    }
    return 'Karachi';
  }

  static String _string(Object? value) => value?.toString().trim() ?? '';

  static String? _text(Object? value) {
    if (value is String) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
    return null;
  }

  static String? _nullableString(Object? value) {
    final text = _string(value);
    return text.isEmpty ? null : text;
  }

  static double? _nullableDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value == null) return null;
    return double.tryParse(value.toString());
  }

  static List<String> _stringList(Object? value) {
    if (value is! List) return const [];
    return value
        .map((entry) => entry?.toString().trim() ?? '')
        .where((entry) => entry.isNotEmpty)
        .toList(growable: false);
  }

  static String _slug(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-|-$'), '');
}
