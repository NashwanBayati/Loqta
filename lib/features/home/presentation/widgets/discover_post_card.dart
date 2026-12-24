import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../../../../core/constants/iraq_governorates.dart';

import 'package:flutter/material.dart';

import '../../../../core/models/product.dart';
import '../../../../core/models/service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';

class DiscoverPostCard extends StatefulWidget {
  final Product? product;
  final Service? service;
  final double? distanceKm;
  final VoidCallback onTap;
  final Future<bool> Function(bool isFavorite) onFavoriteTap;
  final Future<bool> Function(bool isLiked)? onLikeTap;

  const DiscoverPostCard({
    super.key,
    this.product,
    this.service,
    this.distanceKm,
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
    _isFavorite =
        widget.product?.isFavorite ?? widget.service?.isFavorite ?? false;
    _isLiked = widget.product?.isLiked ?? widget.service?.isLiked ?? false;
    _likeCount = widget.product?.likeCount ?? widget.service?.likeCount ?? 0;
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
    final priceText = isProduct
        ? (widget.product!.currency == 'IQD'
            ? '${_fmtNum(widget.product!.price)} IQD'
            : '\$${_fmtNum(widget.product!.price)}')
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
    final isBoostActive =
        boostUntil != null && boostUntil.isAfter(DateTime.now());

    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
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
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.04),
                        Colors.black.withValues(alpha: 0.45),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: GestureDetector(
                  onTap: () async {
                    final previous = _isFavorite;
                    final next = !_isFavorite;
                    setState(() {
                      _isFavorite = next;
                      if (isProduct) {
                        widget.product!.isFavorite = next;
                      } else {
                        widget.service!.isFavorite = next;
                      }
                    });
                    final ok = await widget.onFavoriteTap(next);
                    if (!mounted || ok) return;
                    setState(() {
                      _isFavorite = previous;
                      if (isProduct) {
                        widget.product!.isFavorite = previous;
                      } else {
                        widget.service!.isFavorite = previous;
                      }
                    });
                  },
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
                Positioned(
                  top: 8,
                  left: 8,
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
                Positioned(
                  top: isBoostActive ? 40 : 8,
                  left: 8,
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
              Positioned(
                left: 8,
                right: 8,
                bottom: 8,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.titleSmall.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: Colors.black,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              locationText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.labelSmall.copyWith(
                                color: Colors.grey[700],
                                fontSize: 10,
                              ),
                            ),
                          ),
                          Text(
                            priceText,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? const Color(0xFFD4AF37)
                                  : AppColors.primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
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
                              color: Colors.grey[700],
                              fontSize: 10,
                            ),
                          ),
                        ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          GestureDetector(
                            onTap: widget.onLikeTap == null
                                ? null
                                : () async {
                                    final previousLiked = _isLiked;
                                    final previousCount = _likeCount;
                                    final next = !_isLiked;
                                    setState(() {
                                      _isLiked = next;
                                      _likeCount = next
                                          ? _likeCount + 1
                                          : (_likeCount > 0
                                              ? _likeCount - 1
                                              : 0);
                                      if (isProduct) {
                                        widget.product!.isLiked = next;
                                      } else {
                                        widget.service!.isLiked = next;
                                      }
                                    });
                                    final ok = await widget.onLikeTap!(next);
                                    if (!mounted || ok) return;
                                    setState(() {
                                      _isLiked = previousLiked;
                                      _likeCount = previousCount;
                                      if (isProduct) {
                                        widget.product!.isLiked = previousLiked;
                                      } else {
                                        widget.service!.isLiked = previousLiked;
                                      }
                                    });
                                  },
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
                                  _likeCount.toString(),
                                  style: AppTextStyles.labelSmall.copyWith(
                                    color: Colors.grey[700],
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.remove_red_eye,
                            size: 12,
                            color: Colors.grey[600],
                          ),
                          const SizedBox(width: 2),
                          Text(
                            viewCount.toString(),
                            style: AppTextStyles.labelSmall.copyWith(
                              color: Colors.grey[700],
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
