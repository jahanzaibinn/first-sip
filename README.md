# Karachi Coffee Compass

A complete Flutter app that teaches you the beans, recommends a drink from a two-step
taste quiz, lets you build the exact phrase to say at the counter, blends your own cup in
the Brew Lab, and maps out six Karachi coffee spots worth the drive.

Built with Flutter 3.x, GetX and Google Fonts. Apart from the generated launcher icon,
every visual is drawn from the palette, Material icons, gradients and reactive state.

On the launcher the app is **Coffee Compass**; in full it is **Karachi Coffee Compass**.

## Feature tour

The app opens on a full-screen, colour-shifting splash — deep espresso → dark roast →
caramel → almond → cream — that hands off to the dashboard after 2.8 seconds. Text and
emblem flip between cream and espresso from `computeLuminance()` so they stay readable
through the whole gradient.

| Tab | What it does |
| --- | --- |
| **Home** | Time-aware greeting, hero CTA, three quick actions, horizontally scrolling "Spotlight in Karachi" rail, daily pour card, bean teaser. |
| **Beans** | Arabica vs Robusta toggle with origin, roast, aroma, taste meters and a fun fact, plus an expandable milk-to-espresso ratio breakdown (Espresso → Cortado → Cappuccino → Latte) and a caffeine comparison. |
| **Order** | Five chip groups (size/temperature, base, milk, sweetness, flavour) driving a pinned live order-phrase banner with a one-tap copy button, caffeine and calorie estimates. |
| **Spots** | Karachi coffee spots merged from curated JSON (`data/cafes.json`) and Geoapify Places API v2 (Google Places API (New) as fallback, bundled list as offline cache): search, **Open now** toggle, neighbourhood chips (All Karachi, North Nazimabad, DHA / Clifton, Gulshan / Johar, Bahadurabad) and Near me. Each card shows the area and coordinate tags, live open/closed status, rating or Unrated, address, opening hours, website, a **Google Maps** button, matched active bank card discounts and a small source badge (Curated / Geoapify / Google Fallback / Offline Cache). Tap for a full profile; long-press for a quick sheet. |
| **Brew Lab** | The interactive Coffee Color Lab: step coffee (0–4 tbsp), sugar (0–4 tsp) and milk (0–200 ml) and watch an animated glass fill, blend colour and crema, name the drink and describe the taste. One tap resets the cup. |

The quiz lives on its own route: two questions (taste preference × energy goal) resolve
through a 16-entry matrix to one of 16 curated drinks, then show a taste profile,
caffeine/calorie indicators, the recommended order phrase with copy, and links into the
Order and Spots tabs.

## Getting started

```bash
flutter pub get
flutter run
```

Android, iOS and web runners are scaffolded, so you can also build directly:

```bash
flutter build apk
flutter build web --release
```

Requirements:

- Flutter **3.27 or newer** (the code uses `Color.withValues`, which replaced the
  deprecated `withOpacity`), Dart 3.6+.
- Network access on first launch: `google_fonts` fetches Poppins and Outfit at runtime and
  caches them. To ship fully offline, download the font files and register them under
  `flutter.fonts` instead.

## Architecture

```
lib/
├── main.dart                 # GetMaterialApp, theme, initial binding/route
├── bindings/                 # AppBinding, SplashBinding, MainShellBinding,
│                             # QuizBinding
├── routes/                   # AppRoutes + AppPages (splash, shell, quiz,
│                             # shop detail, voice order)
├── models/                   # CoffeeBeanModel, DrinkRecommendationModel,
│                             # CoffeeShopModel, BrewOption, QuizStep, MilkRatio
├── data/                     # Static content: beans, quiz, order options,
│                             # drink catalog + matrix, filter taxonomy
├── services/                 # GeoapifyCoffeeService, GooglePlacesCoffeeService,
│                             # DiscountsService, CoffeeApiService, MapsService,
│                             # LocationService
├── controllers/              # SplashController, CoffeeLabController,
│                             # QuizController, OrderBuilderController,
│                             # ShopDirectoryController, HomeController,
│                             # BeanGuideController, NavigationController
├── theme/                    # AppColors + AppTheme (Material 3)
├── widgets/                  # SoftCard, CoffeeCompassMark, SelectableChip,
│                             # meters, shop cards, quick sheet, header
├── utils/                    # Shop category icon/tint mapping
└── views/                    # MainShell (bottom nav) + the five screens
```

