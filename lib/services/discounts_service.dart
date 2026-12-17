import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import '../models/bank_discount_model.dart';

/// Loads the active bank card discounts feed written by
/// `scripts/scrape_bank_discounts.py`.
///
/// It first tries the raw GitHub copy so a fresh scrape reaches the app
/// without a rebuild, then falls back to the bundled asset. Either way only
/// offers that are active on [today] are returned.
class DiscountsService {
  DiscountsService({
    http.Client? client,
    String remoteUrl = defaultRemoteUrl,
    Duration timeout = const Duration(seconds: 10),
    Future<String> Function(String key)? assetLoader,
  })  : _client = client ?? http.Client(),
        _remoteUrl = remoteUrl,
        _timeout = timeout,
        _assetLoader = assetLoader ?? rootBundle.loadString;

  static const String defaultRemoteUrl = String.fromEnvironment(
    'DISCOUNTS_URL',
    defaultValue:
        'https://raw.githubusercontent.com/jahanzaibinn/first-sip/main/assets/data/active_discounts.json',
  );

  static const String bundledAsset = 'assets/data/active_discounts.json';

  final http.Client _client;
  final String _remoteUrl;
  final Duration _timeout;
  final Future<String> Function(String key) _assetLoader;

  String get remoteUrl => _remoteUrl;

  /// Never throws: a missing feed means "no discounts", not a broken screen.
  Future<List<BankDiscountModel>> fetchActiveDiscounts({
    DateTime? today,
    bool allowRemote = true,
  }) async {
    final day = today ?? DateTime.now();

    if (allowRemote) {
      try {
        final response = await _client
            .get(
              Uri.parse(_remoteUrl),
              headers: const {'Accept': 'application/json'},
            )
            .timeout(_timeout);
        if (response.statusCode == 200) {
          final body = utf8.decode(response.bodyBytes, allowMalformed: true);
          final parsed = _tryParse(body, day);
          if (parsed != null) return parsed;
        }
      } catch (_) {
        // Offline or blocked: use the copy bundled with the app.
      }
    }

    try {
      final body = await _assetLoader(bundledAsset);
      return _tryParse(body, day) ?? const [];
    } catch (_) {
      return const [];
    }
  }

  /// Returns null when [body] is not a recognised feed payload.
  List<BankDiscountModel>? _tryParse(String body, DateTime day) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(body);
    } catch (_) {
      return null;
    }

    final List<dynamic> raw;
    if (decoded is List) {
      raw = decoded;
    } else if (decoded is Map && decoded['discounts'] is List) {
      raw = decoded['discounts'] as List;
    } else {
      return null;
    }

    final offers = <BankDiscountModel>[];
    for (final entry in raw) {
      if (entry is! Map) continue;
      final offer = BankDiscountModel.fromJson(
        Map<String, dynamic>.from(entry),
      );
      if (offer.isValid && offer.isActiveOn(day)) offers.add(offer);
    }
    return List.unmodifiable(offers);
  }

  void dispose() => _client.close();
}
