import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// The detail page uses the actual listing photos rather than cropped discovery
/// thumbnails. Older listings may only have a cover URL, or both a cover and an
/// image list. Retain every unique, nonempty real source in its existing order.
List<String> productDetailImageSources(List<String> images, String imageUrl) {
  return <String>{
    for (final image in [...images, imageUrl])
      if (image.trim().isNotEmpty) image.trim(),
  }.toList(growable: false);
}

typedef ProductPhotoBuilder = Widget Function(
    BuildContext context, String source, BoxFit fit, int cacheWidth);

Widget buildProductDetailPhoto(
    BuildContext context, String source, BoxFit fit, int cacheWidth) {
  Widget fallback(BuildContext context, Object error, StackTrace? stackTrace) =>
      Center(
        child: Icon(Icons.image_not_supported_outlined,
            size: 32, color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
  if (source.startsWith('http://') || source.startsWith('https://')) {
    return Image.network(source,
        fit: fit, width: double.infinity, height: double.infinity,
        cacheWidth: cacheWidth, filterQuality: FilterQuality.medium,
        errorBuilder: fallback);
  }
  if (source.startsWith('assets/') || source.startsWith('packages/')) {
    return Image.asset(source,
        fit: fit, width: double.infinity, height: double.infinity,
        cacheWidth: cacheWidth, errorBuilder: fallback);
  }
  // Image.file is unsupported on web. A legacy native file source must never
  // make the web detail page or fullscreen viewer throw.
  if (kIsWeb) return fallback(context, StateError('Local image'), null);
  String path;
  try {
    path = source.startsWith('file://') ? Uri.parse(source).toFilePath() : source;
  } on FormatException catch (error) {
    return fallback(context, error, null);
  } on UnsupportedError catch (error) {
    return fallback(context, error, null);
  }
  return Image.file(
    File(path),
    fit: fit,
    width: double.infinity,
    height: double.infinity,
    cacheWidth: cacheWidth,
    errorBuilder: fallback,
  );
}

/// Standalone gallery deliberately independent of Firebase/authentication. The
/// caller provides a fullscreen callback, so navigation and data are testable
/// without a live backend.
class ProductDetailGallery extends StatefulWidget {
  const ProductDetailGallery({
    super.key,
    required this.sources,
    required this.arabic,
    required this.onOpen,
    this.imageBuilder = buildProductDetailPhoto,
  });

  final List<String> sources;
  final bool arabic;
  final ValueChanged<int> onOpen;
  final ProductPhotoBuilder imageBuilder;

  @override
  State<ProductDetailGallery> createState() => _ProductDetailGalleryState();
}

class _ProductDetailGalleryState extends State<ProductDetailGallery> {
  final _pageController = PageController();
  final _thumbController = ScrollController();
  int _current = 0;

  @override
  void didUpdateWidget(covariant ProductDetailGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.sources, widget.sources)) {
      _current = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_pageController.hasClients) _pageController.jumpToPage(0);
        if (_thumbController.hasClients) _thumbController.jumpTo(0);
      });
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _thumbController.dispose();
    super.dispose();
  }

  void _changed(int index) {
    if (index >= widget.sources.length) return;
    if (_current != index) setState(() => _current = index);
    if (_thumbController.hasClients) {
      final position = _thumbController.position;
      final offset = (index * 80.0 - position.viewportDimension / 2 + 40)
          .clamp(0.0, position.maxScrollExtent)
          .toDouble();
      _thumbController.animateTo(offset,
          duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
    }
  }

  String get _zoomLabel => widget.arabic ? 'تكبير الصورة' : 'Enlarge photo';
  String _photoLabel(int index) => widget.arabic
      ? 'الصورة ${index + 1} من ${widget.sources.length}'
      : 'Photo ${index + 1} of ${widget.sources.length}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final backdrop = dark ? theme.colorScheme.surfaceContainerHighest
        : const Color(0xFFE5EFF1);
    final hasPhotos = widget.sources.isNotEmpty;
    final pageIndex = hasPhotos ? _current.clamp(0, widget.sources.length - 1).toInt() : 0;
    return LayoutBuilder(builder: (context, constraints) {
      final height = (constraints.maxWidth * 0.70).clamp(186.0, 360.0).toDouble();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: ColoredBox(
              color: backdrop,
              child: SizedBox(
                height: height,
                child: hasPhotos ? Stack(children: [
                  PageView.builder(
                    key: const ValueKey('product-photo-pages'),
                    controller: _pageController,
                    itemCount: widget.sources.length,
                    onPageChanged: _changed,
                    itemBuilder: (context, index) => Semantics(
                      label: _photoLabel(index), button: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => widget.onOpen(index),
                        child: widget.imageBuilder(context, widget.sources[index], BoxFit.contain, 1440),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    end: 8, top: 8,
                    child: Material(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      child: IconButton(
                        key: const ValueKey('product-photo-zoom'),
                        tooltip: _zoomLabel,
                        onPressed: () => widget.onOpen(pageIndex),
                        icon: const Icon(Icons.fullscreen_rounded),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    end: 10, bottom: 10,
                    child: IgnorePointer(
                      child: Semantics(
                        label: _photoLabel(pageIndex),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            child: Text('${pageIndex + 1}/${widget.sources.length}',
                                textDirection: TextDirection.ltr,
                                style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ]) : Center(child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.image_not_supported_outlined, size: 40,
                        color: theme.colorScheme.onSurfaceVariant),
                    const SizedBox(height: 8),
                    Text(widget.arabic ? 'لا توجد صور' : 'No photos',
                        style: theme.textTheme.bodyMedium),
                  ],
                )),
              ),
            ),
          ),
          if (widget.sources.length > 1) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 58,
              child: ListView.separated(
                key: const ValueKey('product-photo-thumbnails'),
                controller: _thumbController,
                scrollDirection: Axis.horizontal,
                itemCount: widget.sources.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final selected = index == pageIndex;
                  return Semantics(
                    button: true, selected: selected, label: _photoLabel(index),
                    child: Material(
                      color: backdrop,
                      borderRadius: BorderRadius.circular(11),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: ValueKey('product-photo-thumb-$index'),
                        onTap: () => _pageController.animateToPage(index,
                            duration: const Duration(milliseconds: 230), curve: Curves.easeOut),
                        child: Container(
                          width: 72,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: selected ? const Color(0xFFF97316) : theme.colorScheme.outlineVariant,
                              width: selected ? 2 : 1,
                            ),
                          ),
                          child: widget.imageBuilder(context, widget.sources[index], BoxFit.contain, 180),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      );
    });
  }
}

/// The same buyer/owner actions are pinned once, outside the scrolling content.
class ProductDetailActions extends StatelessWidget {
  const ProductDetailActions({
    super.key,
    required this.arabic,
    required this.isOwner,
    required this.onPrimary,
    required this.onShare,
  });

  final bool arabic;
  final bool isOwner;
  final VoidCallback onPrimary;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final primary = FilledButton.icon(
      key: const ValueKey('product-detail-primary'),
      onPressed: onPrimary,
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFFF97316),
        foregroundColor: const Color(0xFF281407),
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: Icon(isOwner ? Icons.edit_outlined : Icons.chat_bubble_outline, size: 19),
      label: Text(isOwner ? (arabic ? 'تعديل' : 'Edit')
          : (arabic ? 'مراسلة البائع' : 'Message seller'),
          textAlign: TextAlign.center),
    );
    final share = FilledButton.tonalIcon(
      key: const ValueKey('product-detail-share'),
      onPressed: onShare,
      style: FilledButton.styleFrom(
        backgroundColor: dark ? theme.colorScheme.surfaceContainerHighest : const Color(0xFFE8F4F6),
        foregroundColor: dark ? theme.colorScheme.onSurface : const Color(0xFF0C6476),
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: const Icon(Icons.share_outlined, size: 19),
      label: Text(arabic ? 'مشاركة' : 'Share'),
    );
    return Material(
      color: theme.colorScheme.surface,
      elevation: 3,
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: LayoutBuilder(builder: (context, constraints) {
                final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
                if (constraints.maxWidth < 270 || scale > 1.6) {
                  return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [primary, const SizedBox(height: 7), share]);
                }
                return Row(children: [
                  Expanded(flex: 3, child: primary),
                  const SizedBox(width: 9),
                  Expanded(flex: 2, child: share),
                ]);
              }),
            ),
          ),
        ),
      ),
    );
  }
}