State flow is deliberately one-directional: views read reactive getters inside `Obx`,
controllers own the `Rx` state, and `data/` stays immutable `const` content.

### Live directory data

`ShopDirectoryController` loads Karachi coffee spots in this order: the remote
curated JSON feed, **Geoapify Places API v2**, the **Google Places API (New)**
fallback, and finally the bundled offline cache. It then joins the list with
active bank card discounts. Both live providers implement the
`CoffeePlacesProvider` interface in `lib/services/places_coffee_service.dart`.

- **Curated JSON:** `CafesService` fetches
  `https://raw.githubusercontent.com/jahanzaibinn/first-sip/main/data/cafes.json`
  (`CafesService.defaultRemoteUrl`, overridable with `--dart-define=CAFES_URL`).
  This list always appears and keeps its ratings, PKR menus and matched bank
  discounts. `assets/data/fallback_cafes.json` is the offline safety cache,
  used only when the remote feed and live providers all fail or return empty.
- **Merge and dedupe:** a curated café and a live café match when their
  normalized lowercase names are equal (punctuation and spaces removed) and
  their coordinates are within about 150 m. Curated rating, price range and
  discounts are kept; null `openingHours`, `phone` and `website` are filled
  from the live match with `copyWith(...)`. Unmatched live cafés are appended.
- **Provider switch and keys:** `ApiConfig` (`lib/services/api_config.dart`)
  owns `useGeoapifyPrimary = true` (default), `geoapifyApiKey` and
  `googlePlacesApiKey`, all read from `--dart-define=GEOAPIFY_API_KEY` and
  `--dart-define=GOOGLE_PLACES_API_KEY`. `PlacesConfig` forwards to
  `ApiConfig`. Empty keys and the sample placeholders
  `YOUR_GEOAPIFY_API_KEY` / `YOUR_GOOGLE_PLACES_API_KEY` count as "no key".
  No real key is stored in the repository.
- **Geoapify (live):** `GeoapifyCoffeeService` sends `GET` to
  `https://api.geoapify.com/v2/places` with `categories=catering.cafe`,
  `limit=200` and `apiKey`. `All Karachi` uses
  `filter=rect:66.90,24.75,67.25,25.05`; a neighbourhood chip uses its own
  circle filter: North Nazimabad `circle:67.038,24.94,4000`, DHA / Clifton
  `circle:67.055,24.812,5000`, Gulshan / Johar `circle:67.098,24.918,4500`,
  Bahadurabad `circle:67.071,24.878,3500`. Callers can also pass a centre and
  `radiusMeters` directly.
  `CoffeeShopModel.isValidCafeFeature` rejects every feature that is not a
  café before parsing: the name must be present, and `properties.categories`
  must contain `catering.cafe`, `catering.cafe.coffee_shop` or
  `catering.cafe.coffee`, or `properties.datasource.raw` must have
  `amenity=cafe`, `shop=coffee` or a `cuisine` that mentions coffee. Stores,
  car dealers, jewellers, salons and other non-café places are dropped.
  `CoffeeShopModel.fromGeoapify` returns `null` for invalid features or
  missing coordinates, and `listFromGeoapifyResponse` filters out those null
  entries. It maps   `properties.place_id` → `id`, `properties.name` → `name`,
  `properties.formatted` (or `address_line2`) → address, `lat`/`lon` (or
  `geometry.coordinates` in `[lon, lat]` order) → coordinates,
  `opening_hours`, `website` (with `https://` added when missing) and
  `contact.phone` / `raw.phone` / `raw.mobile` → `phone`. `rating` is `null`
  because Geoapify/OpenStreetMap has no star ratings, `source` is `Geoapify`,
  and `googleMapsUri` is the name search
  `https://www.google.com/maps/search/?api=1&query=<name>%2C%20Karachi`.
  Coordinates are checked before use: a `[lon, lat]` swap is fixed, and `0,0`
  or points outside Karachi (rough bounds lat 24.5–25.3, lon 66.6–67.6)
  reject the feature.
