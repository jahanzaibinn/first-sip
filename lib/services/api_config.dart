/// Compile-time API configuration.
///
/// Never commit real keys. Pass them at build or run time:
///
/// ```bash
/// flutter run \
///   --dart-define=GEOAPIFY_API_KEY=your-geoapify-key \
///   --dart-define=GOOGLE_PLACES_API_KEY=your-google-key
/// ```
///
/// A missing key, or the sample placeholder text, counts as "no key" so the
/// app skips that provider and falls back to the next source.
class ApiConfig {
  ApiConfig._();

  /// `true` → Geoapify Places API v2 first, Google Places (New) as fallback.
  /// `false` → Google Places (New) first, Geoapify as fallback.
  static const bool useGeoapifyPrimary = true;

  static const String geoapifyApiKey = String.fromEnvironment(
    'GEOAPIFY_API_KEY',
  );

  static const String googlePlacesApiKey = String.fromEnvironment(
    'GOOGLE_PLACES_API_KEY',
  );

  static const String geoapifyPlaceholder = 'YOUR_GEOAPIFY_API_KEY';
  static const String googlePlacesPlaceholder = 'YOUR_GOOGLE_PLACES_API_KEY';

  /// True when a key is empty, whitespace, or still a sample placeholder.
  static bool isPlaceholderKey(String key) {
    final trimmed = key.trim();
    if (trimmed.isEmpty) return true;
    final upper = trimmed.toUpperCase();
    return upper == geoapifyPlaceholder || upper == googlePlacesPlaceholder;
  }

  /// True when [key] is a usable, non-placeholder key.
  static bool hasKey(String key) => !isPlaceholderKey(key);
}
