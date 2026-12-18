import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:karachi_coffee_compass/controllers/shop_directory_controller.dart';
import 'package:karachi_coffee_compass/services/cafes_service.dart';
import 'package:karachi_coffee_compass/services/discounts_service.dart';
import 'package:karachi_coffee_compass/services/maps_service.dart';
import 'package:karachi_coffee_compass/services/places_coffee_service.dart';
import 'package:karachi_coffee_compass/views/shop_detail_screen.dart';
import 'package:karachi_coffee_compass/views/shop_directory_screen.dart';

const _geoapify = {
  'type': 'FeatureCollection',
  'features': [
    {
      'type': 'Feature',
      'properties': {
        'place_id': 'geo_floc_1',
        'name': 'FLOC',
        'categories': ['catering.cafe'],
        'formatted': 'Khayaban-e-Ittehad, DHA Phase 5, Karachi',
        'lat': 24.818757,
        'lon': 67.039538,
        'opening_hours': 'Mo-Su 08:00-24:00',
        'website': 'https://floc.example.com',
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
        'categories': ['catering.cafe.coffee_shop'],
        'formatted': 'Clifton Block 4, Karachi',
        'lat': 24.81345,
        'lon': 67.02986,
      },
      'geometry': {
        'type': 'Point',
        'coordinates': [67.02986, 24.81345],
      },
    },
  ],
};

const _places = {
  'places': [
    {
      'id': 'ChIJ_floc',
      'displayName': {'text': 'FLOC'},
      'formattedAddress': 'Khayaban-e-Ittehad, DHA Phase 5, Karachi',
      'currentOpeningHours': {
        'openNow': true,
        'weekdayDescriptions': ['Monday: 8:00 AM – 12:00 AM'],
      },
      'rating': 4.7,
      'googleMapsUri': 'https://maps.google.com/?cid=123',
      'location': {'latitude': 24.818757, 'longitude': 67.039538},
    },
    {
      'id': 'ChIJ_esquires',
      'displayName': {'text': 'Esquires Coffee'},
      'formattedAddress': 'Clifton Block 4, Karachi',
      'currentOpeningHours': {'openNow': false},
      'rating': 4.4,
      'googleMapsUri': 'https://maps.google.com/?cid=456',
      'location': {'latitude': 24.81345, 'longitude': 67.02986},
    },
  ],
};

const _feed = {
  'discounts': [
    {
      'bank': 'Meezan Bank',
      'card_tier': 'Meezan Bank Visa Infinite Debit Card',
      'discount_text': '50% off',
      'cafe_name': 'Esquires Coffee Pakistan',
      'matched_place_id': 'ChIJ_esquires',
      'days': 'Every day',
      'cap': 'up to Rs. 6,000',
      'end_date': '2027-12-31',
      'valid_until': '2027-12-31',
    },
    {
      'bank': 'HBL',
      'card_tier': 'HBL Visa Infinite Credit Card',
      'discount_text': '40% off',
      'cafe_name': 'FLOC',
      'matched_place_id': null,
      'days': 'Every day',
      'cap': 'up to Rs. 30,000',
      'end_date': '2027-12-31',
      'valid_until': '2027-12-31',
    },
  ],
};

const _fallbackCafes = {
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

http.Response _json(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );

ShopDirectoryController _controller({
  required http.Client geoapifyClient,
  required http.Client googleClient,
  bool useGeoapifyPrimary = true,
  Object curatedBody = const {'shops': []},
  String geoapifyKey = 'test-geo-key',
  String googleKey = 'test-google-key',
}) =>
    ShopDirectoryController(
      geoapifyService: GeoapifyCoffeeService(
        client: geoapifyClient,
        apiKey: geoapifyKey,
      ),
      googleService: GooglePlacesCoffeeService(
        client: googleClient,
        apiKey: googleKey,
      ),
      cafesService: CafesService(
        client: MockClient((_) async => _json(curatedBody)),
        remoteUrl: 'https://example.test/cafes.json',
        assetLoader: (_) async => jsonEncode(_fallbackCafes),
      ),
      useGeoapifyPrimary: useGeoapifyPrimary,
      discountsService: DiscountsService(
        client: MockClient((_) async => _json(_feed)),
        remoteUrl: 'https://example.test/discounts.json',
        assetLoader: (_) async => '{"discounts": []}',
      ),
      mapsService: MapsService(launch: (_) async => true),
      notify: (_, __) {},
      clock: () => DateTime(2026, 12, 17),
    );

void _sizePhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(Get.reset);
}