- **Fallback chain:** when Geoapify fails (timeout, non-200, quota error or an
  empty result) the controller tries `GooglePlacesCoffeeService` (only if a
  Google key is set). That preserved provider sends `POST` to
  `https://places.googleapis.com/v1/places:searchText` with `X-Goog-Api-Key` and
  the strict field mask
  `places.id,places.displayName,places.formattedAddress,places.currentOpeningHours,places.rating,places.googleMapsUri,places.location`
  (no spaces). `CoffeeShopModel.fromGooglePlaces` maps the reply, and
  `places.id` becomes `googlePlaceId`, the join key for discounts. If both
  live providers fail or the device is offline, the controller shows the
  bundled `assets/data/fallback_cafes.json` list.
- **Active source:** `activeSource` is `Geoapify`, `Google Fallback` or
  `Offline Cache`. The screen shows it in a small badge and the status line.
- **Google Maps links:** `MapsService.launchUriFor` builds the button link
  from the exact shop instance. Google Fallback keeps its canonical Places
  link (for example `maps.google.com/?cid=...`); every other shop uses a name
  search built from `shop.mapsQuery` (name, area/address, Karachi). A
  coordinate link is used only after `CoffeeShopModel.verifyCoordinates`
  confirms valid lat/lon inside Karachi for that same shop. Directions use
  `/maps/dir/` with the same name-based destination. In debug builds every
  launch prints `id`, `name`, `lat`, `lon` and the final URI.
- **Discounts:** `DiscountsService` reads `assets/data/active_discounts.json`
  from raw GitHub first, then from the bundled asset, and keeps only offers
  active today. Offers are matched to shops by `matched_place_id` == `places.id`
  first, then by normalized café name (Geoapify spots join by name).

Supply one or both keys at build or run time from environment variables:

```bash
flutter run --dart-define=GEOAPIFY_API_KEY="$GEOAPIFY_API_KEY"
flutter run --dart-define=GEOAPIFY_API_KEY="$GEOAPIFY_API_KEY" --dart-define=GOOGLE_PLACES_API_KEY="$GOOGLE_PLACES_API_KEY"
flutter build web --release --dart-define=GEOAPIFY_API_KEY="$GEOAPIFY_API_KEY"
```

`.env`, `.env.*` (except `.env.example`), key stores and `key.properties`
are ignored by git. Copy `.env.example` to `.env` for local use, and export
the values in your shell before running Flutter.

**Key safety:** never commit a real key. If a key was ever committed or
pushed, revoke it in the provider dashboard (Geoapify → API keys; Google
Cloud → APIs & Services → Credentials), create a new key, and restrict it to
the app or web origins. Then pass the new key only with `--dart-define`.

> **Leaked key notice:** commit `3ba9c8e` on `main` ("api key uploaded")
> added a real Geoapify key as the default value in
> `lib/services/places_coffee_service.dart`. The default was removed, but the
> old commit still exists in git history. Revoke that Geoapify key now and
> create a new one. If the history must be clean too, rewrite the branch
> with `git filter-repo` or BFG and force-push after coordinating with the
> team.

Get the Geoapify key from your Geoapify account and enable **Places API v2**
(the free plan includes daily credits). The Google key needs **Places API
(New)** enabled in Google Cloud. Restrict client keys to the app or web
origins. Optional overrides: `--dart-define=DISCOUNTS_URL=...` for the discounts
feed and `--dart-define=COFFEE_MENU_URL=...` for the older
`CoffeeApiService` menu payload.

