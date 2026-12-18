import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/coffee_shop_model.dart';

/// Provider names shown in the app's source badge and status line.
class PlacesSource {
  static const String geoapify = 'Geoapify';
  static const String googleFallback = 'Google Fallback';
  static const String offlineCache = 'Offline Cache';
}

/// Which live provider is tried first, and the keys compiled into the app.
///
/// Keys are passed at build time with `--dart-define`:
/// `--dart-define=GEOAPIFY_API_KEY=your-key`
/// `--dart-define=GOOGLE_PLACES_API_KEY=your-key`
class PlacesConfig {
  PlacesConfig._();

  /// `true` → Geoapify Places API v2 first, Google Places (New) as fallback.
  /// `false` → Google Places (New) first, Geoapify as fallback.
  static const bool useGeoapifyPrimary = true;

  static const String geoapifyApiKey = String.fromEnvironment(
    'GEOAPIFY_API_KEY',
    defaultValue: '2a52c9add1cf4f7681bc33c52f533933',
  );

  /// Preserved for the Google Places fallback / callback path. Empty means
  /// the Google fallback is skipped.
  static const String googlePlacesApiKey = String.fromEnvironment(
    'GOOGLE_PLACES_API_KEY',
  );

  /// True when a key is missing or still the sample placeholder text.
  static bool isPlaceholderKey(String key) {
    final trimmed = key.trim();
    if (trimmed.isEmpty) return true;
    final upper = trimmed.toUpperCase();
    return upper == 'YOUR_GEOAPIFY_API_KEY' ||
        upper == 'YOUR_GOOGLE_PLACES_API_KEY';
  }
}

/// A Karachi neighbourhood that can narrow the coffee spot search.
///
/// Each neighbourhood chip maps to a Geoapify circle filter
/// (`circle:<lon>,<lat>,<radiusMeters>`) so spots outside Saddar, Clifton
/// and DHA are not cut off.
class PlaceArea {
  const PlaceArea({
    required this.id,
    required this.label,
    required this.matchTerms,
    this.latitude,
    this.longitude,
    this.radiusMeters = 0,
  });

  final String id;
  final String label;

  /// Area name sent inside the Google Places `textQuery`, e.g. `Clifton`.
  String get queryArea => label;

  /// Circle centre and radius used by Geoapify's `filter=circle:` query.
  final double? latitude;
  final double? longitude;
  final double radiusMeters;

  bool get hasCenter => latitude != null && longitude != null;

  /// Lowercase terms matched against a shop's area and address when the list
  /// is filtered on the device (for example the offline fallback list).
  final List<String> matchTerms;

  bool matches(CoffeeShopModel shop) {
    if (matchTerms.isEmpty) return true;
    final haystack = '${shop.area} ${shop.addressHint}'.toLowerCase();
    return matchTerms.any(haystack.contains);
  }

  /// Finds the area whose `queryArea` (or id) equals [name], ignoring case.
  static PlaceArea? byName(String? name) {
    final key = name?.trim().toLowerCase() ?? '';
    if (key.isEmpty) return null;
    for (final area in PlaceArea.areas) {
      if (area.id == 'all') continue;
      if (area.label.toLowerCase() == key || area.id == key) return area;
    }
    return null;
  }

  /// Neighbourhood chips shown above the directory. `all` is the default and
  /// uses the Karachi bounding box.
  static const List<PlaceArea> areas = [
    PlaceArea(id: 'all', label: 'All Karachi', matchTerms: []),
    PlaceArea(
      id: 'north_nazimabad',
      label: 'North Nazimabad',
      matchTerms: ['north nazimabad', 'nazimabad'],
      latitude: 24.940,
      longitude: 67.038,
      radiusMeters: 4000,
    ),
    PlaceArea(
      id: 'dha_clifton',
      label: 'DHA / Clifton',
      matchTerms: ['dha', 'defence', 'clifton'],
      latitude: 24.812,
      longitude: 67.055,
      radiusMeters: 5000,
    ),
    PlaceArea(
      id: 'gulshan_johar',
      label: 'Gulshan / Johar',
      matchTerms: ['gulshan', 'johar'],
      latitude: 24.918,
      longitude: 67.098,
      radiusMeters: 4500,
    ),
    PlaceArea(
      id: 'bahadurabad',
      label: 'Bahadurabad',
      matchTerms: ['bahadurabad', 'tipu sultan'],
      latitude: 24.878,
      longitude: 67.071,
      radiusMeters: 3500,
    ),
  ];

