import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'dart:io';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/models/service.dart';
import '../../../../core/constants/iraq_governorates.dart';
import '../../../../core/services/enhanced_auth_service.dart';

class SimpleServiceForm extends StatefulWidget {
  final Function(Service) onSubmit;
  final Service? initialService;

  const SimpleServiceForm({
    Key? key,
    required this.onSubmit,
    this.initialService,
  }) : super(key: key);

  @override
  State<SimpleServiceForm> createState() => _SimpleServiceFormState();
}

class _SimpleServiceFormState extends State<SimpleServiceForm> {
  static const Color _accentColor = Color(0xFFFF7A1A);
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _nameController = TextEditingController();
  final _ageController = TextEditingController();
  final _experienceController = TextEditingController();
  final _contactController = TextEditingController();
  final _salaryController = TextEditingController();

  List<String> _selectedImagePaths = [];
  bool _hasTeam = false;
  bool _hasCar = false;
  bool _salaryByAgreement = false;
  String? _selectedCity;
  String _locationSource = 'home1';
  double? _locationLat;
  double? _locationLng;
  bool _resolvingLocation = false;
  final ImagePicker _picker = ImagePicker();

  bool get _isEditMode => widget.initialService != null;

  @override
  void initState() {
    super.initState();
    final s = widget.initialService;
    if (s == null) return;

    _titleController.text = s.title;
    _descriptionController.text = s.description;
    _nameController.text = s.name;
    _ageController.text = s.age > 0 ? s.age.toString() : '';
    _experienceController.text =
        s.experienceYears > 0 ? s.experienceYears.toString() : '';
    _contactController.text = s.contact;
    _salaryByAgreement = s.salary.trim() == 'حسب الاتفاق';
    _salaryController.text = _salaryByAgreement ? '' : s.salary;

    _selectedImagePaths = List<String>.from(s.images);
    _hasTeam = s.hasTeam;
    _hasCar = s.hasCar;
    _selectedCity = s.city.isNotEmpty ? s.city : null;
    _locationSource = s.locationSource ?? 'home1';
    _locationLat = s.locationLat;
    _locationLng = s.locationLng;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _nameController.dispose();
    _ageController.dispose();
    _experienceController.dispose();
    _contactController.dispose();
    _salaryController.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    try {
      if (_selectedImagePaths.length >= 3) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('الحد الأقصى 3 صور فقط')),
        );
        return;
      }

      final remaining = 3 - _selectedImagePaths.length;
      final List<XFile> images = await _picker.pickMultiImage(
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );

      if (images.isNotEmpty) {
        setState(() {
          _selectedImagePaths.addAll(
            images.take(remaining).map((e) => e.path),
          );
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطأ في تحميل الصور: $e')),
      );
    }
  }

  Future<void> _pickImageFromCamera() async {
    try {
      if (_selectedImagePaths.length >= 3) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('الحد الأقصى 3 صور فقط')),
        );
        return;
      }

      final XFile? image = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );

      if (image != null) {
        setState(() {
          _selectedImagePaths.add(image.path);
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطأ في فتح الكاميرا: $e')),
      );
    }
  }

  void _removeImage(int index) {
    setState(() {
      _selectedImagePaths.removeAt(index);
    });
  }

  Future<void> _resolveSelectedLocation() async {
    final authService = context.read<EnhancedAuthService>();
    final appUser = authService.appUser;

    setState(() {
      _resolvingLocation = true;
    });

    try {
      if (_locationSource == 'home1') {
        _locationLat = appUser?.homeAddress1Lat;
        _locationLng = appUser?.homeAddress1Lng;
      } else if (_locationSource == 'home2') {
        _locationLat = appUser?.homeAddress2Lat;
        _locationLng = appUser?.homeAddress2Lng;
      } else {
        final enabled = await Geolocator.isLocationServiceEnabled();
        if (!enabled) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('يرجى تفعيل خدمة الموقع')),
          );
          return;
        }

        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('إذن الموقع مطلوب')),
          );
          return;
        }

        final position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );
        _locationLat = position.latitude;
        _locationLng = position.longitude;
      }
    } finally {
      if (mounted) {
        setState(() {
          _resolvingLocation = false;
        });
      }
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCity == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('اختر المدينة'), backgroundColor: Colors.red),
      );
      return;
    }

    if (_locationLat == null || _locationLng == null) {
      await _resolveSelectedLocation();
    }

    if (_locationLat == null || _locationLng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('حدد الموقع: المنزل أو العمل أو الموقع الحالي'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final salary =
        _salaryByAgreement ? 'حسب الاتفاق' : _salaryController.text.trim();

    final existing = widget.initialService;
    final service = Service(
      id: existing?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
      ownerId: existing?.ownerId ?? '',
      images: _selectedImagePaths,
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      name: _nameController.text.trim(),
      city: _selectedCity!,
      age: int.tryParse(_ageController.text) ?? 0,
      experienceYears: int.tryParse(_experienceController.text) ?? 0,
      contact: _contactController.text.trim(),
      hasTeam: _hasTeam,
      hasCar: _hasCar,
      salary: salary,
      locationSource: _locationSource,
      locationLat: _locationLat,
      locationLng: _locationLng,
      postedAt: existing?.postedAt ?? DateTime.now(),
      isFavorite: existing?.isFavorite ?? false,
      isLiked: existing?.isLiked ?? false,
      savedBy: existing?.savedBy ?? const [],
      likedBy: existing?.likedBy ?? const [],
      likeCount: existing?.likeCount ?? 0,
      viewCount: existing?.viewCount ?? 0,
      relevanceScore: existing?.relevanceScore ?? 50,
      freshnessScore: existing?.freshnessScore ?? 100,
      qualityScore: existing?.qualityScore ?? 0,
      engagementScore: existing?.engagementScore ?? 0,
      ratingScore: existing?.ratingScore ?? 0,
      discoverScore: existing?.discoverScore ?? 0,
      isBoosted: existing?.isBoosted ?? false,
      boostUntil: existing?.boostUntil,
    );

    widget.onSubmit(service);
    Navigator.of(context).pop();
  }

  InputDecoration _inputDecoration(String label, {Widget? prefixIcon}) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.lightBlue),
      prefixIcon: prefixIcon,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF8ED8FF)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF8ED8FF), width: 1.4),
      ),
    );
  }

  Widget _imageActionButton({
    required String label,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return Expanded(
      child: SizedBox(
        height: 44,
        child: ElevatedButton.icon(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: _accentColor,
            foregroundColor: Colors.white,
            elevation: 4,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: Icon(icon, size: 18),
          label: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            overflow: TextOverflow.visible,
            softWrap: false,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: _accentColor,
        elevation: 0,
        automaticallyImplyLeading: false,
        centerTitle: true,
        title: Text(
          _isEditMode ? 'تعديل الخدمة' : 'إضافة خدمة جديدة',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.arrow_forward, color: Colors.white),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'الصور (اختياري - حتى 3 صور)',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xFFD0D0D0)),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                _imageActionButton(
                                  label: 'الكاميرا',
                                  icon: Icons.camera_alt,
                                  onPressed: _pickImageFromCamera,
                                ),
                                const SizedBox(width: 8),
                                _imageActionButton(
                                  label: 'المعرض',
                                  icon: Icons.photo_library,
                                  onPressed: _pickImages,
                                ),
                              ],
                            ),
                            if (_selectedImagePaths.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              SizedBox(
                                height: 96,
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: _selectedImagePaths.length,
                                  itemBuilder: (context, index) {
                                    return Stack(
                                      children: [
                                        Container(
                                          margin:
                                              const EdgeInsets.only(left: 8),
                                          width: 96,
                                          height: 96,
                                          child: ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            child: Image.file(
                                              File(_selectedImagePaths[index]),
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          top: 2,
                                          right: 2,
                                          child: GestureDetector(
                                            onTap: () => _removeImage(index),
                                            child: Container(
                                              decoration: const BoxDecoration(
                                                color: Colors.white,
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                Icons.cancel,
                                                color: Colors.red,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      TextFormField(
                        controller: _titleController,
                        decoration: _inputDecoration('عنوان الخدمة *'),
                        textDirection: TextDirection.rtl,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'العنوان مطلوب';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),

                      TextFormField(
                        controller: _descriptionController,
                        decoration: _inputDecoration('الوصف *'),
                        maxLines: 3,
                        textDirection: TextDirection.rtl,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'الوصف مطلوب';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),

                      TextFormField(
                        controller: _nameController,
                        decoration: _inputDecoration('الاسم *'),
                        textDirection: TextDirection.rtl,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'الاسم مطلوب';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),

                      DropdownButtonFormField<String>(
                        value: _selectedCity,
                        isExpanded: true,
                        decoration: _inputDecoration('المدينة / المحافظة *'),
                        items: IraqGovernorates.all.map((gov) {
                          return DropdownMenuItem(
                            value: gov.nameEnglish,
                            child: Text(gov.nameArabic),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() {
                            _selectedCity = value;
                          });
                        },
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'المدينة مطلوبة';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),

                      DropdownButtonFormField<String>(
                        value: _locationSource,
                        isExpanded: true,
                        decoration: _inputDecoration('مصدر الموقع *'),
                        items: const [
                          DropdownMenuItem(
                            value: 'home1',
                            child: Text('المنزل'),
                          ),
                          DropdownMenuItem(
                            value: 'home2',
                            child: Text('العمل'),
                          ),
                          DropdownMenuItem(
                            value: 'current',
                            child: Text('الموقع الحالي'),
                          ),
                        ],
                        onChanged: (value) async {
                          if (value == null) return;
                          setState(() {
                            _locationSource = value;
                          });
                          await _resolveSelectedLocation();
                        },
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          if (_resolvingLocation)
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          else
                            Icon(
                              _locationLat != null && _locationLng != null
                                  ? Icons.check_circle_outline
                                  : Icons.location_off_outlined,
                              size: 16,
                              color:
                                  _locationLat != null && _locationLng != null
                                      ? Colors.green
                                      : Colors.orange,
                            ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child:
                                Text('سيتم حفظ الموقع وحساب المسافة في اكتشف'),
                          ),
                          TextButton(
                            onPressed: _resolveSelectedLocation,
                            child: const Text('تحديث'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Age
                      TextFormField(
                        controller: _ageController,
                        decoration: _inputDecoration('العمر *'),
                        keyboardType: TextInputType.number,
                        textDirection: TextDirection.rtl,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'العمر مطلوب';
                          }
                          if (int.tryParse(value) == null) {
                            return 'أدخل رقمًا صحيحًا';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),

                      TextFormField(
                        controller: _experienceController,
                        decoration: _inputDecoration('الخبرة (بالسنوات) *'),
                        keyboardType: TextInputType.number,
                        textDirection: TextDirection.rtl,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'الخبرة مطلوبة';
                          }
                          if (int.tryParse(value) == null) {
                            return 'أدخل رقمًا صحيحًا';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),

                      TextFormField(
                        controller: _contactController,
                        decoration: _inputDecoration(
                          'رقم الاتصال *',
                          prefixIcon: const Icon(Icons.phone),
                        ),
                        keyboardType: TextInputType.phone,
                        textDirection: TextDirection.ltr,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'رقم الاتصال مطلوب';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),

                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _salaryController,
                              decoration: _inputDecoration('الراتب المتوقع')
                                  .copyWith(suffixText: 'IQD'),
                              keyboardType: TextInputType.number,
                              enabled: !_salaryByAgreement,
                              textDirection: TextDirection.ltr,
                            ),
                          ),
                        ],
                      ),
                      CheckboxListTile(
                        title: const Text('حسب الاتفاق'),
                        value: _salaryByAgreement,
                        onChanged: (value) {
                          setState(() {
                            _salaryByAgreement = value ?? false;
                            if (_salaryByAgreement) {
                              _salaryController.clear();
                            }
                          });
                        },
                        contentPadding: EdgeInsets.zero,
                      ),
                      const SizedBox(height: 12),

                      CheckboxListTile(
                        title: const Text('لديه فريق عمل'),
                        value: _hasTeam,
                        onChanged: (value) {
                          setState(() {
                            _hasTeam = value ?? false;
                          });
                        },
                        contentPadding: EdgeInsets.zero,
                      ),

                      CheckboxListTile(
                        title: const Text('لديه سيارة'),
                        value: _hasCar,
                        onChanged: (value) {
                          setState(() {
                            _hasCar = value ?? false;
                          });
                        },
                        contentPadding: EdgeInsets.zero,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accentColor,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      _isEditMode ? 'حفظ التعديلات' : 'نشر الخدمة',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
