import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:karachi_coffee_compass/controllers/shop_directory_controller.dart';
import 'package:karachi_coffee_compass/models/bank_discount_model.dart';
import 'package:karachi_coffee_compass/models/coffee_shop_model.dart';
import 'package:karachi_coffee_compass/services/api_config.dart';
import 'package:karachi_coffee_compass/services/cafes_service.dart';
import 'package:karachi_coffee_compass/services/discounts_service.dart';
import 'package:karachi_coffee_compass/services/maps_service.dart';
import 'package:karachi_coffee_compass/services/places_coffee_service.dart';

const Map<String, dynamic> _placesPayload = {
  'places': [
    {
      'id': 'ChIJ_floc',
      'displayName': {'text': 'FLOC', 'languageCode': 'en'},
      'formattedAddress':
          'Khayaban-e-Ittehad, DHA Phase 5, Karachi, Sindh, Pakistan',
      'currentOpeningHours': {
        'openNow': true,
        'weekdayDescriptions': [
          'Monday: 8:00 AM – 12:00 AM',
          'Tuesday: 8:00 AM – 12:00 AM',
        ],
      },
      'rating': 4.7,
      'googleMapsUri': 'https://maps.google.com/?cid=123',
      'location': {'latitude': 24.818757, 'longitude': 67.039538},
    },
    {
      'id': 'ChIJ_esquires',
      'displayName': {'text': 'Esquires Coffee'},
      'formattedAddress': 'Clifton Block 4, Karachi, Sindh, Pakistan',
      'currentOpeningHours': {'openNow': false},
      'rating': 4.4,
      'googleMapsUri': 'https://maps.google.com/?cid=456',
      'location': {'latitude': 24.81345, 'longitude': 67.02986},
    },
  ],
};

const Map<String, dynamic> _geoapifyPayload = {
  'type': 'FeatureCollection',
  'features': [
    {
      'type': 'Feature',
      'properties': {
        'place_id': 'geo_floc_1',
        'name': 'FLOC',
        'categories': ['catering.cafe', 'catering.cafe.coffee_shop'],
        'formatted':
            'Khayaban-e-Ittehad, DHA Phase 5, Karachi, Sindh, Pakistan',
        'address_line2': 'DHA Phase 5, Karachi, Sindh, Pakistan',
        'lat': 24.818757,
        'lon': 67.039538,
        'opening_hours': 'Mo-Su 08:00-24:00',
        'website': 'floc.example.com',
        'contact': {'phone': '+92 21 111 222 333'},
      },
      'geometry': {
        'type': 'Point',
        'coordinates': [67.039538, 24.818757],
      },
    },
    {
      'type': 'Feature',
      'properties': {
        'place_id': 'geo_esquires_1',
        'name': 'Esquires Coffee',
        'categories': ['catering.cafe.coffee'],
        'address_line2': 'Clifton Block 4, Karachi, Sindh, Pakistan',
        'lat': 24.81345,
        'lon': 67.02986,
      },
      'geometry': {
        'type': 'Point',
        'coordinates': [67.02986, 24.81345],
      },
    },
    {
      'type': 'Feature',
      'properties': {
        'place_id': 'geo_raw_cafe',
        'name': 'Raw Tag Cafe',
        'categories': ['commercial.food_and_drink'],
        'address_line2': 'Saddar, Karachi, Sindh, Pakistan',
        'lat': 24.86,
        'lon': 67.02,
        'datasource': {
          'raw': {
            'amenity': 'cafe',
            'opening_hours': 'Mo-Fr 09:00-18:00',
            'website': 'https://rawcafe.example.com',
            'phone': '+92 21 555 0000',
          },
        },
      },
      'geometry': {
        'type': 'Point',
        'coordinates': [67.02, 24.86],
      },
    },
    {
      'type': 'Feature',
      'properties': {
        'place_id': 'geo_unnamed',
        'categories': ['catering.cafe'],
        'lat': 24.8,
        'lon': 67.0,
      },
    },
    {
      'type': 'Feature',
      'properties': {
        'place_id': 'geo_store',
        'name': 'Karachi General Store',
        'categories': ['commercial.supermarket', 'commercial'],
        'lat': 24.81,
        'lon': 67.01,
      },
    },
    {
      'type': 'Feature',
      'properties': {
        'place_id': 'geo_car_dealer',
        'name': 'Karachi Motors',
        'categories': ['commercial.vehicle.car_dealer'],
        'lat': 24.82,
        'lon': 67.02,
      },
    },
    {
      'type': 'Feature',
      'properties': {
        'place_id': 'geo_jeweler',
        'name': 'Gold Palace Jewellers',
        'categories': ['commercial.jewelry'],
        'lat': 24.83,
        'lon': 67.03,
      },
    },
    {
      'type': 'Feature',
      'properties': {
        'place_id': 'geo_salon',
        'name': 'Glow Beauty Salon',
        'categories': ['commercial.beauty.salon'],
        'lat': 24.84,
        'lon': 67.04,
      },
    },
  ],
};

const Map<String, dynamic> _fallbackCafes = {
  'shops': [
    {
      'id': 'floc',
      'name': 'FLOC',
      'area': 'DHA Phase 5',
      'addressHint': 'Khayaban-e-Ittehad, DHA Phase 5',
      'lat': 24.818757,
      'lng': 67.039538,
    },
    {
      'id': 'drop',
      'name': 'Drop Coffee',
      'area': 'Clifton',
      'addressHint': 'Off Main Clifton Road',
      'lat': 24.8102,
      'lng': 67.032,
    },
  ],
};

