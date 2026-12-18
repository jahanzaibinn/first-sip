import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/bank_discount_model.dart';
import '../models/coffee_shop_model.dart';
import '../theme/app_colors.dart';
import '../utils/shop_style.dart';
import 'soft_card.dart';

class _CategoryBadge extends StatelessWidget {
  const _CategoryBadge({required this.shop});

  final CoffeeShopModel shop;

  @override
  Widget build(BuildContext context) {
    final category = shop.categories.first;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: AppColors.caramel.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(
        shopCategoryIcon(category),
        size: 19,
        color: shopCategoryTint(category),
      ),
    );
  }
}

class _RatingPill extends StatelessWidget {
  const _RatingPill({required this.rating});

  /// Null when the provider has no star rating (Geoapify/OpenStreetMap).
  final double? rating;

  @override
  Widget build(BuildContext context) {
    final value = rating;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.almond,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (value != null) ...[
            const Icon(Icons.star_rounded, size: 13, color: AppColors.caramel),
            const SizedBox(width: 3),
          ],
          Text(
            value == null ? 'Unrated' : value.toStringAsFixed(1),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: value == null
                      ? AppColors.mutedGray
                      : AppColors.espresso,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

/// Green "Open now" or red "Closed now" pill from Places opening hours.
class _OpenPill extends StatelessWidget {
  const _OpenPill({required this.shop});

  final CoffeeShopModel shop;

  @override
  Widget build(BuildContext context) {
    final open = shop.isOpenNow;
    if (open == null) return const SizedBox.shrink();
    final color = open ? AppColors.mint : AppColors.chili;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            open ? 'Open now' : 'Closed now',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

/// One matched active bank card discount, e.g. `Meezan Bank · 50% off`.
class _DiscountPill extends StatelessWidget {
  const _DiscountPill({required this.offer});

  final BankDiscountModel offer;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.caramel.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.caramel.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.local_offer_rounded,
            size: 11,
            color: AppColors.caramelDeep,
          ),
          const SizedBox(width: 4),
          Text(
            offer.summary,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.espresso,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

/// Wide card used in the horizontally scrolling home spotlight rail.
class SpotlightShopCard extends StatelessWidget {
  const SpotlightShopCard({
    super.key,
    required this.shop,
    required this.onTap,
  });

  final CoffeeShopModel shop;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final footerLabel = shop.hasDiscounts
        ? shop.discounts.first.summary
        : shop.menu.isEmpty
            ? shop.openNowLabel
            : shop.priceRange;

    return SizedBox(
      width: 266,
      child: SoftCard(
        color: AppColors.cream,
        borderRadius: 26,
        padding: const EdgeInsets.all(16),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _CategoryBadge(shop: shop),
                const Spacer(),
                _RatingPill(rating: shop.rating),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              shop.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 2),
            Text(
              shop.tagline,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.almond,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.place_outlined,
                    size: 13,
                    color: AppColors.mutedGray,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      shop.area,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.mutedGray,
                          ),
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    footerLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: shop.hasDiscounts
                              ? AppColors.caramelDeep
                              : AppColors.hazelnut,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                Text(
                  'Details',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: AppColors.caramelDeep,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const Icon(
                  Icons.arrow_forward_rounded,
                  size: 14,
                  color: AppColors.caramelDeep,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-width list card used in the Karachi spot finder. Shows the area and
/// coordinate tags, live open or closed status, rating, address, matched bank
/// discounts and a "Google Maps" button.
class DirectoryShopCard extends StatelessWidget {
  const DirectoryShopCard({
    super.key,
    required this.shop,
    required this.onTap,
    this.onLongPress,
    this.onGoogleMaps,
    this.distanceLabel,
  });

  final CoffeeShopModel shop;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onGoogleMaps;

  /// Live distance from the device, e.g. `1.4 km`, shown beside the area.
  final String? distanceLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visibleOffers = shop.discounts.take(3).toList(growable: false);
    final hiddenOffers = shop.discounts.length - visibleOffers.length;

    return SoftCard(
      color: AppColors.cream,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _CategoryBadge(shop: shop),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shop.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(
                          Icons.place_outlined,
                          size: 12,
                          color: AppColors.mutedGray,
                        ),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            shop.area,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                        if (distanceLabel != null) ...[
                          const SizedBox(width: 6),
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.almond,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                distanceLabel!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: AppColors.caramelDeep,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (shop.coordinatesLabel != null) ...[
                          const SizedBox(width: 6),
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.almond,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                shop.coordinatesLabel!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: AppColors.mutedGray,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _RatingPill(rating: shop.rating),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (shop.isOpenNow != null) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: _OpenPill(shop: shop),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  shop.displayAddress,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
                ),
              ),
            ],
          ),
          if ((shop.openingHours ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.schedule_rounded,
                  size: 13,
                  color: AppColors.mutedGray,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    shop.openingHours!.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ],
          if ((shop.website ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.language_rounded,
                  size: 13,
                  color: AppColors.caramelDeep,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: InkWell(
                    onTap: () => launchUrl(
                      Uri.parse(shop.website!.trim()),
                      mode: LaunchMode.externalApplication,
                    ),
                    child: Text(
                      shop.website!.trim(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.caramelDeep,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (visibleOffers.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final offer in visibleOffers) _DiscountPill(offer: offer),
                if (hiddenOffers > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.almond,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '+$hiddenOffers more',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.caramelDeep,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              if (onGoogleMaps != null)
                OutlinedButton.icon(
                  onPressed: onGoogleMaps,
                  icon: const Icon(Icons.map_outlined, size: 15),
                  label: const Text('Google Maps'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.espresso,
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    side: const BorderSide(color: AppColors.crema),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    textStyle: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  shop.hasDiscounts
                      ? '${shop.discounts.length} offer${shop.discounts.length == 1 ? '' : 's'}'
                      : 'View spot',
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.mutedGray,
                      ),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppColors.mutedGray,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
