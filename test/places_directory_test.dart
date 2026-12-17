import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:karachi_coffee_compass/controllers/shop_directory_controller.dart';
import 'package:karachi_coffee_compass/models/bank_discount_model.dart';
import 'package:karachi_coffee_compass/models/coffee_shop_model.dart';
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

MockClient _discountsClient(Object body, {int status = 200}) => MockClient(
      (_) async => http.Response(
        body is String ? body : jsonEncode(body),
        status,
        headers: const {'content-type': 'application/json'},
      ),
    );

ShopDirectoryController _controller({
  http.Client? placesClient,
  http.Client? discountsClient,
  Future<String> Function(String key)? assetLoader,
  MapsService? mapsService,
  void Function(String title, String message)? notify,
  String apiKey = 'test-key',
  DateTime Function()? clock,
}) {
  final day = DateTime(2026, 12, 17, 9);
  return ShopDirectoryController(
    placesService: PlacesCoffeeService(
      client: placesClient ?? _placesClient(),
      apiKey: apiKey,
      timeout: const Duration(seconds: 2),
    ),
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
  group('PlacesCoffeeService', () {
    test('posts the search with the API key, strict field mask and default query',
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
      expect(captured.url.toString(), PlacesCoffeeService.searchEndpoint);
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
      expect(PlacesCoffeeService.buildQuery(), 'specialty coffee Karachi');
      expect(PlacesCoffeeService.buildQuery(area: 'all'),
          'specialty coffee Karachi');
      expect(PlacesCoffeeService.buildQuery(area: 'Clifton'),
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

      final esquires = shops.last;
      expect(esquires.isOpenNow, isFalse);
      expect(esquires.area, 'Clifton');
      expect(esquires.openingHours, isEmpty);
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
      expect(controller.lastSyncLabel, contains('Live from Google Maps'));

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

      controller.neighborhood.value = 'clifton';
      expect(controller.visibleShops.map((shop) => shop.name),
          ['Esquires Coffee']);

      controller.resetFilters();
      expect(controller.visibleShops, hasLength(2));
    });

    test('re-queries Places when a neighbourhood chip is selected', () async {
      final queries = <String>[];
      final controller =
          _controller(placesClient: _placesClient(queries: queries));

      await controller.fetchDynamicShops();
      await controller.selectNeighborhood('clifton');
      await controller.selectNeighborhood('gulshan');
      await controller.selectNeighborhood('all');

      expect(queries, [
        'specialty coffee Karachi',
        'specialty coffee Clifton Karachi',
        'specialty coffee Gulshan Karachi',
        'specialty coffee Karachi',
      ]);
    });

    test('uses the bundled fallback list when Places fails', () async {
      final controller = _controller(
        placesClient: _placesClient(status: 500, body: {'error': {}}),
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
      expect(controller.lastSyncLabel, contains('Saved spots'));

      // Offline spots have no live hours, so "Open now" hides them.
      controller.toggleOpenNow();
      expect(controller.visibleShops, isEmpty);
    });

    test('uses the fallback list when no API key is compiled in', () async {
      final controller = _controller(
        apiKey: '',
        assetLoader: (_) async => jsonEncode(_fallbackCafes),
      );

      await controller.fetchDynamicShops();

      expect(controller.usingFallback.value, isTrue);
      expect(controller.shops, hasLength(2));
    });

    test('surfaces an error when Places and the fallback asset both fail',
        () async {
      final controller = _controller(
        placesClient: _placesClient(status: 500, body: {'error': {}}),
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
        placesClient: MockClient((request) async {
          if (fail) {
            return http.Response(jsonEncode({'error': {}}), 503);
          }
          return http.Response(jsonEncode(_placesPayload), 200,
              headers: const {'content-type': 'application/json'});
        }),
        assetLoader: (_) async => throw Exception('no asset'),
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
      expect(shop.rating, 0);
      expect(shop.isOpenNow, isNull);
      expect(shop.openNowLabel, 'Hours not listed');
      expect(shop.hasCoordinates, isFalse);
      expect(shop.discounts, isEmpty);
      expect(shop.hasGoogleMapsUri, isFalse);
    });
  });
}
