import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/models/admin_ad.dart';
import '../../../../core/theme/app_text_styles.dart';

String _adText(BuildContext context, String ar, String en) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

class AdminAdManagerPage extends StatelessWidget {
  const AdminAdManagerPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_adText(context, 'إدارة الإعلانات', 'Manage ads')),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: _adText(context, 'إعلان جديد', 'New ad'),
            onPressed: () => _openForm(context, null),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('admin_ads')
            .orderBy('order')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text(_adText(context, 'تعذر تحميل الإعلانات', 'Could not load ads')));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.campaign_outlined,
                      size: 64, color: Colors.grey),
                  const SizedBox(height: 12),
                  Text(_adText(context, 'لا توجد إعلانات بعد', 'No ads yet'),
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: Colors.grey)),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () => _openForm(context, null),
                    icon: const Icon(Icons.add),
                    label: Text(_adText(context, 'إنشاء أول إعلان', 'Create first ad')),
                  ),
                ],
              ),
            );
          }
          final ads =
              snapshot.data!.docs.map((d) => AdminAd.fromFirestore(d)).toList();
          return ReorderableListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: ads.length,
            onReorder: (oldIndex, newIndex) =>
                _reorder(ads, oldIndex, newIndex),
            itemBuilder: (context, i) {
              final ad = ads[i];
              return Card(
                key: ValueKey(ad.id),
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: ad.imageUrl.isNotEmpty
                        ? Image.network(ad.imageUrl,
                            width: 60, height: 60, fit: BoxFit.cover)
                        : Container(
                            width: 60,
                            height: 60,
                            color: Colors.grey[200],
                            child: const Icon(Icons.image_outlined),
                          ),
                  ),
                  title: Text(ad.title,
                      style: AppTextStyles.bodyLarge
                          .copyWith(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    ad.active ? _adText(context, 'نشط ✓', 'Active ✓') : _adText(context, 'غير نشط', 'Inactive'),
                    style: AppTextStyles.bodySmall.copyWith(
                      color: ad.active ? Colors.green : Colors.red,
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _openForm(context, ad),
                      ),
                      IconButton(
                        icon:
                            const Icon(Icons.delete_outline, color: Colors.red),
                        onPressed: () => _confirmDelete(context, ad),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _reorder(List<AdminAd> ads, int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex--;
    final batch = FirebaseFirestore.instance.batch();
    final reordered = List<AdminAd>.from(ads);
    final item = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, item);
    for (int i = 0; i < reordered.length; i++) {
      batch.update(
        FirebaseFirestore.instance.collection('admin_ads').doc(reordered[i].id),
        {'order': i},
      );
    }
    batch.commit();
  }

  void _openForm(BuildContext context, AdminAd? existing) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _AdminAdFormPage(existing: existing),
      ),
    );
  }

  void _confirmDelete(BuildContext context, AdminAd ad) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(_adText(context, 'حذف الإعلان؟', 'Delete ad?')),
        content: Text(_adText(context, 'هل تريد حذف الإعلان «${ad.title}»؟', 'Delete the ad “${ad.title}”?')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_adText(context, 'إلغاء', 'Cancel')),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await FirebaseFirestore.instance
                  .collection('admin_ads')
                  .doc(ad.id)
                  .delete();
              // Delete image from storage if exists
              if (ad.imageUrl.isNotEmpty) {
                try {
                  await FirebaseStorage.instance
                      .refFromURL(ad.imageUrl)
                      .delete();
                } catch (_) {}
              }
            },
            child: Text(_adText(context, 'حذف', 'Delete'), style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

class _AdminAdFormPage extends StatefulWidget {
  final AdminAd? existing;
  const _AdminAdFormPage({this.existing});

  @override
  State<_AdminAdFormPage> createState() => _AdminAdFormPageState();
}

class _AdminAdFormPageState extends State<_AdminAdFormPage> {
  static const int _targetImageBytes = 100 * 1024;
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _subtitleCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _detailCtrl = TextEditingController();
  String _chatUserId = '';
  String _chatUserName = '';
  String _chatUserAvatar = '';
  bool _active = true;
  bool _saving = false;
  Uint8List? _newImageBytes;
  String? _existingImageUrl;

  @override
  void initState() {
    super.initState();
    final ad = widget.existing;
    if (ad != null) {
      _titleCtrl.text = ad.title;
      _subtitleCtrl.text = ad.subtitle;
      _phoneCtrl.text = ad.contactPhone;
      _detailCtrl.text = ad.detailText;
      _chatUserId = ad.chatUserId;
      _chatUserName = ad.chatUserName;
      _chatUserAvatar = ad.chatUserAvatar;
      _active = ad.active;
      _existingImageUrl = ad.imageUrl;
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _subtitleCtrl.dispose();
    _phoneCtrl.dispose();
    _detailCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final xfile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 600,
      imageQuality: 85,
    );
    if (xfile != null) {
      final originalBytes = await xfile.readAsBytes();
      final bytes = await _compressToTargetSize(originalBytes);
      if (bytes.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_adText(context, 'تعذرت قراءة الصورة', 'Could not read the image'))),
          );
        }
        return;
      }
      setState(() => _newImageBytes = bytes);

      if (mounted) {
        final kb = (bytes.lengthInBytes / 1024).toStringAsFixed(0);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_adText(context, 'حجم الصورة بعد الضغط: ${kb} كيلوبايت', 'Compressed image: ${kb} KB'))),
        );
      }
    }
  }

  Future<Uint8List> _compressToTargetSize(Uint8List inputBytes) async {
    if (inputBytes.lengthInBytes <= _targetImageBytes) {
      return inputBytes;
    }

    Uint8List current = inputBytes;
    int quality = 85;

    // First pass: lower JPEG quality step-by-step.
    while (quality >= 35 && current.lengthInBytes > _targetImageBytes) {
      final compressed = await FlutterImageCompress.compressWithList(
        current,
        quality: quality,
        format: CompressFormat.jpeg,
      );
      if (compressed.isEmpty) break;
      current = Uint8List.fromList(compressed);
      quality -= 10;
    }

    // Second pass: if still large, resize and compress further.
    if (current.lengthInBytes > _targetImageBytes) {
      final resized = await FlutterImageCompress.compressWithList(
        inputBytes,
        minWidth: 900,
        minHeight: 450,
        quality: 60,
        format: CompressFormat.jpeg,
      );
      if (resized.isNotEmpty) {
        current = Uint8List.fromList(resized);
      }
    }

    return current;
  }

  Future<String?> _uploadImage(Uint8List bytes) async {
    final ref = FirebaseStorage.instance.ref().child(
        'admin_ads/${DateTime.now().millisecondsSinceEpoch}.jpg');
    await ref.putData(
      bytes,
      SettableMetadata(contentType: 'image/jpeg'),
    );
    return await ref.getDownloadURL();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_chatUserId.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_adText(context, 'اختر مستلم المحادثة', 'Choose a chat recipient'))),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      String imageUrl = _existingImageUrl ?? '';
      if (_newImageBytes != null) {
        final uploadedUrl = await _uploadImage(_newImageBytes!) ?? '';
        if (uploadedUrl.isEmpty) {
          throw Exception(_adText(context, 'تعذر رفع الصورة', 'Image upload failed'));
        }

        // Keep the previous image until a separately reviewed cleanup;
        // a failed Firestore save must not remove the currently published image.
        imageUrl = uploadedUrl;
      }

      final col = FirebaseFirestore.instance.collection('admin_ads');
      final isNew = widget.existing == null;

      // Get next order index
      int order = 0;
      if (isNew) {
        final snap =
            await col.orderBy('order', descending: true).limit(1).get();
        if (snap.docs.isNotEmpty) {
          order = ((snap.docs.first.data()['order'] as int?) ?? 0) + 1;
        }
      } else {
        order = widget.existing!.order;
      }

      final adData = {
        'imageUrl': imageUrl,
        'title': _titleCtrl.text.trim(),
        'subtitle': _subtitleCtrl.text.trim(),
        'contactPhone': _phoneCtrl.text.trim(),
        'chatUserId': _chatUserId,
        'chatUserName': _chatUserName,
        'chatUserAvatar': _chatUserAvatar,
        'detailText': _detailCtrl.text.trim(),
        'active': _active,
        'order': order,
        'createdAt': isNew
            ? Timestamp.now()
            : Timestamp.fromDate(widget.existing!.createdAt),
      };

      if (isNew) {
        await col.add(adData);
      } else {
        await col.doc(widget.existing!.id).update(adData);
      }

      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => _saving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_adText(context, 'تعذر الحفظ. تحقق من الاتصال والصلاحيات.', 'Could not save. Check the connection and permissions.'))),
        );
      }
    }
  }

  Future<void> _pickChatUser() async {
    final selected = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _UserPickerSheet(),
    );

    if (selected == null) return;
    setState(() {
      _chatUserId = selected['id'] ?? '';
      _chatUserName = selected['name'] ?? '';
      _chatUserAvatar = selected['avatar'] ?? '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.existing == null;
    return Scaffold(
      appBar: AppBar(
        title: Text(isNew ? _adText(context, 'إعلان جديد', 'New ad') : _adText(context, 'تعديل الإعلان', 'Edit ad')),
        actions: [
          if (_saving)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            TextButton(
              onPressed: _save,
              child: Text(_adText(context, 'حفظ', 'Save'),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Image Picker
            GestureDetector(
              onTap: _pickImage,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: _newImageBytes != null
                    ? Image.memory(_newImageBytes!,
                        height: 160, width: double.infinity, fit: BoxFit.cover)
                    : (_existingImageUrl != null &&
                            _existingImageUrl!.isNotEmpty)
                        ? Image.network(_existingImageUrl!,
                            height: 160,
                            width: double.infinity,
                            fit: BoxFit.cover)
                        : Container(
                            height: 160,
                            color: Colors.grey[200],
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.add_photo_alternate_outlined,
                                    size: 48, color: Colors.grey),
                                const SizedBox(height: 8),
                                Text(_adText(context, 'اختر صورة الإعلان', 'Choose ad image'),
                                    style: const TextStyle(color: Colors.grey)),
                              ],
                            ),
                          ),
              ),
            ),
            const SizedBox(height: 16),

            TextFormField(
              controller: _titleCtrl,
              decoration: InputDecoration(
                labelText: _adText(context, 'العنوان *', 'Title *'),
                border: const OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? _adText(context, 'هذا الحقل مطلوب', 'Required field') : null,
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _subtitleCtrl,
              decoration: InputDecoration(
                labelText: _adText(context, 'وصف مختصر', 'Subtitle'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: _adText(context, 'الهاتف', 'Phone'),
                hintText: '+964...',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.phone),
              ),
            ),
            const SizedBox(height: 12),

            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundImage: _chatUserAvatar.isNotEmpty
                    ? NetworkImage(_chatUserAvatar)
                    : null,
                child: _chatUserAvatar.isEmpty
                    ? const Icon(Icons.person_outline)
                    : null,
              ),
              title: Text(
                _chatUserId.isEmpty
                    ? _adText(context, 'لم يُحدد مستلم المحادثة', 'No chat recipient selected')
                    : _adText(context, 'راسل: $_chatUserName', 'Message: $_chatUserName'),
                style: AppTextStyles.bodyLarge,
              ),
              subtitle: Text(
                _chatUserId.isEmpty ? _adText(context, 'اختر المستخدم', 'Choose a user') : _chatUserId,
                style: AppTextStyles.bodySmall,
              ),
              trailing: OutlinedButton.icon(
                onPressed: _pickChatUser,
                icon: const Icon(Icons.person_search_outlined, size: 18),
                label: Text(_adText(context, 'اختيار المستخدم', 'Choose user')),
              ),
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _detailCtrl,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: _adText(context, 'التفاصيل', 'Details'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),

            SwitchListTile(
              title: Text(_adText(context, 'نشط', 'Active')),
              subtitle: Text(_adText(context, 'عرض الإعلان في اكتشف', 'Display ad in Discover')),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
          ],
        ),
      ),
    );
  }
}