  /// Returns the matching area, or null for "All Karachi".
  static PlaceArea? areaById(String id) {
    final key = id.trim().toLowerCase();
    if (key.isEmpty || key == 'all') return null;
    for (final area in areas) {
      if (area.id == key) return area;
    }
    return null;
  }
}

/// A user-safe failure while talking to a places provider.
class PlacesApiException implements Exception {
  const PlacesApiException(
    this.message, {
    this.statusCode,
    this.missingApiKey = false,
  });

  final String message;
  final int? statusCode;
  final bool missingApiKey;

  @override
  String toString() => 'PlacesApiException($statusCode): $message';
}

/// Shared contract for every live coffee spot provider. A provider returns an
/// empty list when the area has no cafés; any failure throws so the
/// controller can move on to the next provider.
abstract class CoffeePlacesProvider {
  /// Shown in the UI source badge, e.g. `Geoapify`.
  String get sourceLabel;

  /// False when the key is absent or still a placeholder. Callers can skip
  /// the provider without a network round trip.
  bool get hasApiKey;

  Future<List<CoffeeShopModel>> searchCoffeeShops({
    String? area,
    double? latitude,
    double? longitude,
    double? radiusMeters,
  });

  void dispose();
}

/// Primary provider: Geoapify Places API v2 (`catering.cafe`).
///
/// Endpoint: `GET https://api.geoapify.com/v2/places` with `categories`,
/// `filter`, `limit` and `apiKey`. The default filter is the Karachi
/// bounding box; a neighbourhood chip switches to its
/// `filter=circle:<lon>,<lat>,<radiusMeters>` so North Nazimabad, Gulshan and
/// Bahadurabad spots are not cut off by a low limit.
class GeoapifyCoffeeService implements CoffeePlacesProvider {
  GeoapifyCoffeeService({
    http.Client? client,
    String? apiKey,
    String endpoint = placesEndpoint,
    Duration timeout = const Duration(seconds: 14),
  })  : _client = client ?? http.Client(),
        _apiKey = apiKey ?? PlacesConfig.geoapifyApiKey,
        _endpoint = endpoint,
        _timeout = timeout;

  static const String placesEndpoint = 'https://api.geoapify.com/v2/places';

  static const String categories = 'catering.cafe';

  /// Karachi bounding box as `lon1,lat1,lon2,lat2`.
  static const String karachiRect = 'rect:66.90,24.75,67.25,25.05';

  /// Geoapify allows up to 500 per request; 200 covers all Karachi cafés
  /// without letting Saddar, Clifton and DHA fill every slot.
  static const int defaultLimit = 200;

  final http.Client _client;
  final String _apiKey;
  final String _endpoint;
  final Duration _timeout;

  @override
  String get sourceLabel => PlacesSource.geoapify;

  @override
  bool get hasApiKey => !PlacesConfig.isPlaceholderKey(_apiKey);

  String get endpoint => _endpoint;

  /// Builds the request URI.
  ///
  /// An explicit centre + [radiusMeters] uses `filter=circle:`; otherwise a
  /// known neighbourhood [area] uses its own circle centre and radius; all
  /// other searches use the Karachi bounding box.
  Uri buildUri({
    String? area,
    double? latitude,
    double? longitude,
    double? radiusMeters,
  }) {
    final params = <String, String>{'categories': categories};

    final hasCenter = latitude != null && longitude != null;
    if (hasCenter && radiusMeters != null && radiusMeters > 0) {
      params['filter'] =
          'circle:${_coord(longitude)},${_coord(latitude)},${radiusMeters.round()}';
    } else {
      final center = PlaceArea.byName(area);
      if (center != null && center.hasCenter && center.radiusMeters > 0) {
        params['filter'] = 'circle:${_coord(center.longitude!)},'
            '${_coord(center.latitude!)},${center.radiusMeters.round()}';
      } else {
        params['filter'] = karachiRect;
      }
    }

    params['limit'] = '$defaultLimit';
    params['apiKey'] = _apiKey.trim();
    return Uri.parse(_endpoint).replace(queryParameters: params);
  }

