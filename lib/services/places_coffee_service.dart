import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/coffee_shop_model.dart';

/// A Karachi neighbourhood that can narrow the Places search.
class PlaceArea {
  const PlaceArea({
    required this.id,
    required this.label,
    required this.matchTerms,
  });

  final String id;
  final String label;

  /// Area name sent inside the Places `textQuery`, e.g. `Clifton`.
  String get queryArea => label;

  /// Lowercase terms matched against a shop's area and address when the list
  /// is filtered on the device (for example the offline fallback list).
  final List<String> matchTerms;

  bool matches(CoffeeShopModel shop) {
    if (matchTerms.isEmpty) return true;
    final haystack = '${shop.area} ${shop.addressHint}'.toLowerCase();
    return matchTerms.any(haystack.contains);
  }
}

/// A user-safe failure while talking to Google Places.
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

/// Fetches live Karachi coffee shops from Google Places API (New) Text Search.
///
/// The API key is compiled in with
/// `--dart-define=GOOGLE_PLACES_API_KEY=your-key`. When the key is empty the
/// service throws a [PlacesApiException] with `missingApiKey: true`, so the
/// controller can show the bundled fallback list instead.
class PlacesCoffeeService {
  PlacesCoffeeService({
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

  static const String defaultApiKey = String.fromEnvironment(
    'GOOGLE_PLACES_API_KEY',
  );

  /// Neighbourhood chips shown above the directory. `all` is the default.
  static const List<PlaceArea> areas = [
    PlaceArea(id: 'all', label: 'All areas', matchTerms: []),
    PlaceArea(id: 'dha', label: 'DHA', matchTerms: ['dha', 'defence']),
    PlaceArea(id: 'clifton', label: 'Clifton', matchTerms: ['clifton']),
    PlaceArea(
      id: 'north_nazimabad',
      label: 'North Nazimabad',
      matchTerms: ['north nazimabad'],
    ),
    PlaceArea(
      id: 'bahadurabad',
      label: 'Bahadurabad',
      matchTerms: ['bahadurabad'],
    ),
    PlaceArea(
      id: 'tipu_sultan',
      label: 'Tipu Sultan',
      matchTerms: ['tipu sultan'],
    ),
    PlaceArea(id: 'gulshan', label: 'Gulshan', matchTerms: ['gulshan']),
  ];

  /// Returns the matching area, or null for "All areas".
  static PlaceArea? areaById(String id) {
    final key = id.trim().toLowerCase();
    if (key.isEmpty || key == 'all') return null;
    for (final area in areas) {
      if (area.id == key) return area;
    }
    return null;
  }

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

  String get endpoint => _endpoint;

  bool get hasApiKey => _apiKey.trim().isNotEmpty;

  Future<List<CoffeeShopModel>> searchCoffeeShops({
    String? area,
    String? query,
    int pageSize = 20,
  }) async {
    final key = _apiKey.trim();
    if (key.isEmpty) {
      throw const PlacesApiException(
        'Google Places API key is not set. Add GOOGLE_PLACES_API_KEY with '
        '--dart-define to load live coffee spots.',
        missingApiKey: true,
      );
    }

    final textQuery = (query ?? buildQuery(area: area)).trim();

    try {
      final response = await _client
          .post(
            Uri.parse(_endpoint),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'X-Goog-Api-Key': key,
              'X-Goog-FieldMask': fieldMask,
            },
            body: jsonEncode(<String, dynamic>{
              'textQuery': textQuery,
              'languageCode': 'en',
              'regionCode': 'PK',
              'pageSize': pageSize.clamp(1, 20).toInt(),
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
        decoded = jsonDecode(utf8.decode(response.bodyBytes, allowMalformed: true));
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
        final shop = CoffeeShopModel.fromPlaceJson(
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

  void dispose() => _client.close();
}
