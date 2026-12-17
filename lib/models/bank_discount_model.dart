/// A bank card offer at a café, read from `assets/data/active_discounts.json`
/// (written by `scripts/scrape_bank_discounts.py`).
class BankDiscountModel {
  const BankDiscountModel({
    required this.bank,
    required this.discountText,
    required this.cafeName,
    this.cardTier = '',
    this.matchedPlaceId,
    this.startDate,
    this.endDate,
    this.validUntil,
    this.city = '',
    this.days = '',
    this.cap = '',
    this.source = '',
    this.sourceUrl = '',
  });

  final String bank;
  final String cardTier;
  final String discountText;
  final String cafeName;

  /// Google Places `places.id` of the café, when the scraper resolved it.
  final String? matchedPlaceId;

  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? validUntil;
  final String city;
  final String days;
  final String cap;
  final String source;
  final String sourceUrl;

  factory BankDiscountModel.fromJson(Map<String, dynamic> json) {
    final validUntil = _date(json['valid_until']);
    final endDate = _date(json['end_date']) ?? validUntil;
    return BankDiscountModel(
      bank: _string(json['bank']),
      cardTier: _string(json['card_tier'] ?? json['card']),
      discountText: _string(json['discount_text'] ?? json['discount']),
      cafeName: _string(json['cafe_name']),
      matchedPlaceId: _nullableString(json['matched_place_id']),
      startDate: _date(json['start_date']),
      endDate: endDate,
      validUntil: validUntil ?? endDate,
      city: _string(json['city']),
      days: _string(json['days']),
      cap: _string(json['cap']),
      source: _string(json['source']),
      sourceUrl: _string(json['source_url']),
    );
  }

  /// A usable offer needs a bank, a discount and a café to attach to.
  bool get isValid =>
      bank.isNotEmpty && discountText.isNotEmpty && cafeName.isNotEmpty;

  /// True only when [day] falls inside the offer window.
  ///
  /// Offers without an end date are never active: their validity cannot be
  /// verified, so the app drops them the same way the scraper does.
  bool isActiveOn(DateTime day) {
    final end = endDate ?? validUntil;
    if (end == null) return false;
    final today = DateTime(day.year, day.month, day.day);
    final last = DateTime(end.year, end.month, end.day);
    if (today.isAfter(last)) return false;
    final start = startDate;
    if (start != null) {
      final first = DateTime(start.year, start.month, start.day);
      if (today.isBefore(first)) return false;
    }
    return true;
  }

  /// `50% off` → `50`.
  int get percent {
    final match = RegExp(r'(\d{1,3})\s*%').firstMatch(discountText);
    return match == null ? 0 : int.tryParse(match.group(1)!) ?? 0;
  }

  /// e.g. `Valid until 31 Dec 2026`.
  String get validUntilLabel {
    final end = endDate ?? validUntil;
    if (end == null) return '';
    return 'Valid until ${formatDate(end)}';
  }

  /// e.g. `Meezan Bank · 50% off`.
  String get summary => '$bank · $discountText';

  /// e.g. `31 Dec 2026`.
  static String formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final month = months[(date.month - 1).clamp(0, 11)];
    return '${date.day} $month ${date.year}';
  }

  /// Lowercase letters and digits only, so `Café Flo!` and `cafe flo` match.
  static String normalizeName(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

  /// True when two normalized café names refer to the same place, e.g.
  /// `esquires coffee` and `esquires coffee pakistan`.
  static bool namesMatch(String a, String b) {
    if (a.isEmpty || b.isEmpty) return false;
    if (a == b) return true;
    if (a.length >= 5 && b.contains(a)) return true;
    if (b.length >= 5 && a.contains(b)) return true;
    return false;
  }

  static String _string(Object? value) => value?.toString().trim() ?? '';

  static String? _nullableString(Object? value) {
    final text = _string(value);
    return text.isEmpty ? null : text;
  }

  static DateTime? _date(Object? value) {
    if (value == null) return null;
    final text = value.toString().trim();
    if (text.isEmpty) return null;
    return DateTime.tryParse(text) ?? DateTime.tryParse('$text 00:00:00');
  }
}
