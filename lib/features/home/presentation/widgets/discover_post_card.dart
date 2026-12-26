import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../../../../core/constants/iraq_governorates.dart';

import 'package:flutter/material.dart';

import '../../../../core/models/product.dart';
import '../../../../core/models/service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import 'discover_price_filter.dart';

class DiscoverPostCard extends StatefulWidget {
  final Product? product;
  final Service? service;
  final double? distanceKm;
  final bool compact;
  final VoidCallback onTap;
  final Future<bool> Function(bool isFavorite) onFavoriteTap;
  final Future<bool> Function(bool isLiked)? onLikeTap;

  const DiscoverPostCard({
    super.key,
    this.product,
    this.service,
    this.distanceKm,
    this.compact = false,
    required this.onTap,
    required this.onFavoriteTap,
    this.onLikeTap,
  }) : assert(
          (product != null && service == null) ||
              (product == null && service != null),
          'Either product or service must be provided, but not both',
        );

  @override
  State<DiscoverPostCard> createState() => _DiscoverPostCardState();
}

class _DiscoverPostCardState extends State<DiscoverPostCard> {
  late bool _isFavorite;
  late bool _isLiked;
  late int _likeCount;
  bool _favoriteBusy = false;
  bool _likeBusy = false;
  String get _listingKey => widget.product != null
      ? "product:${widget.product!.id}" : "service:${widget.service!.id}";

  static const String _fallbackImageAsset = 'assets/images/KeinBild.jpeg';

  bool _isLegacyLogoPlaceholder(String value) {
    if (value.isEmpty) return false;
    final normalized = value.toLowerCase();
    return normalized.contains('assets/loqta_logo.png') ||
        normalized.contains('assets/loqta_logo1.png') ||
        normalized.endsWith('/loqta_logo.png') ||
        normalized.endsWith('/loqta_logo1.png') ||
        normalized == 'loqta_logo.png' ||
        normalized == 'loqta_logo1.png';
  }