void main() {
  testWidgets('directory shows Geoapify spots, source badge and discounts',
      (tester) async {
    _sizePhone(tester);

    final controller = _controller(
      geoapifyClient: MockClient((_) async => _json(_geoapify)),
      googleClient: MockClient((_) async => _json(_places)),
    );
    Get.put(controller);

    await tester.pumpWidget(
      GetMaterialApp(
        home: const Scaffold(body: ShopDirectoryScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull);
    expect(find.text('Coffee spots in Karachi'), findsOneWidget);
    expect(find.text('FLOC'), findsOneWidget);
    expect(find.text('Esquires Coffee'), findsOneWidget);
    // Source badge and status line name the provider that supplied the list.
    expect(find.text('Geoapify'), findsOneWidget);
    expect(find.textContaining('Live from Geoapify'), findsOneWidget);
    // Coordinate tag + area tag on the card.
    expect(find.text('DHA Phase 5'), findsOneWidget);
    expect(find.text('24.8188, 67.0395'), findsOneWidget);
    // Matched bank discounts joined by café name.
    expect(find.text('Meezan Bank · 50% off'), findsOneWidget);
    expect(find.text('HBL · 40% off'), findsOneWidget);
    expect(find.text('Google Maps'), findsNWidgets(2));
    // Geoapify spots have no star rating, so the card shows "Unrated".
    expect(find.text('Unrated'), findsNWidgets(2));
    // Neighbourhood filter chips use the circle-filter labels.
    expect(find.text('All Karachi'), findsOneWidget);
    expect(
      controller.areas.map((area) => area.label),
      ['All Karachi', 'North Nazimabad', 'DHA / Clifton', 'Gulshan / Johar', 'Bahadurabad'],
    );
    // Hours and website from Geoapify appear on the card.
    expect(find.text('Mo-Su 08:00-24:00'), findsOneWidget);
    expect(find.text('https://floc.example.com'), findsOneWidget);

    // Pull down to refresh.
    await tester.fling(find.text('FLOC'), const Offset(0, 300), 1000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    expect(controller.activeSource.value, 'Geoapify');

    // Show the detail screen for a discounted spot.
    controller.selectedShop.value =
        controller.shops.firstWhere((shop) => shop.name == 'FLOC');
    await tester.pumpWidget(
      GetMaterialApp(home: const ShopDetailScreen()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.text('Card discounts'), findsOneWidget);
    expect(find.text('HBL'), findsOneWidget);
    expect(find.textContaining('Valid until 31 Dec 2027'), findsWidgets);
    // Hours, phone and website from Geoapify are shown on the detail screen.
    expect(find.text('Mo-Su 08:00-24:00'), findsOneWidget);
    expect(find.text('+92 21 111 222 333'), findsOneWidget);
    expect(find.text('https://floc.example.com'), findsOneWidget);
    expect(find.text('Unrated'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Google Maps'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Google Maps'), findsOneWidget);
  });

  testWidgets('directory shows the Google Fallback badge and open status',
      (tester) async {
    _sizePhone(tester);

    final controller = _controller(
      geoapifyClient: MockClient((_) async => _json({'message': 'down'}, 500)),
      googleClient: MockClient((_) async => _json(_places)),
    );
    Get.put(controller);

    await tester.pumpWidget(
      GetMaterialApp(
        home: const Scaffold(body: ShopDirectoryScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull);
    expect(find.text('Google Fallback'), findsOneWidget);
    expect(find.textContaining('Live from Google Fallback'), findsOneWidget);
    expect(find.text('Open now'), findsWidgets);
    expect(find.text('Closed now'), findsOneWidget);

    // Toggle the Open now filter: only the open café stays.
    await tester.tap(find.widgetWithText(InkWell, 'Open now').first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.text('Esquires Coffee'), findsNothing);
    expect(find.text('FLOC'), findsOneWidget);
  });

  testWidgets('directory shows the Offline Cache badge when all providers fail',
      (tester) async {
    _sizePhone(tester);

    final controller = _controller(
      geoapifyClient: MockClient((_) async => _json({'message': 'down'}, 500)),
      googleClient: MockClient((_) async => _json({'error': {}}, 403)),
    );
    Get.put(controller);

    await tester.pumpWidget(
      GetMaterialApp(
        home: const Scaffold(body: ShopDirectoryScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull);
    expect(find.text('Offline Cache'), findsOneWidget);
    expect(find.textContaining('Offline Cache · saved spots'), findsOneWidget);
    expect(find.text('FLOC'), findsOneWidget);
    expect(find.text('Drop Coffee'), findsOneWidget);
  });

  testWidgets('directory shows a notice when live API keys are missing',
      (tester) async {
    _sizePhone(tester);

    final controller = _controller(
      geoapifyClient: MockClient((_) async => _json({'message': 'no call'}, 500)),
      googleClient: MockClient((_) async => _json({'error': {}}, 403)),
      geoapifyKey: '',
      googleKey: '',
    );
    Get.put(controller);

    await tester.pumpWidget(
      GetMaterialApp(
        home: const Scaffold(body: ShopDirectoryScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull);
    expect(find.textContaining('Live spots are off'), findsOneWidget);
    expect(find.textContaining('GEOAPIFY_API_KEY'), findsOneWidget);
    expect(find.text('Offline Cache'), findsOneWidget);
  });
}