The directory screen renders three states inside one `Obx`: pulsing skeleton
cards while loading, an error card with a **Retry** button, and the populated
list. When no live provider key is configured, a notice stays above the list
and tapping **Near me** shows a snackbar with the same message; curated or
offline spots still load and sort by distance. `RefreshIndicator` calls `refreshDirectory()`, keeping the visible list on
a failed refresh and reporting the problem in a snackbar.

### Active bank discount feed

`scripts/scrape_bank_discounts.py` collects Karachi café card offers from
cardwise.pk place pages and the oraan.com Karachi café list, parses
`bank`, `card_tier`, `discount_text`, `cafe_name`, `start_date`, `end_date` and
`valid_until`, and keeps **only** offers that are active on the run date. Offers
with no verifiable date are dropped. It uses a browser `User-Agent`, request
timeouts, a `try/except` per source and per place page, and deduplicates by
`(bank, cafe_name, discount_text, valid_until)`.

```bash
pip install -r scripts/requirements.txt
python scripts/scrape_bank_discounts.py             # writes assets/data/active_discounts.json
python scripts/scrape_bank_discounts.py --dry-run   # print the feed only
python scripts/scrape_bank_discounts.py --today 2026-12-17 --max-places 10
```

If the script runs on a schedule (for example a daily GitHub Actions cron),
commit the refreshed `assets/data/active_discounts.json`; the app also reads the
raw GitHub copy at launch, so a push reaches installed apps without a rebuild.
To fill `matched_place_id` for every café, export `GOOGLE_PLACES_API_KEY` before
running the script: it resolves each name through Places, caches results in
`scripts/place_id_cache.json`, and rewrites `matched_place_id` in the feed.

Feed shape:
`{"generated_at": "...", "checked_on": "YYYY-MM-DD", "count": N, "sources": {...}, "discounts": [{"bank": "Meezan Bank", "card_tier": "...", "discount_text": "50% off", "cafe_name": "Esquires Coffee Pakistan", "matched_place_id": null, "start_date": null, "end_date": "2026-12-31", "valid_until": "2026-12-31", ...}]}`.

### Order phrase composition

`OrderBuilderController.orderPhrase` is a pure getter over five `Rx<BrewOption>` values,
so any chip tap rebuilds only the banner. The drink name is built as
`size + temperature + milk + core`, where the core depends on base + milk:

| Base | With milk | Black |
| --- | --- | --- |
| Espresso Shot | Cortado | Espresso |
| Double Shot | Latte | Doppio |
| Cold Brew | Cold Brew | Cold Brew |
| Drip | Café au Lait | Filter Coffee |

Sweetness + flavour then produce the tail:
"…with half-sweet Caramel, please." Cold brew forces iced, and `caffeineMg`/`calories`
scale with size.

### Palette

| Token | Hex |
| --- | --- |
| Cream (background) | `#FDFBF7` |
| Deep espresso | `#1E100A` |
| Caramel | `#C8963E` |
| Almond | `#F4ECE1` |
| Charcoal | `#222222` |
| Muted gray | `#7A726C` |

Supporting tones (crema, hazelnut, oat, mint, chili) live in `lib/theme/app_colors.dart`.

### App icon

The launcher icon is generated, not hand-drawn:

```bash
python3 tool/generate_app_icon.py   # needs Pillow
```

It writes `assets/icon/app_icon.png` (1024×1024 espresso tile) and
`assets/icon/app_icon_foreground.png` (transparent adaptive layer). Both are wired up
in `pubspec.yaml` under `flutter_launcher_icons`, which also sets the Android adaptive
background to `#1E100A`. Regenerate the native mipmaps and iOS icon set with:

```bash
dart run flutter_launcher_icons
```

## Checks

```bash
flutter analyze
flutter test
```

`flutter analyze` is clean. The tests cover the exact counter phrase, black-coffee
naming, cold-brew temperature locking, size-scaled caffeine, reset behaviour, the
quiz state machine including result navigation, JSON parsing and PKR derivation,
HTTP error handling, Places request headers and field mask, discount date
filtering and joining, fallback handling, the directory controller's
loading/error/filter state, and the Brew Lab colour engine (espresso → macchiato →
latte → milky beige, sugar crema and drink naming).
