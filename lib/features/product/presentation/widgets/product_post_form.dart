import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:typed_data';

import '../../../../core/services/image_compression_service.dart';

class ProductPostForm extends StatefulWidget {
  const ProductPostForm({Key? key}) : super(key: key);

  @override
  State<ProductPostForm> createState() => _ProductPostFormState();
}

class _ProductPostFormState extends State<ProductPostForm> {
    Future<List<String>> _uploadImages() async {
      List<String> downloadUrls = [];
      for (final img in _images) {
        final fileName = DateTime.now().millisecondsSinceEpoch.toString() + '_' + img.name;
        final ref = FirebaseStorage.instance.ref().child('product_images/$fileName');
        final prepared = await ImageCompressionService.prepareForUpload(
          img.path,
          tempTag: 'product_form',
        );
        await ref.putData(
          prepared.bytes,
          SettableMetadata(contentType: prepared.contentType),
        );
        final url = await ref.getDownloadURL();
        downloadUrls.add(url);
      }
      return downloadUrls;
    }

    Future<void> _submit() async {
      if (!(_formKey.currentState?.validate() ?? false)) return;
      if (_images.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('يرجى إضافة صورة واحدة على الأقل')));
        return;
      }
      try {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => const Center(child: CircularProgressIndicator()),
        );
        final imageUrls = await _uploadImages();
        await FirebaseFirestore.instance.collection('products').add({
          'title': _titleController.text.trim(),
          'description': _descController.text.trim(),
          'category': _category,
          'province': _province, // المحافظة
          'city': _cityName, // المدينة
          'locationSource': _locationSource,
          'condition': _condition,
          'delivery': _delivery,
          'currency': _currency,
          'price': _free ? 0 : int.tryParse(_priceController.text.trim()) ?? 0,
          'free': _free,
          'imageUrls': imageUrls,
          'createdAt': FieldValue.serverTimestamp(),
        });
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نشر المنتج بنجاح!')));
        _formKey.currentState?.reset();
        setState(() {
          _images.clear();
          _category = null;
          _province = null;
          _cityName = null;
          _locationSource = null;
          _condition = null;
          _currency = 'USD';
          _delivery = false;
          _free = false;
        });
      } catch (e) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('حدث خطأ: $e')));
      }
    }
  final _formKey = GlobalKey<FormState>();
  final List<XFile> _images = [];
  final picker = ImagePicker();
  String? _category;
  String? _province; // المحافظة
  String? _cityName; // المدينة
  String? _locationSource;
  String? _condition;
  String _currency = 'USD';
  bool _delivery = false;
  bool _free = false;

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();

  Future<void> _pickImages() async {
    if (_images.length >= 5) return;
    final picked = await picker.pickMultiImage(imageQuality: 80);
    if (picked != null && picked.isNotEmpty) {
      setState(() {
        _images.addAll(picked.take(5 - _images.length));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height,
      color: Colors.white,
      child: Column(
        children: [
          // AppBar-ähnlicher Header
          AppBar(
            backgroundColor: Colors.green,
            elevation: 0,
            automaticallyImplyLeading: false,
            title: const Text(
              'إضافة منتج جديد',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            centerTitle: true,
            actions: [
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          // Formular-Inhalt
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Bilderbereich
                    const Text(
                      'الصور (اختياري - حتى 5 صور)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          if (_images.isNotEmpty)
                            SizedBox(
                              height: 100,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                itemCount: _images.length,
                                itemBuilder: (context, index) {
                                  final img = _images[index];
                                  return Stack(
                                    children: [
                                      Container(
                                        margin: const EdgeInsets.only(right: 8),
                                        width: 100,
                                        height: 100,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(8),
                                          child: FutureBuilder<Uint8List>(
                                            future: img.readAsBytes(),
                                            builder: (context, snapshot) {
                                              if (snapshot.hasData) {
                                                return Image.memory(
                                                  snapshot.data!,
                                                  fit: BoxFit.cover,
                                                );
                                              }
                                              return const ColoredBox(
                                                color: Colors.white,
                                                child: Icon(
                                                  Icons.image_outlined,
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        top: 0,
                                        right: 4,
                                        child: IconButton(
                                          icon: const Icon(Icons.cancel, color: Colors.red),
                                          onPressed: () => setState(() => _images.removeAt(index)),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                          const SizedBox(height: 8),
                          ElevatedButton.icon(
                            icon: const Icon(Icons.add_photo_alternate),
                            label: const Text('إضافة صورة'),
                            onPressed: _pickImages,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Kategorie
                    DropdownButtonFormField<String>(
                      decoration: InputDecoration(
                        labelText: 'الفئة *',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      value: _category,
                      items: const [
                        DropdownMenuItem(value: 'إلكترونيات', child: Text('إلكترونيات')),
                        DropdownMenuItem(value: 'ملابس', child: Text('ملابس')),
                        DropdownMenuItem(value: 'أثاث', child: Text('أثاث')),
                        DropdownMenuItem(value: 'سيارات', child: Text('سيارات')),
                        DropdownMenuItem(value: 'أخرى', child: Text('أخرى')),
                      ],
                      onChanged: (v) => setState(() => _category = v),
                      validator: (v) => v == null ? 'اختر الفئة' : null,
                    ),
                    const SizedBox(height: 12),
                    // Titel
                    TextFormField(
                      controller: _titleController,
                      decoration: InputDecoration(
                        labelText: 'عنوان المنتج *',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      textDirection: TextDirection.rtl,
                      validator: (v) => v == null || v.isEmpty ? 'أدخل عنوان المنتج' : null,
                    ),
                    const SizedBox(height: 12),
                    // Beschreibung
                    TextFormField(
                      controller: _descController,
                      decoration: InputDecoration(
                        labelText: 'الوصف *',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      textDirection: TextDirection.rtl,
                      maxLines: 3,
                      validator: (v) => v == null || v.isEmpty ? 'أدخل وصف المنتج' : null,
                    ),
                    const SizedBox(height: 12),
                    // المحافظة (Provinz)
                    DropdownButtonFormField<String>(
                      decoration: InputDecoration(
                        labelText: 'المحافظة *',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      value: _province,
                      items: const [
                        DropdownMenuItem(value: 'بغداد', child: Text('بغداد')),
                        DropdownMenuItem(value: 'أربيل', child: Text('أربيل')),
                        DropdownMenuItem(value: 'البصرة', child: Text('البصرة')),
                        DropdownMenuItem(value: 'نينوى', child: Text('نينوى')),
                        DropdownMenuItem(value: 'أخرى', child: Text('أخرى')),
                      ],
                      onChanged: (v) => setState(() => _province = v),
                      validator: (v) => v == null ? 'اختر المحافظة' : null,
                    ),
                    const SizedBox(height: 12),
                    // المدينة (optional)
                    TextFormField(
                      decoration: InputDecoration(
                        labelText: 'المدينة',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      textDirection: TextDirection.rtl,
                      onChanged: (v) => _cityName = v,
                    ),
                    const SizedBox(height: 12),
                    // Location Source
                    DropdownButtonFormField<String>(
                      decoration: InputDecoration(
                        labelText: 'مصدر الموقع',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      value: _locationSource,
                      items: const [
                        DropdownMenuItem(value: 'المنزل', child: Text('المنزل')),
                        DropdownMenuItem(value: 'المحل', child: Text('المحل')),
                      ],
                      onChanged: (v) => setState(() => _locationSource = v),
                    ),
                    const SizedBox(height: 12),
                    // Zustand
                    DropdownButtonFormField<String>(
                      decoration: InputDecoration(
                        labelText: 'الحالة',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      value: _condition,
                      items: const [
                        DropdownMenuItem(value: 'جديد', child: Text('جديد')),
                        DropdownMenuItem(value: 'مستعمل', child: Text('مستعمل')),
                      ],
                      onChanged: (v) => setState(() => _condition = v),
                    ),
                    const SizedBox(height: 12),
                    // Lieferung
                    SwitchListTile(
                      title: const Text('يوجد توصيل؟'),
                      value: _delivery,
                      onChanged: (v) => setState(() => _delivery = v),
                      contentPadding: EdgeInsets.zero,
                    ),
                    const SizedBox(height: 12),
                    // Währung
                    DropdownButtonFormField<String>(
                      decoration: InputDecoration(
                        labelText: 'العملة',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      value: _currency,
                      items: const [
                        DropdownMenuItem(value: 'USD', child: Text('دولار ($)')),
                        DropdownMenuItem(value: 'IQD', child: Text('دينار عراقي (ع.د)')),
                      ],
                      onChanged: (v) => setState(() => _currency = v ?? 'USD'),
                    ),
                    const SizedBox(height: 12),
                    // Preis
                    TextFormField(
                      controller: _priceController,
                      decoration: InputDecoration(
                        labelText: _currency == 'USD' ? 'السعر (دولار)' : 'السعر (دينار عراقي)',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      keyboardType: TextInputType.number,
                      textDirection: TextDirection.rtl,
                      enabled: !_free,
                      validator: (v) {
                        if (!_free && (v == null || v.isEmpty)) return 'أدخل السعر';
                        return null;
                      },
                    ),
                    CheckboxListTile(
                      title: const Text('مجانا'),
                      value: _free,
                      onChanged: (v) => setState(() => _free = v ?? false),
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Submit Button
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: const Text(
                    'نشر المنتج',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

showModalBottomSheet(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (_) => ProductPostForm(),
);
