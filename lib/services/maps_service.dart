import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/coffee_shop_model.dart';

/// Builds Google Maps links and hands them to the phone's Maps app.
///
/// Links are deterministic per shop: the shop's own name and area are used
/// first. Coordinates are used only after they pass validation for that exact
/// [CoffeeShopModel] instance, so a swapped or zero coordinate can never open
/// Google Maps at a random pin.
class MapsService {
  MapsService({Future<bool> Function(Uri uri)? launch})
      : _launch = launch ?? _launchExternally;

  /// Shared instance for screens that do not manage their own wiring.
  static final MapsService instance = MapsService();

  final Future<bool> Function(Uri uri) _launch;

  static Future<bool> _launchExternally(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  /// True when [shop] has its own coordinates, they are in the global range,
  /// they are not `0,0`, and they sit inside Karachi's rough bounds.
  static bool hasTrustedCoordinates(CoffeeShopModel shop) =>
      CoffeeShopModel.isKnownKarachiCoordinate(
        shop.latitude,
        shop.longitude,
      );

  /// Preferred link for the "Google Maps" button.
  ///
  /// A canonical Google Places link (for example `maps.google.com/?cid=...`)
  /// is exact for a Google Fallback spot and is kept. Every other shop gets a
  /// name search built from its own name and area. A coordinate link is used
  /// only when the shop has trusted coordinates and no name.
  Uri launchUriFor(CoffeeShopModel shop) {
    if (shop.source == 'Google Fallback') {
      final canonical = _canonicalPlacesUri(shop);
      if (canonical != null) return canonical;
    }
    return searchUri(shop);
  }

  /// Turn-by-turn directions to the shop.
  ///
  /// The destination is the shop's own name and address, never a raw
  /// coordinate pair: Google Maps resolves the place itself, which keeps the
  /// pin on the café even when the directory's coordinates are approximate.
  Uri directionsUri(CoffeeShopModel shop) {
    final destination = Uri.encodeComponent(_queryFor(shop));
    return Uri.parse(
      'https://www.google.com/maps/dir/?api=1'
      '&destination=$destination&travelmode=driving',
    );
  }

  /// Drops a pin on the shop by searching for its own name and address.
  Uri searchUri(CoffeeShopModel shop) {
    final target = Uri.encodeComponent(_queryFor(shop));
    return Uri.parse('https://www.google.com/maps/search/?api=1&query=$target');
  }

  /// Opens any Maps link, for example the canonical `googleMapsUri` that
  /// Google Places returns for a shop. Pass [shop] to log the exact spot and
  /// URI in debug builds before launch.
  Future<bool> openUri(Uri uri, {CoffeeShopModel? shop}) {
    if (shop != null) _debugLog(shop, uri);
    return _launch(uri);
  }

  Future<bool> openDirections(CoffeeShopModel shop) {
    final uri = directionsUri(shop);
    _debugLog(shop, uri);
    return _launch(uri);
  }

  Future<bool> openMap(CoffeeShopModel shop) {
    final uri = searchUri(shop);
    _debugLog(shop, uri);
    return _launch(uri);
  }

  /// Name and area for this exact [shop]. Falls back to verified coordinates
  /// only when the shop has no usable name.
  String _queryFor(CoffeeShopModel shop) {
    final query = shop.mapsQuery.trim();
    if (shop.name.trim().isNotEmpty && query.isNotEmpty) return query;
    if (hasTrustedCoordinates(shop)) {
      return '${shop.latitude},${shop.longitude}';
    }
    return query.isNotEmpty ? query : 'coffee Karachi';
  }

  Uri? _canonicalPlacesUri(CoffeeShopModel shop) {
    final raw = shop.googleMapsUri?.trim() ?? '';
    if (raw.isEmpty) return null;
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.scheme != 'https') return null;
    final host = uri.host.toLowerCase();
    final isGoogleHost = host == 'maps.google.com' ||
        host == 'www.google.com' ||
        host == 'google.com';
    if (!isGoogleHost) return null;
    final query = uri.queryParameters['query']?.trim() ?? '';
    if (CoffeeShopModel.isCoordinatePair(query) &&
        !hasTrustedCoordinates(shop)) {
      return null;
    }
    return uri;
  }

  void _debugLog(CoffeeShopModel shop, Uri uri) {
    assert(() {
      debugPrint(
        '[Maps] id=${shop.id} name=${shop.name} '
        'lat=${shop.latitude} lon=${shop.longitude} uri=$uri',
      );
      return true;
    }());
  }
}