  static String _coord(double value) =>
      value == value.roundToDouble() ? value.toStringAsFixed(1) : '$value';

  @override
  Future<List<CoffeeShopModel>> searchCoffeeShops({
    String? area,
    double? latitude,
    double? longitude,
    double? radiusMeters,
  }) async {
    if (!hasApiKey) {
      throw const PlacesApiException(
        'Geoapify API key is not set. Add GEOAPIFY_API_KEY with --dart-define '
        'to load live coffee spots.',
        missingApiKey: true,
      );
    }

    final uri = buildUri(
      area: area,
      latitude: latitude,
      longitude: longitude,
      radiusMeters: radiusMeters,
    );

    try {
      final response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(_timeout);

      dynamic decoded;
      try {
        // Decode as UTF-8 even when the server omits the charset, so names
        // with accents or dashes (Café, –) survive.
        decoded =
            jsonDecode(utf8.decode(response.bodyBytes, allowMalformed: true));
      } catch (_) {
        decoded = null;
      }

      if (response.statusCode != 200) {
        throw PlacesApiException(
          _readableError(response.statusCode, decoded),
          statusCode: response.statusCode,
        );
      }

      if (decoded is! Map) {
        throw const PlacesApiException(
          'Geoapify sent a reply we could not read.',
        );
      }

      final parsed = CoffeeShopModel.listFromGeoapifyResponse(
        Map<String, dynamic>.from(decoded),
      );
      final shops = <CoffeeShopModel>[];
      final seenIds = <String>{};
      for (final shop in parsed) {
        if (shop.id.isNotEmpty && !seenIds.add(shop.id)) continue;
        shops.add(shop);
      }
      return List.unmodifiable(shops);
    } on PlacesApiException {
      rethrow;
    } on TimeoutException {
      throw const PlacesApiException(
        'Geoapify took too long to answer. Check your connection and try '
        'again.',
      );
    } catch (_) {
      throw const PlacesApiException(
        'Could not reach Geoapify. Check your connection.',
      );
    }
  }

  static String _readableError(int statusCode, dynamic decoded) {
    String? apiMessage;
    if (decoded is Map) {
      final message = decoded['message'] ?? decoded['error'];
      if (message is String && message.trim().isNotEmpty) {
        apiMessage = message.trim();
      } else if (message is Map && message['message'] != null) {
        apiMessage = message['message'].toString();
      }
    }
    return switch (statusCode) {
      400 =>
        'Geoapify rejected the search'
            '${apiMessage == null ? '.' : ': $apiMessage'}',
      401 || 403 =>
        'Geoapify refused the API key. Check that the key is valid and that '
            'Places API v2 is enabled for it.',
      429 =>
        'Geoapify quota or rate limit reached. Try again later or add more '
            'credits.',
      _ => 'Geoapify is unavailable right now (HTTP $statusCode).',
    };
  }

  @override
  void dispose() => _client.close();
}

/// Preserved fallback provider: Google Places API (New) Text Search.
///
/// The API key is compiled in with
/// `--dart-define=GOOGLE_PLACES_API_KEY=your-key`. When the key is empty or a
/// placeholder the service throws a [PlacesApiException] with
/// `missingApiKey: true`, so the controller skips straight to the next
/// provider or the bundled fallback list.
class GooglePlacesCoffeeService implements CoffeePlacesProvider {
  GooglePlacesCoffeeService({
    http.Client? client,
    String? apiKey,
    String endpoint = searchEndpoint,
    Duration timeout = const Duration(seconds: 14),
  })  : _client = client ?? http.Client(),
        _apiKey = apiKey ?? defaultApiKey,
        _endpoint = endpoint,
        _timeout = timeout;

  static const String searchEndpoint =
      'https://places.googleapis.com/v1/places:searchText';

  /// Only the fields the app renders. No spaces are allowed in a field mask.
  static const String fieldMask =
      'places.id,places.displayName,places.formattedAddress,'
      'places.currentOpeningHours,places.rating,places.googleMapsUri,'
      'places.location';

  static const String defaultQuery = 'specialty coffee Karachi';

  static const String defaultApiKey = PlacesConfig.googlePlacesApiKey;

  static const List<PlaceArea> areas = PlaceArea.areas;

  /// Returns the matching area, or null for "All areas".
  static PlaceArea? areaById(String id) => PlaceArea.areaById(id);

