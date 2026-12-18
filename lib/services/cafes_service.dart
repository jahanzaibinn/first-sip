import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import '../models/coffee_shop_model.dart';

/// Loads the curated Karachi café list.
///
/// The primary list lives in `data/cafes.json` on GitHub so cafés, ratings
/// and PKR menus can change without a rebuild. The bundled
/// `assets/data/fallback_cafes.json` copy is an offline safety cache, used
/// only when the remote list and the live providers both fail.
class CafesService {
  CafesService({
    http.Client? client,
    String remoteUrl = defaultRemoteUrl,
    Duration timeout = const Duration(seconds: 10),
    Future<String> Function(String key)? assetLoader,
  })  : _client = client ?? http.Client(),
        _remoteUrl = remoteUrl,
        _timeout = timeout,
        _assetLoader = assetLoader ?? rootBundle.loadString;

  /// Single place to swap the curated feed URL.
  static const String defaultRemoteUrl = String.fromEnvironment(
    'CAFES_URL',
    defaultValue:
        'https://raw.githubusercontent.com/jahanzaibinn/first-sip/main/data/cafes.json',
  );

  static const String offlineAsset = 'assets/data/fallback_cafes.json';

  static const String curatedSource = 'Curated';
  static const String offlineSource = 'Offline Cache';

  final http.Client _client;
  final String _remoteUrl;
  final Duration _timeout;
  final Future<String> Function(String key) _assetLoader;

  String get remoteUrl => _remoteUrl;

  /// Fetches the curated list from GitHub raw. Never throws: returns an empty
  /// list when the device is offline or the feed cannot be read.
  Future<List<CoffeeShopModel>> fetchRemoteCafes() async {
    try {
      final response = await _client
          .get(
            Uri.parse(_remoteUrl),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(_timeout);
      if (response.statusCode != 200) return const [];
      final body = utf8.decode(response.bodyBytes, allowMalformed: true);
      return parseCafes(body, source: curatedSource);
    } catch (_) {
      return const [];
    }
  }

  /// Reads the bundled offline safety cache. Never throws.
  Future<List<CoffeeShopModel>> fetchOfflineCafes() async {
    try {
      final body = await _assetLoader(offlineAsset);
      return parseCafes(body, source: offlineSource);
    } catch (_) {
      return const [];
    }
  }

  /// Parses `{"shops": [...]}` or a bare list of café objects.
  static List<CoffeeShopModel> parseCafes(
    String body, {
    required String source,
  }) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(body);
    } catch (_) {
      return const [];
    }

    final List<dynamic> raw;
    if (decoded is List) {
      raw = decoded;
    } else if (decoded is Map && decoded['shops'] is List) {
      raw = decoded['shops'] as List;
    } else {
      return const [];
    }

    final shops = <CoffeeShopModel>[];
    for (final entry in raw) {
      if (entry is! Map) continue;
      final shop = CoffeeShopModel.fromJson(Map<String, dynamic>.from(entry));
      if (shop.name.isEmpty) continue;
      shops.add(shop.copyWith(source: source));
    }
    return List.unmodifiable(shops);
  }

  void dispose() => _client.close();
}