Map<String, dynamic> _feed() => {
      'checked_on': '2026-12-17',
      'discounts': [
        {
          'bank': 'Meezan Bank',
          'card_tier': 'Meezan Bank Visa Infinite Debit Card',
          'discount_text': '50% off',
          'cafe_name': 'Esquires Coffee Pakistan',
          'matched_place_id': 'ChIJ_esquires',
          'start_date': null,
          'end_date': '2027-01-31',
          'valid_until': '2027-01-31',
        },
        {
          'bank': 'HBL',
          'card_tier': 'HBL Visa Infinite Credit Card',
          'discount_text': '40% off',
          'cafe_name': 'FLOC',
          'matched_place_id': null,
          'start_date': '2026-12-01',
          'end_date': '2027-03-31',
          'valid_until': '2027-03-31',
        },
        {
          'bank': 'JS Bank',
          'card_tier': 'JS Visa Infinite Credit Card',
          'discount_text': '30% off',
          'cafe_name': 'FLOC',
          'matched_place_id': 'ChIJ_floc',
          'end_date': '2026-12-01',
          'valid_until': '2026-12-01',
        },
        {
          'bank': 'MCB Bank',
          'card_tier': 'MCB Platinum Debit Card',
          'discount_text': '20% off',
          'cafe_name': 'FLOC',
          'matched_place_id': null,
          'end_date': null,
          'valid_until': null,
        },
      ],
    };

String? _header(http.BaseRequest request, String name) {
  for (final entry in request.headers.entries) {
    if (entry.key.toLowerCase() == name.toLowerCase()) return entry.value;
  }
  return null;
}

MockClient _placesClient({
  List<String>? queries,
  int status = 200,
  Object body = _placesPayload,
}) =>
    MockClient((request) async {
      queries?.add(
        (jsonDecode(request.body) as Map<String, dynamic>)['textQuery']
            .toString(),
      );
      return http.Response(
        body is String ? body : jsonEncode(body),
        status,
        headers: const {'content-type': 'application/json'},
      );
    });

MockClient _geoapifyClient({
  List<Uri>? uris,
  int status = 200,
  Object body = _geoapifyPayload,
}) =>
    MockClient((request) async {
      uris?.add(request.url);
      return http.Response(
        body is String ? body : jsonEncode(body),
        status,
        headers: const {'content-type': 'application/json'},
      );
    });

MockClient _discountsClient(Object body, {int status = 200}) => MockClient(
      (_) async => http.Response(
        body is String ? body : jsonEncode(body),
        status,
        headers: const {'content-type': 'application/json'},
      ),
    );

ShopDirectoryController _controller({
  http.Client? googleClient,
  http.Client? geoapifyClient,
  http.Client? cafesClient,
  Object cafesBody = const {'shops': []},
  bool useGeoapifyPrimary = false,
  http.Client? discountsClient,
  Future<String> Function(String key)? assetLoader,
  MapsService? mapsService,
  void Function(String title, String message)? notify,
  String apiKey = 'test-key',
  String geoapifyKey = 'test-key',
  DateTime Function()? clock,
}) {
  final day = DateTime(2026, 12, 17, 9);
  return ShopDirectoryController(
    geoapifyService: GeoapifyCoffeeService(
      client: geoapifyClient ?? _geoapifyClient(),
      apiKey: geoapifyKey,
      timeout: const Duration(seconds: 2),
    ),
    googleService: GooglePlacesCoffeeService(
      client: googleClient ?? _placesClient(),
      apiKey: apiKey,
      timeout: const Duration(seconds: 2),
    ),
    cafesService: CafesService(
      client: cafesClient ?? _discountsClient(cafesBody),
      remoteUrl: 'https://example.test/cafes.json',
      timeout: const Duration(seconds: 2),
      assetLoader: assetLoader ?? (_) async => throw Exception('no asset'),
    ),
    useGeoapifyPrimary: useGeoapifyPrimary,
    discountsService: DiscountsService(
      client: discountsClient ?? _discountsClient(_feed()),
      remoteUrl: 'https://example.test/active_discounts.json',
      assetLoader: (_) async => '{"discounts": []}',
    ),
    assetLoader: assetLoader ?? (_) async => throw Exception('no asset'),
    mapsService: mapsService ?? MapsService(launch: (_) async => true),
    notify: notify ?? (_, __) {},
    clock: clock ?? () => day,
  );
}

