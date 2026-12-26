import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'dart:io';

import '../../../../core/providers/firebase_provider.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/services/whatsapp_contact_store.dart';
import '../../../../core/utils/whatsapp_number.dart';
import '../../../../core/widgets/whatsapp_contact_dialog.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../l10n/app_localizations.dart';

class EditProfilePage extends StatefulWidget {
  final bool openWhatsApp, openAvatar;
  const EditProfilePage({Key? key, this.openWhatsApp = false, this.openAvatar = false}) : super(key: key);

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  bool _hasWhatsApp = false;
  bool _showPhoneNumber = false;
  SavedWhatsAppContact? _whatsapp;
  bool _whatsappBusy = false;
  bool get _ar => Localizations.localeOf(context).languageCode == 'ar';
  String _tr(String ar, String en) => _ar ? ar : en;

  Future<void> _loadWhatsAppContact() async {
    final auth = context.read<EnhancedAuthService>();
    final uid = auth.user?.uid;
    if (uid == null || auth.isGuest) return;
    try {
      final result = await WhatsAppContactStore(uid).load();
      if (mounted && context.read<EnhancedAuthService>().user?.uid == uid) {
        setState(() => _whatsapp = result);
      }
    } catch (_) {}
  }

  Future<void> _editWhatsAppContact() async {
    if (_whatsappBusy) return;
    final auth = context.read<EnhancedAuthService>();
    final uid = auth.user?.uid;
    if (uid == null || auth.isGuest) return;
    setState(() => _whatsappBusy = true);
    try {
      final old = auth.appUser?.hasWhatsApp == true
          ? WhatsAppNumber.parse(auth.appUser?.phoneNumber ?? '') : null;
      final choice = await showWhatsAppContactDialog(context,
        initial: _whatsapp?.number ?? old,
        localOnly: _whatsapp?.localOnly ?? false,
        legacySuggestion: _whatsapp == null && old != null);
      if (choice == null || !mounted || context.read<EnhancedAuthService>().user?.uid != uid) return;
      final saved = await WhatsAppContactStore(uid).save(choice.number);
      if (!mounted || context.read<EnhancedAuthService>().user?.uid != uid) return;
      setState(() => _whatsapp = saved);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(saved.localOnly
        ? _tr('تم الحفظ على هذا الجهاز فقط؛ المزامنة غير متاحة حالياً.', 'Saved on this device only; sync is unavailable.')
        : _tr('تم حفظ رقم واتساب الخاص بحسابك.', 'Private WhatsApp number saved.'))));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        _tr('تعذر حفظ الرقم.', 'Could not save number.'))));
    } finally {
      if (mounted) setState(() => _whatsappBusy = false);
    }
  }

  Future<void> _removeWhatsAppContact() async {
    final uid = context.read<EnhancedAuthService>().user?.uid;
    if (_whatsappBusy || uid == null) return;
    final approved = await showDialog<bool>(context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_tr('حذف رقم واتساب؟', 'Remove WhatsApp contact?')),
        content: Text(_tr('لن يُحذف أي رقم سبق أن شاركته في المحادثات.', 'Previously shared messages will not be deleted.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_tr('إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_tr('حذف', 'Remove'))),
        ],
      ));
    if (approved != true || !mounted || context.read<EnhancedAuthService>().user?.uid != uid) return;
    setState(() => _whatsappBusy = true);
    try {
      final removed = await WhatsAppContactStore(uid).remove();
      if (!mounted) return;
      setState(() => _whatsapp = null);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(removed
        ? _tr('تم حذف الرقم من الحساب.', 'Contact removed from account.')
        : _tr('تم حذفه على هذا الجهاز، وتعذر تأكيد الحذف من الحساب.', 'Removed locally; account removal could not be confirmed.'))));
    } finally { if (mounted) setState(() => _whatsappBusy = false); }
  }

  Widget _whatsappTile() {
    final value = _whatsapp;
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        key: const Key('profile-whatsapp-contact'),
        leading: const Icon(Icons.chat_outlined, color: Color(0xFF168B4E)),
        title: Text(_tr('رقم واتساب الخاص بي', 'My private WhatsApp number')),
        subtitle: Text(value == null
          ? _tr('اختياري • للمشاركة في المحادثات فقط', 'Optional • for sharing in chats only')
          : '${value.number.e164}${value.localOnly ? _tr(' • هذا الجهاز فقط', ' • this device only') : ''}'),
        onTap: _whatsappBusy ? null : _editWhatsAppContact,
        trailing: value == null ? const Icon(Icons.edit_outlined) :
          IconButton(onPressed: _whatsappBusy ? null : _removeWhatsAppContact,
            tooltip: _tr('حذف الرقم', 'Remove contact'), icon: const Icon(Icons.delete_outline)),
      ),
    );
  }

  static const List<String> _profileAssetImages = [
    'assets/ProfilBild/foto1.png',
    'assets/ProfilBild/foto2.png',
    'assets/ProfilBild/foto3.png',
    'assets/ProfilBild/foto4.png',
    'assets/ProfilBild/foto5.png',
    'assets/ProfilBild/foto6.png',
    'assets/ProfilBild/foto7.png',
    'assets/ProfilBild/foto8.png',
  ];

  void _showProfileImagePicker() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Profilbild auswählen'),
          content: SizedBox(
            width: 300,
            height: 300,
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemCount: _profileAssetImages.length,
              itemBuilder: (context, index) {
                final imagePath = _profileAssetImages[index];
                final isSelected = _selectedImagePath == imagePath;
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedImagePath = imagePath;
                    });
                    Navigator.of(context).pop();
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color:
                            isSelected ? AppColors.primary : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: CircleAvatar(
                      radius: 30,
                      backgroundColor: Colors.grey.shade200,
                      child: ClipOval(
                        child: Image.asset(
                          imagePath,
                          width: 60,
                          height: 60,
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _dateOfBirthController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  String? _selectedGender;
  final List<String> _genders = ['Male', 'Female', 'Other'];
  String? _selectedImagePath;
  String? _currentPhotoUrl;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadCurrentProfile();
      if (mounted && widget.openAvatar) _showProfileImagePicker();
      _loadWhatsAppContact().then((_) {
        if (mounted && widget.openWhatsApp) _editWhatsAppContact();
      });
    });
  }

  Future<void> _loadCurrentProfile() async {
    final firebaseUser = context.read<FirebaseProvider>().user;
    final appUser = context.read<EnhancedAuthService>().appUser;

    final fullName = firebaseUser?.displayName ?? appUser?.name ?? '';
    final nameParts = fullName.trim().split(RegExp(r'\s+'));
    final firstName = nameParts.isNotEmpty ? nameParts.first : '';
    final lastName = nameParts.length > 1 ? nameParts.sublist(1).join(' ') : '';

    if (!mounted) return;
    setState(() {
      _firstNameController.text = firstName;
      _lastNameController.text = lastName;
      _emailController.text = firebaseUser?.email ?? appUser?.email ?? '';
      _phoneController.text =
          firebaseUser?.phoneNumber ?? appUser?.phoneNumber ?? '';
      _currentPhotoUrl = firebaseUser?.photoURL ?? appUser?.profileImageUrl;
      _hasWhatsApp = appUser?.hasWhatsApp ?? false;
      _showPhoneNumber = appUser?.showPhoneNumber ?? false;
    });
  }

  Future<void> _pickProfileImage() async {
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;
      setState(() {
        _selectedImagePath = file.path;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to pick image: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: CustomAppBar(
        title: l10n.editProfile,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Profile Picture Section
              Center(
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: _showProfileImagePicker,
                      child: CircleAvatar(
                        radius: 50,
                        backgroundColor: AppColors.primary.withOpacity(0.1),
                        child: ClipOval(
                          child: _buildProfileAvatar(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _showProfileImagePicker,
                      child: Text(
                        l10n.changePhoto,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // Personal Information
              Text(
                l10n.personalInformation,
                style: AppTextStyles.titleMedium.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),

              // First Name
              CustomTextField(
                controller: _firstNameController,
                label: l10n.firstName,
                isRequired: false,
              ),
              const SizedBox(height: 16),

              // Last Name
              CustomTextField(
                controller: _lastNameController,
                label: l10n.lastName,
                isRequired: false,
              ),
              const SizedBox(height: 16),

              // Email
              CustomTextField(
                controller: _emailController,
                label: l10n.email,
                isRequired: false,
                keyboardType: TextInputType.emailAddress,
                validator: (value) {
                  if (value != null &&
                      value.trim().isNotEmpty &&
                      !RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
                          .hasMatch(value.trim())) {
                    return l10n.invalidEmail;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Phone Number
              CustomTextField(
                controller: _phoneController,
                label: l10n.phoneNumber,
                isRequired: false,
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 12),
              _whatsappTile(),
              const SizedBox(height: 8),
              Row(
                children: [
                  Checkbox(
                    value: _showPhoneNumber,
                    onChanged: (val) {
                      setState(() {
                        _showPhoneNumber = val ?? false;
                      });
                    },
                  ),
                  Text(l10n.phoneVisibleLabel),
                ],
              ),
              const SizedBox(height: 16),

              // Date of Birth
              CustomTextField(
                controller: _dateOfBirthController,
                label: l10n.dateOfBirth,
                isRequired: false,
                readOnly: true,
                suffixIcon: const Icon(Icons.calendar_today),
                onTap: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: DateTime(1990),
                    firstDate: DateTime(1900),
                    lastDate: DateTime.now(),
                  );
                  if (date != null) {
                    _dateOfBirthController.text =
                        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
                  }
                },
              ),
              const SizedBox(height: 16),

              // Gender
              Text(
                l10n.gender,
                style: AppTextStyles.labelMedium.copyWith(
                  color: Theme.of(context).textTheme.labelMedium?.color,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  border: Border.all(color: Theme.of(context).dividerColor),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedGender,
                    isExpanded: true,
                    hint: Text(
                      Localizations.localeOf(context).languageCode == 'ar'
                          ? 'اختياري'
                          : 'Optional',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: Theme.of(context).hintColor,
                      ),
                    ),
                    items: _genders.map((String gender) {
                      return DropdownMenuItem<String>(
                        value: gender,
                        child: Text(
                          gender,
                          style: AppTextStyles.bodyMedium,
                        ),
                      );
                    }).toList(),
                    onChanged: (String? newValue) {
                      setState(() {
                        _selectedGender = newValue;
                      });
                    },
                  ),
                ),
              ),

              const SizedBox(height: 32),

              // Save Button
              CustomButton(
                text: l10n.saveChanges,
                onPressed: _saveProfile,
                width: double.infinity,
              ),

              const SizedBox(height: 16),

              // Cancel Button
              CustomButton(
                text: l10n.cancel,
                onPressed: () => Navigator.pop(context),
                type: ButtonType.outline,
                width: double.infinity,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _dateOfBirthController.dispose();
    super.dispose();
  }

  void _saveProfile() {
    if (!_formKey.currentState!.validate()) return;
    _saveProfileAsync();
  }

  Future<void> _saveProfileAsync() async {
    final l10n = AppLocalizations.of(context)!;
    final firebaseProvider = context.read<FirebaseProvider>();
    final authService = context.read<EnhancedAuthService>();

    try {
      final firebaseUser = firebaseProvider.user;
      final fullName =
          '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}'
              .trim();

      if (firebaseUser != null) {
        await firebaseUser
            .updateDisplayName(fullName.isEmpty ? null : fullName);
        if (_selectedImagePath != null && _selectedImagePath!.isNotEmpty) {
          await firebaseUser.updatePhotoURL(_selectedImagePath);
        }
        await firebaseUser.reload();
      }

      final currentAppUser = authService.appUser;
      if (currentAppUser != null) {
        final updated = currentAppUser.copyWith(
          name: fullName.isEmpty ? currentAppUser.name : fullName,
          email: _emailController.text.trim().isEmpty
              ? currentAppUser.email
              : _emailController.text.trim(),
          phoneNumber: _phoneController.text.trim().isEmpty
              ? currentAppUser.phoneNumber
              : _phoneController.text.trim(),
          profileImageUrl: _selectedImagePath ?? _currentPhotoUrl,
          updatedAt: DateTime.now(),
          hasWhatsApp: _hasWhatsApp,
          showPhoneNumber: _showPhoneNumber,
        );
        await authService.updateUserProfile(updated);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.profileUpdated),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update profile: $e')),
      );
    }
  }

  Widget _buildProfileAvatar() {
    if (_selectedImagePath != null && _selectedImagePath!.isNotEmpty) {
      if (_selectedImagePath!.startsWith('assets/')) {
        return Image.asset(
          _selectedImagePath!,
          width: 100,
          height: 100,
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
        );
      }
      return Image.file(
        File(_selectedImagePath!),
        width: 100,
        height: 100,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
      );
    }

    if (_currentPhotoUrl != null && _currentPhotoUrl!.isNotEmpty) {
      final isNetwork = _currentPhotoUrl!.startsWith('http://') ||
          _currentPhotoUrl!.startsWith('https://');
      if (isNetwork) {
        return Image.network(
          _currentPhotoUrl!,
          width: 100,
          height: 100,
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          errorBuilder: (context, error, stackTrace) {
            return const Icon(Icons.person, size: 50, color: AppColors.primary);
          },
        );
      }
      if (_currentPhotoUrl!.startsWith('assets/')) {
        return Image.asset(
          _currentPhotoUrl!,
          width: 100,
          height: 100,
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          errorBuilder: (context, error, stackTrace) {
            return const Icon(Icons.person, size: 50, color: AppColors.primary);
          },
        );
      }
      return Image.file(
        File(_currentPhotoUrl!),
        width: 100,
        height: 100,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        errorBuilder: (context, error, stackTrace) {
          return const Icon(Icons.person, size: 50, color: AppColors.primary);
        },
      );
    }

    return const Icon(Icons.person, size: 50, color: AppColors.primary);
  }
}
