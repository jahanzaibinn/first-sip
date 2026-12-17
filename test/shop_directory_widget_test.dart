import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:karachi_coffee_compass/controllers/shop_directory_controller.dart';
import 'package:karachi_coffee_compass/services/discounts_service.dart';
import 'package:karachi_coffee_compass/services/maps_service.dart';
import 'package:karachi_coffee_compass/services/places_coffee_service.dart';
import 'package:karachi_coffee_compass/views/shop_detail_screen.dart';
import 'package:karachi_coffee_compass/views/shop_directory_screen.dart';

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

void main() {
  testWidgets('directory shows Places spots, discounts and filters',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = ShopDirectoryController(
      placesService: PlacesCoffeeService(
        client: MockClient(
          (_) async => http.Response(jsonEncode(_places), 200, headers: const {'content-type': 'application/json; charset=utf-8'}),
        ),
        apiKey: 'test-key',
      ),
      discountsService: DiscountsService(
        client: MockClient(
          (_) async => http.Response(jsonEncode(_feed), 200, headers: const {'content-type': 'application/json; charset=utf-8'}),
        ),
        remoteUrl: 'https://example.test/discounts.json',
        assetLoader: (_) async => '{"discounts": []}',
      ),
      assetLoader: (_) async => '{"shops": []}',
      mapsService: MapsService(launch: (_) async => true),
      notify: (_, __) {},
      clock: () => DateTime(2026, 12, 17),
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
    expect(find.text('Open now'), findsWidgets);
    expect(find.text('Closed now'), findsOneWidget);
    expect(find.text('Meezan Bank · 50% off'), findsOneWidget);
    expect(find.text('HBL · 40% off'), findsOneWidget);
    expect(find.text('Google Maps'), findsNWidgets(2));

    // Toggle the Open now filter.
    await tester.tap(find.widgetWithText(InkWell, 'Open now').first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.text('Esquires Coffee'), findsNothing);
    expect(find.text('FLOC'), findsOneWidget);

    // Pull down to refresh.
    await tester.fling(find.text('FLOC'), const Offset(0, 300), 1000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);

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
    expect(find.text('Google Maps'), findsOneWidget);
  });
}