void main() {
  group('GeoapifyCoffeeService', () {
    test('builds the Karachi rect request with categories, limit and key',
        () async {
      final uris = <Uri>[];
      final service = GeoapifyCoffeeService(
        client: _geoapifyClient(uris: uris),
        apiKey: 'geo-key',
      );

      final shops = await service.searchCoffeeShops();

      final uri = uris.single;
      expect(uri.toString(), startsWith('https://api.geoapify.com/v2/places'));
      expect(uri.queryParameters['categories'], 'catering.cafe');
      expect(uri.queryParameters['filter'], 'rect:66.90,24.75,67.25,25.05');
      expect(uri.queryParameters['limit'], '200');
      expect(uri.queryParameters['apiKey'], 'geo-key');
      expect(uri.queryParameters['bias'], isNull);

      // Unnamed and non-café features are rejected, leaving three cafés.
      expect(shops, hasLength(3));
      expect(
        shops.map((shop) => shop.name),
        ['FLOC', 'Esquires Coffee', 'Raw Tag Cafe'],
      );
      expect(service.sourceLabel, 'Geoapify');
    });

    test('maps GeoJSON features onto CoffeeShopModel with a maps callback uri',
        () async {
      final service = GeoapifyCoffeeService(
        client: _geoapifyClient(),
        apiKey: 'geo-key',
      );
      final shops = await service.searchCoffeeShops();

      final floc = shops.first;
      expect(floc.id, 'geo_floc_1');
      expect(floc.name, 'FLOC');
      expect(floc.area, 'DHA Phase 5');
      expect(floc.addressHint, contains('Khayaban-e-Ittehad'));
      expect(floc.latitude, closeTo(24.818757, 1e-6));
      expect(floc.longitude, closeTo(67.039538, 1e-6));
      expect(
        Uri.parse(floc.googleMapsUri!).queryParameters['query'],
        'FLOC, Karachi',
      );
      expect(floc.googlePlaceId, isNull);
      expect(floc.isOpenNow, isNull);
      expect(floc.coordinatesLabel, '24.8188, 67.0395');
      expect(floc.rating, isNull);
      expect(floc.source, 'Geoapify');
      expect(floc.openingHours, 'Mo-Su 08:00-24:00');
      expect(floc.website, 'https://floc.example.com');
      expect(floc.phone, '+92 21 111 222 333');

      // No `formatted` field: address falls back to `address_line2` and the
      // coordinates fall back to the GeoJSON geometry.
      final esquires = shops[1];
      expect(esquires.area, 'Clifton');
      expect(esquires.addressHint, 'Clifton Block 4, Karachi, Sindh, Pakistan');
      expect(esquires.latitude, closeTo(24.81345, 1e-6));
      expect(esquires.longitude, closeTo(67.02986, 1e-6));
      expect(esquires.openingHours, isNull);
      expect(esquires.website, isNull);
      expect(esquires.phone, isNull);

      // Valid café through raw OpenStreetMap tags, not a café category.
      final rawCafe = shops[2];
      expect(rawCafe.openingHours, 'Mo-Fr 09:00-18:00');
      expect(rawCafe.website, 'https://rawcafe.example.com');
      expect(rawCafe.phone, '+92 21 555 0000');
    });

    test('rejects non-café features and keeps only valid cafés', () {
      final features =
          (_geoapifyPayload['features'] as List).cast<Map<String, dynamic>>();
      final valid = features
          .where(CoffeeShopModel.isValidCafeFeature)
          .map((feature) => feature['properties']['name'])
          .toList();
      expect(valid, ['FLOC', 'Esquires Coffee', 'Raw Tag Cafe']);

      // A store, car dealer, jeweller or salon never passes, even when the
      // raw tags mention a café-like value on another field.
      for (final name in [
        'Karachi General Store',
        'Karachi Motors',
        'Gold Palace Jewellers',
        'Glow Beauty Salon',
      ]) {
        final feature = features.firstWhere(
          (entry) => entry['properties']['name'] == name,
        );
        expect(CoffeeShopModel.isValidCafeFeature(feature), isFalse,
            reason: name);
        expect(CoffeeShopModel.fromGeoapify(feature), isNull, reason: name);
      }

      // Missing coordinates also yields null.
      expect(
        CoffeeShopModel.fromGeoapify(const {
          'properties': {
            'name': 'No Coords Cafe',
            'categories': ['catering.cafe'],
          },
        }),
        isNull,
      );
    });

    test('listFromGeoapifyResponse drops null entries', () {
      final shops = CoffeeShopModel.listFromGeoapifyResponse(_geoapifyPayload);
      expect(shops, hasLength(3));
      expect(shops.every((shop) => shop.rating == null), isTrue);
      expect(CoffeeShopModel.listFromGeoapifyResponse(const {}), isEmpty);
    });

    test('copyWith merges curated rating, hours, website and phone', () {
      final base = CoffeeShopModel.fromGeoapify(
        (_geoapifyPayload['features'] as List).first as Map<String, dynamic>,
      )!;
      final curated = base.copyWith(
        rating: 4.6,
        openingHours: '8 AM – 12 AM',
        website: 'https://curated.example.com',
        phone: '+92 300 0000000',
      );
      expect(curated.rating, 4.6);
      expect(curated.openingHours, '8 AM – 12 AM');
      expect(curated.website, 'https://curated.example.com');
      expect(curated.phone, '+92 300 0000000');
      expect(curated.name, base.name);
      expect(curated.source, 'Geoapify');
    });

    test('uses a neighbourhood circle filter and keeps the strict categories',
        () {
      final service =
          GeoapifyCoffeeService(client: _geoapifyClient(), apiKey: 'geo-key');

      final northNazimabad = service.buildUri(area: 'North Nazimabad');
      expect(
          northNazimabad.queryParameters['filter'], 'circle:67.038,24.94,4000');
      expect(northNazimabad.queryParameters['categories'], 'catering.cafe');
      expect(northNazimabad.queryParameters['limit'], '200');

      expect(
        service.buildUri(area: 'Gulshan / Johar').queryParameters['filter'],
        'circle:67.098,24.918,4500',
      );
      expect(
        service.buildUri(area: 'Bahadurabad').queryParameters['filter'],
        'circle:67.071,24.878,3500',
      );
      expect(
        service.buildUri(area: 'DHA / Clifton').queryParameters['filter'],
        'circle:67.055,24.812,5000',
      );

      final all = service.buildUri(area: 'All Karachi');
      expect(all.queryParameters['filter'], 'rect:66.90,24.75,67.25,25.05');
      expect(all.queryParameters['limit'], '200');

      final nearby = service.buildUri(
        latitude: 24.86,
        longitude: 67.0,
        radiusMeters: 2500,
      );
      expect(nearby.queryParameters['filter'], 'circle:67.0,24.86,2500');
    });

    test('treats the placeholder key as missing and skips the network',
        () async {
      var calls = 0;
      final service = GeoapifyCoffeeService(
        client: MockClient((_) async {
          calls++;
          return http.Response('{}', 200);
        }),
        apiKey: 'YOUR_GEOAPIFY_API_KEY',
      );

      expect(service.hasApiKey, isFalse);
      await expectLater(
        service.searchCoffeeShops(),
        throwsA(isA<PlacesApiException>()
            .having((e) => e.missingApiKey, 'missingApiKey', isTrue)),
      );
      expect(calls, 0);
    });

    test('reports quota and auth errors readably', () async {
      final quota = GeoapifyCoffeeService(
        client: _geoapifyClient(status: 429, body: {'message': 'limit'}),
        apiKey: 'geo-key',
      );
      await expectLater(
        quota.searchCoffeeShops(),
        throwsA(isA<PlacesApiException>()
            .having((e) => e.statusCode, 'statusCode', 429)
            .having((e) => e.message, 'message', contains('quota'))),
      );

      final auth = GeoapifyCoffeeService(
        client: _geoapifyClient(status: 401, body: {'message': 'bad key'}),
        apiKey: 'geo-key',
      );
      await expectLater(
        auth.searchCoffeeShops(),
        throwsA(isA<PlacesApiException>()
            .having((e) => e.statusCode, 'statusCode', 401)
            .having((e) => e.message, 'message', contains('refused'))),
      );
    });
  });

  group('PlacesCoffeeService', () {
    test(
        'posts the search with the API key, strict field mask and default query',
        () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode(_placesPayload), 200,
            headers: const {'content-type': 'application/json'});
      });
      final service = PlacesCoffeeService(client: client, apiKey: 'test-key');

      final shops = await service.searchCoffeeShops();

      expect(captured.method, 'POST');
      expect(captured.url.toString(), GooglePlacesCoffeeService.searchEndpoint);
      expect(captured.url.toString(),
          'https://places.googleapis.com/v1/places:searchText');
      expect(_header(captured, 'X-Goog-Api-Key'), 'test-key');
      expect(
        _header(captured, 'X-Goog-FieldMask'),
        'places.id,places.displayName,places.formattedAddress,'
        'places.currentOpeningHours,places.rating,places.googleMapsUri,'
        'places.location',
      );
      expect(_header(captured, 'X-Goog-FieldMask')!.contains(' '), isFalse);
      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['textQuery'], 'specialty coffee Karachi');
      expect(shops, hasLength(2));
    });

    test('builds area queries for the Karachi neighbourhood filter', () async {
      expect(
          GooglePlacesCoffeeService.buildQuery(), 'specialty coffee Karachi');
      expect(GooglePlacesCoffeeService.buildQuery(area: 'all'),
          'specialty coffee Karachi');
      expect(GooglePlacesCoffeeService.buildQuery(area: 'Clifton'),
          'specialty coffee Clifton Karachi');

      final queries = <String>[];
      final service = PlacesCoffeeService(
        client: _placesClient(queries: queries),
        apiKey: 'test-key',
      );

      await service.searchCoffeeShops(area: 'Clifton');
      await service.searchCoffeeShops(area: 'North Nazimabad');

      expect(queries, [
        'specialty coffee Clifton Karachi',
        'specialty coffee North Nazimabad Karachi',
      ]);
    });

    test('maps a Places reply onto CoffeeShopModel', () async {
      final service =
          PlacesCoffeeService(client: _placesClient(), apiKey: 'test-key');
      final shops = await service.searchCoffeeShops();
      final floc = shops.first;

      expect(floc.id, 'ChIJ_floc');
      expect(floc.googlePlaceId, 'ChIJ_floc');
      expect(floc.name, 'FLOC');
      expect(floc.area, 'DHA Phase 5');
      expect(floc.addressHint, contains('Khayaban-e-Ittehad'));
      expect(floc.rating, 4.7);
      expect(floc.isOpenNow, isTrue);
      expect(floc.openNowLabel, 'Open now');
      expect(floc.googleMapsUri, 'https://maps.google.com/?cid=123');
      expect(floc.hasGoogleMapsUri, isTrue);
      expect(floc.latitude, closeTo(24.818757, 1e-6));
      expect(floc.longitude, closeTo(67.039538, 1e-6));
      expect(floc.openingHours, contains('Monday'));
      expect(floc.source, 'Google Fallback');

      final esquires = shops.last;
      expect(esquires.isOpenNow, isFalse);
      expect(esquires.area, 'Clifton');
      expect(esquires.openingHours, isNull);
    });

    test('throws a readable error when the API key is missing', () async {
      final service =
          PlacesCoffeeService(client: _placesClient(), apiKey: '  ');

      await expectLater(
        service.searchCoffeeShops(),
        throwsA(
          isA<PlacesApiException>()
              .having((e) => e.missingApiKey, 'missingApiKey', isTrue)
              .having((e) => e.message, 'message', contains('API key')),
        ),
      );
    });

    test('throws a readable error for a non-200 response', () async {
      final service = PlacesCoffeeService(
        client: _placesClient(
          status: 403,
          body: {
            'error': {'message': 'API key not valid'}
          },
        ),
        apiKey: 'bad-key',
      );

      await expectLater(
        service.searchCoffeeShops(),
        throwsA(
          isA<PlacesApiException>()
              .having((e) => e.statusCode, 'statusCode', 403)
              .having((e) => e.message, 'message', contains('refused')),
        ),
      );
    });
  });

  group('BankDiscountModel', () {
    BankDiscountModel offer(Map<String, dynamic> json) =>
        BankDiscountModel.fromJson(json);

    test('is active only inside its date window', () {
      final day = DateTime(2026, 12, 17);
      final active = offer({
        'bank': 'HBL',
        'discount_text': '40% off',
        'cafe_name': 'FLOC',
        'start_date': '2026-12-01',
        'end_date': '2026-12-31',
      });

      expect(active.isActiveOn(day), isTrue);
      expect(active.isActiveOn(DateTime(2026, 12, 31, 23, 59)), isTrue);
      expect(active.isActiveOn(DateTime(2027, 1, 1)), isFalse);
      expect(active.isActiveOn(DateTime(2026, 11, 30)), isFalse);
    });

    test('uses valid_until when end_date is absent and drops undated offers',
        () {
      final untilOnly = offer({
        'bank': 'Meezan Bank',
        'discount_text': '50% off',
        'cafe_name': 'Esquires Coffee',
        'valid_until': '2027-05-31',
      });
      final undated = offer({
        'bank': 'Meezan Bank',
        'discount_text': '50% off',
        'cafe_name': 'Esquires Coffee',
      });

      expect(untilOnly.isActiveOn(DateTime(2026, 12, 17)), isTrue);
      expect(untilOnly.validUntilLabel, 'Valid until 31 May 2027');
      expect(untilOnly.percent, 50);
      expect(undated.isActiveOn(DateTime(2026, 12, 17)), isFalse);
    });

    test('matches café names loosely enough for Places display names', () {
      expect(
        BankDiscountModel.namesMatch(
          BankDiscountModel.normalizeName('Esquires Coffee Pakistan'),
          BankDiscountModel.normalizeName('Esquires Coffee'),
        ),
        isTrue,
      );
      expect(
        BankDiscountModel.namesMatch(
          BankDiscountModel.normalizeName("Gloria Jean's Coffees"),
          BankDiscountModel.normalizeName('Gloria Jeans Coffee'),
        ),
        isFalse,
      );
    });
  });

  group('DiscountsService', () {
    const remote = 'https://example.test/active_discounts.json';
    final day = DateTime(2026, 12, 17);

    test('keeps only offers active on the run date', () async {
      final service = DiscountsService(
        client: _discountsClient(_feed()),
        remoteUrl: remote,
        assetLoader: (_) async => '{"discounts": []}',
      );

      final offers = await service.fetchActiveDiscounts(today: day);

      expect(offers.map((offer) => offer.bank), ['Meezan Bank', 'HBL']);
      expect(offers.every((offer) => offer.isActiveOn(day)), isTrue);
    });

    test('falls back to the bundled asset when the remote feed fails',
        () async {
      final service = DiscountsService(
        client: _discountsClient('down', status: 503),
        remoteUrl: remote,
        assetLoader: (key) async {
          expect(key, DiscountsService.bundledAsset);
          return jsonEncode(_feed());
        },
      );

      final offers = await service.fetchActiveDiscounts(today: day);

      expect(offers, hasLength(2));
    });

    test('returns no offers when both remote and bundled feeds are unusable',
        () async {
      final service = DiscountsService(
        client: MockClient((_) async => throw Exception('offline')),
        remoteUrl: remote,
        assetLoader: (_) async => throw Exception('missing asset'),
      );

      expect(await service.fetchActiveDiscounts(today: day), isEmpty);
    });
  });

  group('ShopDirectoryController with Geoapify primary', () {
    test('loads Geoapify spots, joins discounts and labels the source',
        () async {
      final geoUris = <Uri>[];
      final googleQueries = <String>[];
      final controller = _controller(
        useGeoapifyPrimary: true,
        geoapifyClient: _geoapifyClient(uris: geoUris),
        googleClient: _placesClient(queries: googleQueries),
      );

      await controller.fetchDynamicShops();

      expect(controller.hasError, isFalse);
      expect(controller.usingFallback.value, isFalse);
      expect(controller.activeSource.value, 'Geoapify');
      expect(controller.lastSyncLabel, startsWith('Live from Geoapify'));
      expect(controller.shops, hasLength(3));
      // Google is never called when Geoapify succeeds.
      expect(googleQueries, isEmpty);
      expect(geoUris.single.queryParameters['categories'], 'catering.cafe');

      final floc = controller.shops.firstWhere((shop) => shop.name == 'FLOC');
      expect(floc.discounts.map((offer) => offer.bank), ['HBL']);
      final esquires =
          controller.shops.firstWhere((shop) => shop.name == 'Esquires Coffee');
      expect(esquires.discounts.single.summary, 'Meezan Bank · 50% off');
      expect(controller.discountedCount, 2);
    });

    test('sends the selected neighbourhood as a proximity bias', () async {
      final geoUris = <Uri>[];
      final controller = _controller(
        useGeoapifyPrimary: true,
        geoapifyClient: _geoapifyClient(uris: geoUris),
      );

      await controller.fetchDynamicShops();
      await controller.selectNeighborhood('dha_clifton');

      expect(geoUris, hasLength(2));
      expect(
          geoUris.last.queryParameters['filter'], 'circle:67.055,24.812,5000');
      expect(geoUris.last.queryParameters['limit'], '200');
      expect(controller.selectedNeighborhood.value, 'dha_clifton');
    });

    test('falls back to Google Places when Geoapify returns an error',
        () async {
      final googleQueries = <String>[];
      final controller = _controller(
        useGeoapifyPrimary: true,
        geoapifyClient: _geoapifyClient(status: 500, body: {'message': 'down'}),
        googleClient: _placesClient(queries: googleQueries),
      );

      await controller.fetchDynamicShops();

      expect(controller.hasError, isFalse);
      expect(controller.activeSource.value, 'Google Fallback');
      expect(controller.usingFallback.value, isFalse);
      expect(controller.lastSyncLabel, startsWith('Live from Google Fallback'));
      expect(googleQueries, ['specialty coffee Karachi']);
      expect(controller.shops.map((shop) => shop.name),
          ['FLOC', 'Esquires Coffee']);
      // The Google reply carries live open status.
      expect(controller.shops.first.isOpenNow, isTrue);
    });

    test('falls back to Google Places when Geoapify returns no cafes',
        () async {
      final googleQueries = <String>[];
      final controller = _controller(
        useGeoapifyPrimary: true,
        geoapifyClient: _geoapifyClient(body: {'features': []}),
        googleClient: _placesClient(queries: googleQueries),
      );

      await controller.fetchDynamicShops();

      expect(controller.activeSource.value, 'Google Fallback');
      expect(googleQueries, ['specialty coffee Karachi']);
      expect(controller.shops, hasLength(2));
    });

    test('skips Google when its key is empty and uses the offline cache',
        () async {
      final googleQueries = <String>[];
      final controller = _controller(
        useGeoapifyPrimary: true,
        apiKey: '',
        geoapifyClient:
            _geoapifyClient(status: 429, body: {'message': 'quota'}),
        googleClient: _placesClient(queries: googleQueries),
        assetLoader: (key) async {
          expect(key, ShopDirectoryController.fallbackCafesAsset);
          return jsonEncode(_fallbackCafes);
        },
      );

      await controller.fetchDynamicShops();

      expect(googleQueries, isEmpty);
      expect(controller.hasError, isFalse);
      expect(controller.activeSource.value, 'Offline Cache');
      expect(controller.usingFallback.value, isTrue);
      expect(controller.lastSyncLabel, 'Offline Cache · saved spots');
      expect(controller.shops, hasLength(2));
      expect(controller.shops.first.discounts.single.bank, 'HBL');
    });

    test('uses the offline cache when Geoapify and Google both fail', () async {
      final controller = _controller(
        useGeoapifyPrimary: true,
        geoapifyClient: _geoapifyClient(status: 500, body: {'message': 'down'}),
        googleClient: _placesClient(status: 403, body: {
          'error': {'message': 'API key not valid'}
        }),
        assetLoader: (_) async => jsonEncode(_fallbackCafes),
      );

      await controller.fetchDynamicShops();

      expect(controller.activeSource.value, 'Offline Cache');
      expect(controller.usingFallback.value, isTrue);
      expect(controller.shops, hasLength(2));
    });

    test('surfaces the Geoapify error when no provider or asset works',
        () async {
      final controller = _controller(
        useGeoapifyPrimary: true,
        apiKey: '',
        geoapifyClient: _geoapifyClient(status: 500, body: {'message': 'down'}),
      );

      await controller.fetchDynamicShops();

      expect(controller.hasError, isTrue);
      expect(controller.shops, isEmpty);
      expect(controller.errorMessage.value, contains('Geoapify'));
    });

    test('opens the name-based Google Maps link for Geoapify spots', () async {
      Uri? launched;
      final controller = _controller(
        useGeoapifyPrimary: true,
        mapsService: MapsService(launch: (uri) async {
          launched = uri;
          return true;
        }),
      );
      await controller.fetchDynamicShops();

      await controller.openInGoogleMaps(controller.shops.first);

      expect(
        launched!.queryParameters['query'],
        'FLOC, Khayaban-e-Ittehad, DHA Phase 5, Karachi, Sindh, Pakistan',
      );
    });
  });

  group('Curated JSON + Geoapify merge pipeline', () {
    const curatedBody = {
      'shops': [
        {
          'id': 'curated-floc',
          'name': 'FLOC',
          'area': 'DHA Phase 5',
          'addressHint': 'Khayaban-e-Ittehad, DHA Phase 5',
          'rating': 4.7,
          'priceRange': 'PKR 750 – 1,200',
          'lat': 24.818757,
          'lng': 67.039538,
        },
        {
          'id': 'curated-melbrew',
          'name': 'Melbrew',
          'area': 'North Nazimabad',
          'addressHint': 'Block J, North Nazimabad',
          'rating': 4.4,
          'lat': 24.9395,
          'lng': 67.036,
        },
      ],
    };

    test('merges curated and Geoapify spots, keeping curated fields', () async {
      final geoUris = <Uri>[];
      final controller = _controller(
        useGeoapifyPrimary: true,
        cafesBody: curatedBody,
        geoapifyClient: _geoapifyClient(uris: geoUris),
      );

      await controller.fetchDynamicShops();

      expect(controller.hasError, isFalse);
      expect(controller.activeSource.value, 'Curated + Geoapify');
      expect(geoUris.single.queryParameters['limit'], '200');
      // 2 curated + 2 unmatched Geoapify cafés; the duplicate FLOC is merged.
      expect(controller.shops.map((shop) => shop.name).toList(), [
        'FLOC',
        'Melbrew',
        'Esquires Coffee',
        'Raw Tag Cafe',
      ]);

      final floc = controller.shops.firstWhere((shop) => shop.name == 'FLOC');
      // Curated rating and price stay; missing hours/website/phone are filled
      // from the matching Geoapify feature (same name, same pin).
      expect(floc.rating, 4.7);
      expect(floc.priceRange, 'PKR 750 – 1,200');
      expect(floc.openingHours, 'Mo-Su 08:00-24:00');
      expect(floc.website, 'https://floc.example.com');
      expect(floc.phone, '+92 21 111 222 333');
      expect(floc.source, 'Curated');
      // Discounts still join by name after the merge.
      expect(floc.discounts.map((offer) => offer.bank), ['HBL']);
    });

    test('does not merge same-named cafés that are far apart', () {
      final a = CoffeeShopModel.fromJson(const {
        'name': 'Drop Coffee',
        'lat': 24.8102,
        'lng': 67.032,
      });
      final near = CoffeeShopModel.fromJson(const {
        'name': 'DROP COFFEE!',
        'lat': 24.8105,
        'lng': 67.0324,
      });
      final far = CoffeeShopModel.fromJson(const {
        'name': 'Drop Coffee',
        'lat': 24.9425,
        'lng': 67.045,
      });

      expect(ShopDirectoryController.sameShop(a, near), isTrue);
      expect(ShopDirectoryController.sameShop(a, far), isFalse);
      expect(
        ShopDirectoryController.normalizeShopName('Drop Coffee - North!'),
        'dropcoffeenorth',
      );
    });

    test('serves curated cafés when Geoapify fails and no Google key is set',
        () async {
      final controller = _controller(
        useGeoapifyPrimary: true,
        cafesBody: curatedBody,
        apiKey: '',
        geoapifyClient: _geoapifyClient(status: 500, body: {'message': 'down'}),
        assetLoader: (_) async => throw Exception('no asset'),
      );

      await controller.fetchDynamicShops();

      expect(controller.activeSource.value, 'Curated');
      expect(controller.usingFallback.value, isFalse);
      expect(controller.shops.map((shop) => shop.name), ['FLOC', 'Melbrew']);
    });

    test('shows a missing-key notice when curated spots load without a key',
        () async {
      final controller = _controller(
        useGeoapifyPrimary: true,
        cafesBody: curatedBody,
        apiKey: '',
        geoapifyKey: '',
      );

      await controller.fetchDynamicShops();

      expect(controller.activeSource.value, 'Curated');
      expect(controller.hasLiveApiKey, isFalse);
      expect(controller.missingKeyMessage.value, contains('GEOAPIFY_API_KEY'));
    });

    test('uses the offline asset when remote curated and live both fail',
        () async {
      final controller = _controller(
        useGeoapifyPrimary: true,
        apiKey: '',
        cafesClient: _discountsClient('offline', status: 503),
        geoapifyClient: _geoapifyClient(status: 500, body: {'message': 'down'}),
        assetLoader: (key) async {
          expect(key, 'assets/data/fallback_cafes.json');
          return jsonEncode(_fallbackCafes);
        },
      );

      await controller.fetchDynamicShops();

      expect(controller.activeSource.value, 'Offline Cache');
      expect(controller.usingFallback.value, isTrue);
      expect(controller.shops, hasLength(2));
    });
  });

  group('ShopDirectoryController with Places', () {
    test('loads Places spots and joins discounts by place id and café name',
        () async {
      final controller = _controller();

      expect(controller.shops, isEmpty);
      await controller.fetchDynamicShops();

      expect(controller.isLoading.value, isFalse);
      expect(controller.hasError, isFalse);
      expect(controller.usingFallback.value, isFalse);
      expect(controller.shops, hasLength(2));
      expect(controller.lastSyncedAt.value, isNotNull);
      expect(controller.activeSource.value, 'Google Fallback');
      expect(controller.lastSyncLabel, contains('Live from Google Fallback'));

      final floc = controller.shops.firstWhere((shop) => shop.name == 'FLOC');
      expect(floc.discounts.map((offer) => offer.bank), ['HBL']);

      final esquires =
          controller.shops.firstWhere((shop) => shop.name == 'Esquires Coffee');
      expect(esquires.discounts.single.summary, 'Meezan Bank · 50% off');
      expect(esquires.discounts.single.matchedPlaceId, 'ChIJ_esquires');

      expect(controller.discountedCount, 2);
    });

    test('filters by open now, neighbourhood and search text', () async {
      final controller = _controller();
      await controller.fetchDynamicShops();

      controller.toggleOpenNow();
      expect(controller.visibleShops.map((shop) => shop.name), ['FLOC']);
      controller.toggleOpenNow();

      controller.setQuery('clifton');
      expect(controller.visibleShops.map((shop) => shop.name),
          ['Esquires Coffee']);
      controller.clearSearch();

      // The DHA / Clifton chip covers both DHA and Clifton addresses.
      controller.neighborhood.value = 'dha_clifton';
      expect(controller.visibleShops.map((shop) => shop.name),
          ['FLOC', 'Esquires Coffee']);

      controller.resetFilters();
      expect(controller.visibleShops, hasLength(2));
    });

    test('re-queries Places when a neighbourhood chip is selected', () async {
      final queries = <String>[];
      final controller =
          _controller(googleClient: _placesClient(queries: queries));

      await controller.fetchDynamicShops();
      await controller.selectNeighborhood('dha_clifton');
      await controller.selectNeighborhood('gulshan_johar');
      await controller.selectNeighborhood('all');

      expect(queries, [
        'specialty coffee Karachi',
        'specialty coffee DHA / Clifton Karachi',
        'specialty coffee Gulshan / Johar Karachi',
        'specialty coffee Karachi',
      ]);
      expect(controller.activeSource.value, 'Google Fallback');
    });

    test('uses the bundled fallback list when Places fails', () async {
      final controller = _controller(
        googleClient: _placesClient(status: 500, body: {'error': {}}),
        geoapifyKey: '',
        assetLoader: (key) async {
          expect(key, ShopDirectoryController.fallbackCafesAsset);
          return jsonEncode(_fallbackCafes);
        },
      );

      await controller.fetchDynamicShops();

      expect(controller.hasError, isFalse);
      expect(controller.usingFallback.value, isTrue);
      expect(controller.shops, hasLength(2));
      expect(controller.shops.first.name, 'FLOC');
      expect(controller.shops.first.discounts.single.bank, 'HBL');
      expect(controller.activeSource.value, 'Offline Cache');
      expect(controller.lastSyncLabel, contains('Offline Cache'));

      // Offline spots have no live hours, so "Open now" hides them.
      controller.toggleOpenNow();
      expect(controller.visibleShops, isEmpty);
    });

    test('uses the fallback list when no API key is compiled in', () async {
      final controller = _controller(
        apiKey: '',
        geoapifyKey: '',
        assetLoader: (_) async => jsonEncode(_fallbackCafes),
      );

      await controller.fetchDynamicShops();

      expect(controller.usingFallback.value, isTrue);
      expect(controller.shops, hasLength(2));
    });

    test('surfaces an error when Places and the fallback asset both fail',
        () async {
      final controller = _controller(
        googleClient: _placesClient(status: 500, body: {'error': {}}),
        geoapifyKey: '',
      );

      await controller.fetchDynamicShops();

      expect(controller.isLoading.value, isFalse);
      expect(controller.hasError, isTrue);
      expect(controller.shops, isEmpty);
      expect(controller.errorMessage.value, contains('Google Places'));
    });

    test('keeps the existing list and notifies when a refresh fails', () async {
      var fail = false;
      final messages = <String>[];
      final controller = _controller(
        googleClient: MockClient((request) async {
          if (fail) {
            return http.Response(jsonEncode({'error': {}}), 503);
          }
          return http.Response(jsonEncode(_placesPayload), 200,
              headers: const {'content-type': 'application/json'});
        }),
        assetLoader: (_) async => throw Exception('no asset'),
        geoapifyKey: '',
        notify: (title, message) => messages.add('$title: $message'),
      );

      await controller.fetchDynamicShops();
      expect(controller.shops, hasLength(2));

      fail = true;
      await controller.refreshDirectory();

      expect(controller.shops, hasLength(2));
      expect(controller.hasError, isFalse);
      expect(messages.single, contains('Could not refresh spots'));
    });

    test('opens the canonical googleMapsUri from Places', () async {
      Uri? launched;
      final controller = _controller(
        mapsService: MapsService(launch: (uri) async {
          launched = uri;
          return true;
        }),
      );
      await controller.fetchDynamicShops();

      await controller.openInGoogleMaps(controller.shops.first);

      expect(launched.toString(), 'https://maps.google.com/?cid=123');
    });

    test('CoffeeShopModel.fromPlaceJson handles missing optional fields', () {
      final shop = CoffeeShopModel.fromPlaceJson(const {
        'id': 'ChIJ_plain',
        'displayName': {'text': 'Plain Coffee'},
        'formattedAddress': 'Some Road, Karachi, Pakistan',
      });

      expect(shop.name, 'Plain Coffee');
      expect(shop.googlePlaceId, 'ChIJ_plain');
      expect(shop.rating, isNull);
      expect(shop.isOpenNow, isNull);
      expect(shop.openNowLabel, 'Hours not listed');
      expect(shop.hasCoordinates, isFalse);
      expect(shop.discounts, isEmpty);
      expect(shop.hasGoogleMapsUri, isFalse);
    });
  });

  group('API config and coordinate safety', () {
    test('ApiConfig treats missing and placeholder keys as absent', () {
      expect(ApiConfig.isPlaceholderKey(''), isTrue);
      expect(ApiConfig.isPlaceholderKey('   '), isTrue);
      expect(ApiConfig.isPlaceholderKey('YOUR_GEOAPIFY_API_KEY'), isTrue);
      expect(ApiConfig.isPlaceholderKey('YOUR_GOOGLE_PLACES_API_KEY'), isTrue);
      expect(ApiConfig.isPlaceholderKey('real-key-value'), isFalse);
    });

    test('Geoapify parser fixes a swapped lon/lat pair', () {
      final shop = CoffeeShopModel.fromGeoapify(const {
        'type': 'Feature',
        'properties': {
          'place_id': 'geo_swapped',
          'name': 'Swapped Cafe',
          'categories': ['catering.cafe'],
          'lat': 67.039538,
          'lon': 24.818757,
        },
      });

      expect(shop, isNotNull);
      expect(shop!.latitude, closeTo(24.818757, 1e-6));
      expect(shop.longitude, closeTo(67.039538, 1e-6));
      expect(shop.hasCoordinates, isTrue);
    });

    test('Geoapify parser rejects 0,0 defaults and points outside Karachi', () {
      final zero = CoffeeShopModel.fromGeoapify(const {
        'type': 'Feature',
        'properties': {
          'place_id': 'geo_zero',
          'name': 'Zero Cafe',
          'categories': ['catering.cafe'],
          'lat': 0.0,
          'lon': 0.0,
        },
      });
      final lahore = CoffeeShopModel.fromGeoapify(const {
        'type': 'Feature',
        'properties': {
          'place_id': 'geo_lahore',
          'name': 'Lahore Cafe',
          'categories': ['catering.cafe'],
          'lat': 31.5204,
          'lon': 74.3587,
        },
      });

      expect(zero, isNull);
      expect(lahore, isNull);
    });

    test('curated JSON rejects 0,0 and fixes swapped coordinates', () {
      final zero = CoffeeShopModel.fromJson(const {
        'name': 'Zero Cafe',
        'lat': 0.0,
        'lng': 0.0,
        'googleMapsUri':
            'https://www.google.com/maps/search/?api=1&query=0.0,0.0',
      });
      final swapped = CoffeeShopModel.fromJson(const {
        'name': 'Swapped Curated',
        'lat': 67.039538,
        'lng': 24.818757,
      });

      expect(zero.hasCoordinates, isFalse);
      expect(zero.googleMapsUri, isNull);
      expect(swapped.latitude, closeTo(24.818757, 1e-6));
      expect(swapped.longitude, closeTo(67.039538, 1e-6));
    });

    test('curated coordinate link is ignored in favour of a name search', () {
      final shop = CoffeeShopModel.fromJson(const {
        'name': 'FLOC',
        'area': 'DHA Phase 5',
        'lat': 24.818757,
        'lng': 67.039538,
        'googleMapsUri':
            'https://www.google.com/maps/search/?api=1&query=24.818757,67.039538',
      }).copyWith(source: 'Curated');

      final uri = MapsService().launchUriFor(shop);

      expect(uri.path, '/maps/search/');
      expect(uri.queryParameters['query'], 'FLOC, DHA Phase 5, Karachi');
    });

    test('Google Fallback keeps its canonical link when coordinates are valid',
        () {
      final shop = CoffeeShopModel.fromJson(const {
        'name': 'FLOC',
        'lat': 24.8187,
        'lng': 67.0395,
        'googleMapsUri': 'https://maps.google.com/?cid=123',
      }).copyWith(source: 'Google Fallback');

      expect(
        MapsService().launchUriFor(shop).toString(),
        'https://maps.google.com/?cid=123',
      );
    });

    test('live duplicates that match an existing shop are dropped', () async {
      const duplicatePayload = {
        'type': 'FeatureCollection',
        'features': [
          {
            'type': 'Feature',
            'properties': {
              'place_id': 'dup_1',
              'name': 'Dup Cafe',
              'categories': ['catering.cafe'],
              'lat': 24.86,
              'lon': 67.02,
            },
          },
          {
            'type': 'Feature',
            'properties': {
              'place_id': 'dup_2',
              'name': 'Dup Cafe',
              'categories': ['catering.cafe'],
              'lat': 24.8601,
              'lon': 67.0201,
            },
          },
        ],
      };
      final controller = _controller(
        useGeoapifyPrimary: true,
        geoapifyClient: MockClient(
          (_) async => http.Response(
            jsonEncode(duplicatePayload),
            200,
            headers: const {'content-type': 'application/json'},
          ),
        ),
      );

      await controller.fetchDynamicShops();

      expect(controller.shops, hasLength(1));
      expect(controller.shops.single.name, 'Dup Cafe');
    });
  });
}
