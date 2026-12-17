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
    required this.openingHours,
    required this.rating,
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
  final String openingHours;
  final double rating;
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

  bool get hasCoordinates => latitude != null && longitude != null;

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
      discounts: List.unmodifiable(entries),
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
    return [name, if (locality.isNotEmpty) locality, 'Karachi'].join(', ');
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

    return CoffeeShopModel(
      id: _string(json['id']).isEmpty ? _slug(name) : _string(json['id']),
      name: name,
      area: _string(json['area']),
      tagline: _string(json['tagline']),
      description: _string(json['description']),
      vibeTag: _string(json['vibeTag'] ?? json['vibe']),
      openingHours: _string(json['openingHours'] ?? json['hours']),
      rating: _double(json['rating']),
      categories: categories.isEmpty
          ? const [ShopCategory.specialtyCoffee]
          : categories,
      signatureDrinks: _stringList(json['signatureDrinks']),
      mustTry: _stringList(json['mustTry']),
      addressHint: _string(json['addressHint'] ?? json['address']),
      badges: _stringList(json['badges']),
      menu: List.unmodifiable(menu),
      latitude: _nullableDouble(json['lat'] ?? json['latitude']),
      longitude: _nullableDouble(json['lng'] ?? json['lon'] ?? json['longitude']),
      googlePlaceId: _nullableString(
        json['placeId'] ?? json['googlePlaceId'] ?? json['google_place_id'],
      ),
      googleMapsUri: _nullableString(json['googleMapsUri']),
      isOpenNow: json['openNow'] is bool ? json['openNow'] as bool : null,
      discounts: _discountsFromJson(json['discounts']),
      fallbackPriceRange: _string(json['priceRange']),
    );
  }

  /// Parses one GeoJSON feature from a Geoapify Places API v2 reply.
  ///
  /// Unnamed entries keep an empty [name]; the provider skips them. When the
  /// feature has coordinates a key-free Google Maps search link is built from
  /// them.
  factory CoffeeShopModel.fromGeoapify(Map<String, dynamic> feature) {
    final rawProps = feature['properties'];
    final props = rawProps is Map
        ? Map<String, dynamic>.from(rawProps)
        : const <String, dynamic>{};

    final id = _string(props['place_id']);
    final name = _string(props['name']);
    var address = _string(props['formatted']);
    if (address.isEmpty) address = _string(props['address_line2']);

    double? latitude = _nullableDouble(props['lat']);
    double? longitude = _nullableDouble(props['lon']);
    if (latitude == null || longitude == null) {
      final geometry = feature['geometry'];
      if (geometry is Map) {
        final coordinates = geometry['coordinates'];
        if (coordinates is List && coordinates.length >= 2) {
          longitude ??= _nullableDouble(coordinates[0]);
          latitude ??= _nullableDouble(coordinates[1]);
        }
      }
    }

    final area = _areaFromAddress(address);
    // Search by name and address so Google Maps opens the named place. Fall
    // back to coordinates only when there is no name to search for.
    final locality = address.isNotEmpty ? address : area;
    final String query;
    if (name.isEmpty) {
      query = locality;
    } else if (locality.isEmpty) {
      query = name;
    } else if (locality.toLowerCase().startsWith(name.toLowerCase())) {
      // Geoapify often puts the name at the start of the formatted address.
      query = locality;
    } else {
      query = '$name, $locality';
    }
    final mapsUri = query.isNotEmpty
        ? 'https://www.google.com/maps/search/?api=1&query='
            '${Uri.encodeQueryComponent(query)}'
        : latitude != null && longitude != null
            ? 'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude'
            : null;

    return CoffeeShopModel(
      id: id.isEmpty ? _slug(name) : id,
      name: name,
      area: area,
      tagline:
          area.isEmpty ? 'Specialty coffee · Karachi' : 'Specialty coffee · $area',
      description:
          'Live listing from Geoapify. Check the address, coordinates and '
          'card discounts before you head out.',
      vibeTag: 'Geoapify listing',
      openingHours: '',
      rating: _double(props['rating']),
      categories: const [ShopCategory.specialtyCoffee],
      signatureDrinks: const [],
      mustTry: const [],
      addressHint: address,
      badges: const [],
      latitude: latitude,
      longitude: longitude,
      googleMapsUri: mapsUri,
      isOpenNow: null,
    );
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

    double? latitude;
    double? longitude;
    final location = json['location'];
    if (location is Map) {
      latitude = _nullableDouble(location['latitude']);
      longitude = _nullableDouble(location['longitude']);
    }

    final area = _areaFromAddress(address);
    final openNow = hoursMap?['openNow'];

    return CoffeeShopModel(
      id: id.isEmpty ? _slug(name) : id,
      googlePlaceId: id.isEmpty ? null : id,
      name: name,
      area: area,
      tagline:
          area.isEmpty ? 'Specialty coffee · Karachi' : 'Specialty coffee · $area',
      description:
          'Live listing from Google Places. Check today\'s hours, rating and '
          'card discounts before you head out.',
      vibeTag: 'Google Places listing',
      openingHours: openingHours.join('\n'),
      rating: _double(json['rating']),
      categories: const [ShopCategory.specialtyCoffee],
      signatureDrinks: const [],
      mustTry: const [],
      addressHint: address,
      badges: const [],
      latitude: latitude,
      longitude: longitude,
      googleMapsUri: _nullableString(json['googleMapsUri']),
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
      final offer = BankDiscountModel.fromJson(Map<String, dynamic>.from(entry));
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

  static String? _nullableString(Object? value) {
    final text = _string(value);
    return text.isEmpty ? null : text;
  }

  static double _double(Object? value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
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