  /// `null`/`all` → `specialty coffee Karachi`;
  /// `Clifton` → `specialty coffee Clifton Karachi`.
  static String buildQuery({String? area}) {
    final trimmed = area?.trim() ?? '';
    final lower = trimmed.toLowerCase();
    if (trimmed.isEmpty || lower == 'all' || lower == 'all areas') {
      return defaultQuery;
    }
    return 'specialty coffee $trimmed Karachi';
  }

  final http.Client _client;
  final String _apiKey;
  final String _endpoint;
  final Duration _timeout;

  @override
  String get sourceLabel => PlacesSource.googleFallback;

  String get endpoint => _endpoint;

  @override
  bool get hasApiKey => !PlacesConfig.isPlaceholderKey(_apiKey);

  @override
  Future<List<CoffeeShopModel>> searchCoffeeShops({
    String? area,
    double? latitude,
    double? longitude,
    double? radiusMeters,
  }) async {
    if (!hasApiKey) {
      throw const PlacesApiException(
        'Google Places API key is not set. Add GOOGLE_PLACES_API_KEY with '
        '--dart-define to use the Google fallback.',
        missingApiKey: true,
      );
    }

    final textQuery = buildQuery(area: area);

    try {
      final response = await _client
          .post(
            Uri.parse(_endpoint),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'X-Goog-Api-Key': _apiKey.trim(),
              'X-Goog-FieldMask': fieldMask,
            },
            body: jsonEncode(<String, dynamic>{
              'textQuery': textQuery,
              'languageCode': 'en',
              'regionCode': 'PK',
              'pageSize': 20,
              // Bias results to Karachi so nearby cities do not leak in.
              'locationBias': <String, dynamic>{
                'circle': <String, dynamic>{
                  'center': <String, dynamic>{
                    'latitude': 24.8607,
                    'longitude': 67.0011,
                  },
                  'radius': 30000.0,
                },
              },
            }),
          )
          .timeout(_timeout);

      dynamic decoded;
      try {
        // Decode as UTF-8 even when the server omits the charset, so names
        // with accents or dashes (Café, –) survive.
        decoded =
            jsonDecode(utf8.decode(response.bodyBytes, allowMalformed: true));
      } catch (_) {
        decoded = null;
      }

      if (response.statusCode != 200) {
        throw PlacesApiException(
          _readableError(response.statusCode, decoded),
          statusCode: response.statusCode,
        );
      }

      if (decoded is! Map) {
        throw const PlacesApiException(
          'Google Places sent a reply we could not read.',
        );
      }

      final rawPlaces = decoded['places'];
      if (rawPlaces is! List) return const [];

      final shops = <CoffeeShopModel>[];
      for (final entry in rawPlaces) {
        if (entry is! Map) continue;
        final shop = CoffeeShopModel.fromGooglePlaces(
          Map<String, dynamic>.from(entry),
        );
        if (shop.name.isNotEmpty) shops.add(shop);
      }
      return List.unmodifiable(shops);
    } on PlacesApiException {
      rethrow;
    } on TimeoutException {
      throw const PlacesApiException(
        'Google Places took too long to answer. Check your connection and '
        'try again.',
      );
    } catch (_) {
      throw const PlacesApiException(
        'Could not reach Google Places. Check your connection.',
      );
    }
  }

  static String _readableError(int statusCode, dynamic decoded) {
    String? apiMessage;
    if (decoded is Map && decoded['error'] is Map) {
      apiMessage = decoded['error']['message']?.toString();
    }
    return switch (statusCode) {
      400 =>
        'Google Places rejected the search'
            '${apiMessage == null ? '.' : ': $apiMessage'}',
      401 || 403 =>
        'Google Places refused the API key. Check that Places API (New) is '
            'enabled for this key.',
      429 => 'Google Places rate limit reached. Try again in a moment.',
      _ => 'Google Places is unavailable right now (HTTP $statusCode).',
    };
  }

  @override
  void dispose() => _client.close();
}

/// Backwards-compatible name for [GooglePlacesCoffeeService].
class PlacesCoffeeService extends GooglePlacesCoffeeService {
  PlacesCoffeeService({
    super.client,
    super.apiKey,
    super.endpoint,
    super.timeout,
  });
}