class _UserPickerSheet extends StatefulWidget {
  const _UserPickerSheet();

  @override
  State<_UserPickerSheet> createState() => _UserPickerSheetState();
}

class _UserPickerSheetState extends State<_UserPickerSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _search = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) =>
                    setState(() => _search = v.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: _adText(context, 'ابحث بالاسم أو المعرّف', 'Search by name or ID'),
                  prefixIcon: const Icon(Icons.search),
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('users')
                    .limit(200)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(child: Text(_adText(context, 'تعذر تحميل المستخدمين', 'Could not load users')));
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final docs = snapshot.data!.docs.where((doc) {
                    if (_search.isEmpty) return true;
                    final data = doc.data();
                    final uid =
                        (data['userId'] ?? doc.id).toString().toLowerCase();
                    final name = (data['name'] ?? '').toString().toLowerCase();
                    return uid.contains(_search) || name.contains(_search);
                  }).toList();

                  if (docs.isEmpty) {
                    return Center(child: Text(_adText(context, 'لم يتم العثور على مستخدمين', 'No matching users')));
                  }

                  return ListView.separated(
                    itemCount: docs.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final doc = docs[index];
                      final data = doc.data();
                      final userId = (data['userId'] ?? doc.id).toString();
                      final name = (data['name'] ?? _adText(context, 'مستخدم', 'User')).toString();
                      final avatar = (data['profileImageUrl'] ?? '').toString();

                      return ListTile(
                        leading: CircleAvatar(
                          backgroundImage:
                              avatar.isNotEmpty ? NetworkImage(avatar) : null,
                          child: avatar.isEmpty
                              ? const Icon(Icons.person_outline)
                              : null,
                        ),
                        title: Text(name),
                        subtitle: Text(userId),
                        onTap: () {
                          Navigator.pop(context, {
                            'id': userId,
                            'name': name,
                            'avatar': avatar,
                          });
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