  Widget _buildFallbackImage() {
    return Image.asset(
      _fallbackImageAsset,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          color: Colors.grey[250],
          alignment: Alignment.center,
          child: const Icon(Icons.image_not_supported),
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
    _isFavorite =
        widget.product?.isFavorite ?? widget.service?.isFavorite ?? false;
    _isLiked = widget.product?.isLiked ?? widget.service?.isLiked ?? false;
    _likeCount = widget.product?.likeCount ?? widget.service?.likeCount ?? 0;
  }

  @override
  void didUpdateWidget(covariant DiscoverPostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldKey = oldWidget.product != null
        ? 'product:${oldWidget.product!.id}' : 'service:${oldWidget.service!.id}';
    if (oldKey != _listingKey) {
      _favoriteBusy = false;
      _likeBusy = false;
    }
    if (!_favoriteBusy) {
      _isFavorite = widget.product?.isFavorite ?? widget.service?.isFavorite ?? false;
    }
    if (!_likeBusy) {
      _isLiked = widget.product?.isLiked ?? widget.service?.isLiked ?? false;
      _likeCount = widget.product?.likeCount ?? widget.service?.likeCount ?? 0;
    }
  }

  Future<void> _toggleFavorite() async {
    if (_favoriteBusy) return;
    final key = _listingKey;
    final previous = _isFavorite;
    final desired = !previous;
    setState(() {
      _favoriteBusy = true;
      _isFavorite = desired;
      widget.product?.isFavorite = desired;
      widget.service?.isFavorite = desired;
    });
    bool success = false;
    try {
      success = await widget.onFavoriteTap(desired);
    } catch (_) {
      // Revert optimistic state if the caller or transport fails.
    }
    if (!mounted || key != _listingKey) return;
    setState(() {
      _favoriteBusy = false;
      if (!success) {
        _isFavorite = previous;
        widget.product?.isFavorite = previous;
        widget.service?.isFavorite = previous;
      }
    });
  }

  Future<void> _toggleLike() async {
    if (_likeBusy || widget.onLikeTap == null) return;
    final key = _listingKey;
    final previous = _isLiked;
    final previousCount = _likeCount;
    final initialModelCount = widget.product?.likeCount ?? widget.service?.likeCount ?? 0;
    final desired = !previous;
    setState(() {
      _likeBusy = true;
      _isLiked = desired;
      _likeCount = desired ? _likeCount + 1 : (_likeCount > 0 ? _likeCount - 1 : 0);
      widget.product?.isLiked = desired;
      widget.service?.isLiked = desired;
    });
    bool success = false;
    try {
      success = await widget.onLikeTap!(desired);
    } catch (_) {
      // Revert optimistic state if the caller or transport fails.
    }
    if (!mounted || key != _listingKey) return;
    setState(() {
      _likeBusy = false;
      if (!success) {
        _isLiked = previous;
        _likeCount = previousCount;
        widget.product?.isLiked = previous;
        widget.service?.isLiked = previous;
      } else {
        final latest = widget.product?.likeCount ?? widget.service?.likeCount ?? 0;
        // A server snapshot/provider cache may have arrived during the request.
        if (latest != initialModelCount) _likeCount = latest;
      }
    });
  }

  String _fmtNum(num v) {
    final s = v.toStringAsFixed(0);
    final neg = s.startsWith('-');
    final digits = neg ? s.substring(1) : s;
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    return (neg ? '-' : '') + buf.toString();
  }

  Widget _detailsLayout(Widget details) =>
      widget.compact ? Expanded(flex: 3, child: details) : details;

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final isProduct = widget.product != null;
    final imageCount = isProduct
        ? widget.product!.images.length +
            ((widget.product!.imageUrl.isNotEmpty &&
                    !widget.product!.images.contains(widget.product!.imageUrl))
                ? 1
                : 0)
        : widget.service!.images.length;

    final title = isProduct ? widget.product!.name : widget.service!.title;
    final city = localizedIraqCity(
        isProduct ? widget.product!.city : widget.service!.city,
        arabic: isArabic);
    final locationText = (widget.distanceKm != null &&
            widget.distanceKm! <= 2000)
        ? '$city • ${widget.distanceKm! < 10 ? widget.distanceKm!.toStringAsFixed(1) : _fmtNum(widget.distanceKm!)} ${isArabic ? 'كم' : 'km'}'
        : city;
    final cost = discoverListingPrice(widget.product ?? widget.service!);
    final priceText = isProduct
        ? (widget.product!.currency.trim().toUpperCase() == 'USD'
            ? '\$' + formatDiscoverAmount(widget.product!.price)
            : '${formatDiscoverAmount(widget.product!.price)} ${widget.product!.currency}')
        : cost != null
            ? '${formatDiscoverAmount(cost.amount)} ${cost.currency.code}'
            : widget.service!.salary.trim().isEmpty
                ? (isArabic ? 'السعر غير محدد' : 'Price not specified')
                : const ['حسب الاتفاق', 'by agreement'].contains(widget.service!.salary.trim().toLowerCase())
                    ? (isArabic ? 'حسب الاتفاق' : 'By agreement')
                    : widget.service!.salary;
    final viewCount =
        isProduct ? widget.product!.viewCount : widget.service!.viewCount;
    final productThumbUrl = isProduct
        ? (widget.product!.attributes['discoverThumbUrl'] ?? '').toString()
        : '';
    final serviceThumbUrl =
        isProduct ? '' : (widget.service!.discoverThumbUrl ?? '');
    final imageUrl = isProduct
        ? (productThumbUrl.isNotEmpty
            ? productThumbUrl
            : (widget.product!.imageUrl.isNotEmpty
                ? widget.product!.imageUrl
                : (widget.product!.images.isNotEmpty
                    ? widget.product!.images.first
                    : '')))
        : (serviceThumbUrl.isNotEmpty
            ? serviceThumbUrl
            : (widget.service!.images.isNotEmpty
                ? widget.service!.images[0]
                : ''));
    final resolvedImageUrl = _isLegacyLogoPlaceholder(imageUrl) ? '' : imageUrl;
    final listingMode = isProduct
        ? (widget.product!.attributes['listingMode'] ?? '').toString()
        : '';
    final deliveryMode = isProduct
        ? (widget.product!.attributes['deliveryMode'] ?? '').toString()
        : '';
    final listingText = listingMode == 'sell'
        ? (isArabic ? 'للبيع' : 'For sale')
        : listingMode == 'rent'
            ? (isArabic ? 'للإيجار' : 'For rent')
            : listingMode == 'both'
                ? (isArabic ? 'للبيع أو للإيجار' : 'For sale or rent')
                : '';
    final deliveryText = deliveryMode == 'no_delivery'
        ? (isArabic ? 'لا توجد خدمة توصيل' : 'No delivery service')
        : deliveryMode == 'delivery_available'
            ? (isArabic ? 'متوفرة خدمة توصيل' : 'Delivery available')
            : '';

    final boostUntil =
        isProduct ? widget.product!.boostUntil : widget.service!.boostUntil;
    final expired = widget.product?.isExpiredAt(DateTime.now()) ?? false;
    final isBoostActive =
        !expired && boostUntil != null && boostUntil.isAfter(DateTime.now());

    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Flex(
            direction: widget.compact ? Axis.horizontal : Axis.vertical,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: widget.compact ? 2 : 1,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
              Positioned.fill(
                child: resolvedImageUrl.isNotEmpty
                    ? (resolvedImageUrl.startsWith('http://') ||
                            resolvedImageUrl.startsWith('https://') ||
                            resolvedImageUrl.startsWith('gs://'))
                        ? Image.network(
                            resolvedImageUrl,
                            fit: BoxFit.cover,
                            cacheWidth: 520,
                            cacheHeight: 520,
                            filterQuality: FilterQuality.low,
                            errorBuilder: (context, error, stackTrace) {
                              return _buildFallbackImage();
                            },
                          )
                        : kIsWeb
                            ? _buildFallbackImage()
                            : Image.file(
                            File(resolvedImageUrl),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return _buildFallbackImage();
                            },
                          )
                    : _buildFallbackImage(),
              ),
              PositionedDirectional(
                top: 8,
                end: 8,
                child: GestureDetector(
                  onTap: _favoriteBusy ? null : _toggleFavorite,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      _isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: _isFavorite ? Colors.red : Colors.grey[700],
                      size: 16,
                    ),
                  ),
                ),
              ),
              if (isBoostActive)
                PositionedDirectional(
                  top: 8,
                  start: 8,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFFE082), Color(0xFFFFC107)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF8C6A00),
                        width: 0.6,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.rocket_launch,
                          size: 11,
                          color: Color(0xFF4E3900),
                        ),
                        const SizedBox(width: 3),
                        Text(
                          isArabic ? 'مُرَوَّج' : 'BOOST',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: const Color(0xFF4E3900),
                            fontWeight: FontWeight.w800,
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (imageCount > 1)
                PositionedDirectional(
                  top: isBoostActive ? 40 : 8,
                  start: 8,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.68),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.photo_library_outlined,
                          size: 12,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isArabic ? '$imageCount صور' : '$imageCount photos',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              PositionedDirectional(
                bottom: 6,
                start: 6,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(7),
                    color: expired ? colors.errorContainer
                        : isProduct ? colors.surface : const Color(0xFF116C7A),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    child: Text(
                      expired ? (isArabic ? 'منتهي' : 'Expired')
                          : isProduct
                              ? (listingText.isNotEmpty ? listingText : (isArabic ? 'منتج' : 'Product'))
                              : (isArabic ? 'خدمة' : 'Service'),
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                        color: expired ? colors.onErrorContainer
                            : isProduct ? colors.onSurface : Colors.white),
                    ),
                  ),
                ),
              ),
                  ],
                ),
              ),
              _detailsLayout(Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: widget.compact ? MainAxisAlignment.center : MainAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.titleSmall.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        priceText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? const Color(0xFFFFB871)
                              : const Color(0xFFB54708),
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      Row(
                        children: [
                          Icon(Icons.location_on_outlined, size: 13, color: colors.onSurfaceVariant),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              locationText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.labelSmall.copyWith(
                                color: colors.onSurfaceVariant,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (isProduct &&
                          (listingText.isNotEmpty || deliveryText.isNotEmpty))
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            [listingText, deliveryText]
                                .where((e) => e.isNotEmpty)
                                .join(' • '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.labelSmall.copyWith(
                              color: colors.onSurfaceVariant,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      const SizedBox(height: 3),
                      Divider(height: 1, color: colors.outlineVariant),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          GestureDetector(
                            onTap: widget.onLikeTap == null || _likeBusy ? null : _toggleLike,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.thumb_up,
                                  size: 12,
                                  color:
                                      _isLiked ? Colors.blue : Colors.grey[600],
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  _fmtNum(_likeCount),
                                  style: AppTextStyles.labelSmall.copyWith(
                                    color: colors.onSurfaceVariant,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          Icon(
                            Icons.remove_red_eye,
                            size: 12,
                            color: Colors.grey[600],
                          ),
                          const SizedBox(width: 2),
                          Text(
                            _fmtNum(viewCount),
                            style: AppTextStyles.labelSmall.copyWith(
                              color: colors.onSurfaceVariant,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
              )),
            ],
          ),
        ),
      ),
    );
  }
}
