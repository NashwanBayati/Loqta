import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'guided_listing_scaffold.dart';

class ListingPhoto {
  const ListingPhoto(this.path, {this.bytes});
  final String path;
  final Uint8List? bytes;
  bool get remote => path.startsWith('https://') || path.startsWith('http://');
}

class ListingPhotosEditor extends StatefulWidget {
  const ListingPhotosEditor({
    super.key,
    required this.photos,
    required this.onChanged,
    required this.onBusyChanged,
    required this.requiredPhoto,
  });
  final List<ListingPhoto> photos;
  final ValueChanged<List<ListingPhoto>> onChanged;
  final ValueChanged<bool> onBusyChanged;
  final bool requiredPhoto;
  @override
  State<ListingPhotosEditor> createState() => _ListingPhotosEditorState();
}

class _ListingPhotosEditorState extends State<ListingPhotosEditor> {
  final ImagePicker _picker = ImagePicker();
  bool _busy = false;
  String _tr(String ar, String en) => listingTr(context, ar, en);
  Future<void> _pick(bool camera) async {
    if (_busy || widget.photos.length >= 3) return;
    setState(() => _busy = true);
    widget.onBusyChanged(true);
    try {
      final List<XFile> selected;
      if (camera) {
        final file = await _picker.pickImage(
          source: ImageSource.camera,
          maxWidth: 1024,
          maxHeight: 1024,
          imageQuality: 85,
        );
        selected = file == null ? [] : [file];
      } else {
        selected = await _picker.pickMultiImage(
          maxWidth: 1024,
          maxHeight: 1024,
          imageQuality: 85,
        );
      }
      if (!mounted) return;
      final photos = List<ListingPhoto>.of(widget.photos);
      int skipped = 0;
      for (final file in selected) {
        if (photos.length >= 3) {
          skipped++;
          continue;
        }
        final size = await file.length();
        if (size <= 0 || size > 5 * 1024 * 1024) {
          skipped++;
          continue;
        }
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
          skipped++;
          continue;
        }
        photos.add(ListingPhoto(file.path, bytes: bytes));
      }
      if (!mounted) return;
      widget.onChanged(photos);
      if (skipped > 0)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _tr(
                'أضيفت الصور الصالحة فقط (٣ صور، حتى ٥ ميغابايت للصورة).',
                'Only valid photos were added (up to 3, 5 MB per photo).',
              ),
            ),
          ),
        );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _tr(
                'تعذر فتح الصور. حاول مرة أخرى.',
                'Could not open images. Try again.',
              ),
            ),
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        widget.onBusyChanged(false);
      }
    }
  }

  void _remove(int index) {
    final list = List<ListingPhoto>.of(widget.photos)..removeAt(index);
    widget.onChanged(list);
  }

  void _makeFirst(int index) {
    final list = List<ListingPhoto>.of(widget.photos);
    final photo = list.removeAt(index);
    list.insert(0, photo);
    widget.onChanged(list);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _tr('صور واضحة للإعلان', 'Clear listing photos'),
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(
          widget.requiredPhoto
              ? _tr(
                  'صورة واحدة على الأقل، حتى ثلاث صور. الصورة الأولى هي الغلاف.',
                  'At least one photo, up to three. The first is the cover.',
                )
              : _tr(
                  'الصور اختيارية، حتى ثلاث صور.',
                  'Photos are optional, up to three.',
                ),
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy || widget.photos.length >= 3
                    ? null
                    : () => _pick(false),
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(_tr('المعرض', 'Gallery')),
              ),
            ),
            if (!kIsWeb) ...[
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy || widget.photos.length >= 3
                      ? null
                      : () => _pick(true),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: Text(_tr('الكاميرا', 'Camera')),
                ),
              ),
            ],
          ],
        ),
        if (_busy) const LinearProgressIndicator(),
        if (widget.photos.isNotEmpty) const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - 16) / 3;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(
                widget.photos.length,
                (index) => SizedBox(
                  width: width,
                  child: Column(
                    children: [
                      Stack(
                        children: [
                          ListingPhotoView(
                            photo: widget.photos[index],
                            width: width,
                            height: width,
                          ),
                          if (index == 0)
                            PositionedDirectional(
                              top: 6,
                              end: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.primary,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  _tr('الغلاف', 'Cover'),
                                  style: TextStyle(
                                    color: colors.onPrimary,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      Wrap(
                        alignment: WrapAlignment.center,
                        children: [
                          if (index != 0)
                            IconButton(
                              tooltip: _tr('جعلها الغلاف', 'Make cover'),
                              onPressed: _busy ? null : () => _makeFirst(index),
                              icon: const Icon(Icons.first_page),
                            ),
                          IconButton(
                            tooltip: _tr('إزالة الصورة', 'Remove photo'),
                            onPressed: _busy ? null : () => _remove(index),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        Text(
          _tr(
            'تجنب صور العناوين أو المستندات الخاصة.',
            'Avoid photos of private addresses or documents.',
          ),
          style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
        ),
      ],
    );
  }
}

class ListingPhotoView extends StatelessWidget {
  const ListingPhotoView({
    super.key,
    required this.photo,
    required this.width,
    required this.height,
  });
  final ListingPhoto photo;
  final double width, height;
  @override
  Widget build(BuildContext context) {
    Widget placeholder() => ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.image_not_supported_outlined)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: width,
        height: height,
        child: photo.bytes != null
            ? Image.memory(
                photo.bytes!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => placeholder(),
              )
            : photo.remote
            ? Image.network(
                photo.path,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => placeholder(),
              )
            : placeholder(),
      ),
    );
  }
}

class ListingReviewPhotos extends StatelessWidget {
  const ListingReviewPhotos({super.key, required this.photos});
  final List<ListingPhoto> photos;
  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          ListingPhotoView(
            photo: photos.first,
            width: constraints.maxWidth,
            height: (constraints.maxWidth * .66).clamp(150, 360).toDouble(),
          ),
          if (photos.length > 1) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: photos
                  .skip(1)
                  .map(
                    (photo) =>
                        ListingPhotoView(photo: photo, width: 90, height: 75),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}
