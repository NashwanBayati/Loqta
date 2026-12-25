import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:geolocator/geolocator.dart';

import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/constants/iraq_governorates.dart';

class EditHomeAddressesPage extends StatefulWidget {
  const EditHomeAddressesPage({Key? key}) : super(key: key);

  @override
  State<EditHomeAddressesPage> createState() => _EditHomeAddressesPageState();
}

class _EditHomeAddressesPageState extends State<EditHomeAddressesPage> {
  // Home 1
  String? _governorate1;
  double? _lat1;
  double? _lng1;
  bool _isLoading1 = false;

  // Home 2
  String? _governorate2;
  double? _lat2;
  double? _lng2;
  bool _isLoading2 = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentAddresses();
  }

  void _loadCurrentAddresses() {
    final authService =
        Provider.of<EnhancedAuthService>(context, listen: false);
    final appUser = authService.appUser;

    if (appUser != null) {
      _governorate1 = appUser.homeGovernorate1;
      _lat1 = appUser.homeAddress1Lat;
      _lng1 = appUser.homeAddress1Lng;

      _governorate2 = appUser.homeGovernorate2;
      _lat2 = appUser.homeAddress2Lat;
      _lng2 = appUser.homeAddress2Lng;
    }
  }

  Future<bool> _ensureLocationAccess() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('يرجى تفعيل خدمة الموقع (GPS) أولاً'),
            action: SnackBarAction(
              label: 'الإعدادات',
              onPressed: Geolocator.openLocationSettings,
            ),
          ),
        );
      }
      return false;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم رفض إذن الموقع')),
        );
      }
      return false;
    }

    if (permission == LocationPermission.deniedForever) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                const Text('إذن الموقع مرفوض دائمًا، فعّله من إعدادات التطبيق'),
            action: SnackBarAction(
              label: 'الإعدادات',
              onPressed: Geolocator.openAppSettings,
            ),
          ),
        );
      }
      return false;
    }

    return true;
  }

  Future<void> _captureLocation(int homeNumber) async {
    final isHome1 = homeNumber == 1;
    setState(() {
      if (isHome1) {
        _isLoading1 = true;
      } else {
        _isLoading2 = true;
      }
    });

    try {
      final canProceed = await _ensureLocationAccess();
      if (!canProceed) {
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      // Auto-detect governorate
      final nearestGovernorate = IraqGovernorates.getNearestGovernorate(
        position.latitude,
        position.longitude,
      );

      setState(() {
        if (isHome1) {
          _governorate1 = nearestGovernorate.nameArabic;
          _lat1 = position.latitude;
          _lng1 = position.longitude;
          _isLoading1 = false;
        } else {
          _governorate2 = nearestGovernorate.nameArabic;
          _lat2 = position.latitude;
          _lng2 = position.longitude;
          _isLoading2 = false;
        }
      });

      // Auto-save
      await _saveAddresses();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'تم حفظ ${nearestGovernorate.nameArabic}',
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      setState(() {
        if (isHome1) {
          _isLoading1 = false;
        } else {
          _isLoading2 = false;
        }
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('تعذر الحصول على الموقع، حاول مرة أخرى'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _saveAddresses() async {
    try {
      final authService =
          Provider.of<EnhancedAuthService>(context, listen: false);
      final currentUser = authService.appUser;

      if (currentUser != null) {
        final updatedUser = currentUser.copyWith(
          homeGovernorate1: _governorate1,
          homeArea1: null,
          homeAddress1Lat: _lat1,
          homeAddress1Lng: _lng1,
          homeGovernorate2: _governorate2,
          homeArea2: null,
          homeAddress2Lat: _lat2,
          homeAddress2Lng: _lng2,
        );

        await authService.updateUserProfile(updatedUser);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ في الحفظ: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _clearLocation(int homeNumber) {
    setState(() {
      if (homeNumber == 1) {
        _governorate1 = null;
        _lat1 = null;
        _lng1 = null;
      } else {
        _governorate2 = null;
        _lat2 = null;
        _lng2 = null;
      }
    });
    _saveAddresses();
  }

  Future<void> _setManualLocation(int homeNumber, IraqGovernorate g) async {
    setState(() {
      if (homeNumber == 1) {
        _governorate1 = g.nameArabic;
        _lat1 = g.centerLat;
        _lng1 = g.centerLng;
      } else {
        _governorate2 = g.nameArabic;
        _lat2 = g.centerLat;
        _lng2 = g.centerLng;
      }
    });
    await _saveAddresses();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم حفظ ${g.nameArabic}'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const CustomAppBar(
        title: 'عناويني في العراق',
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Info Card
          Card(
            color: Colors.blue.shade50,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.info_outline,
                      color: Colors.blue.shade700, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'اختر محافظتك يدوياً من القائمة، أو اضغط GPS لحفظ موقعك الدقيق. الموقع المحفوظ يُستخدم للنشر ويُرسل في المحادثات.',
                      style: TextStyle(
                        color: Colors.blue.shade700,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 32),

          // Home 1
          _buildHomeCard(
            title: 'المنزل',
            icon: Icons.home,
            iconColor: Colors.blue,
            governorate: _governorate1,
            latitude: _lat1,
            longitude: _lng1,
            isLoading: _isLoading1,
            onCapture: () => _captureLocation(1),
            onClear: () => _clearLocation(1),
            onManualSelect: (g) => _setManualLocation(1, g),
          ),

          const SizedBox(height: 20),

          // Home 2
          _buildHomeCard(
            title: 'العمل',
            icon: Icons.home_outlined,
            iconColor: Colors.green,
            governorate: _governorate2,
            latitude: _lat2,
            longitude: _lng2,
            isLoading: _isLoading2,
            onCapture: () => _captureLocation(2),
            onClear: () => _clearLocation(2),
            onManualSelect: (g) => _setManualLocation(2, g),
          ),

          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildHomeCard({
    required String title,
    required IconData icon,
    required Color iconColor,
    required String? governorate,
    required double? latitude,
    required double? longitude,
    required bool isLoading,
    required VoidCallback onCapture,
    required VoidCallback onClear,
    required ValueChanged<IraqGovernorate> onManualSelect,
  }) {
    final hasLocation =
        governorate != null && latitude != null && longitude != null;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              hasLocation ? Colors.green.shade50 : Colors.orange.shade50,
              Colors.white,
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Title
            Row(
              children: [
                Icon(icon, color: iconColor, size: 32),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Governorate Display
            if (hasLocation)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green.shade300, width: 2),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'المحافظة',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          governorate,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Icon(
                      Icons.check_circle,
                      color: Colors.green.shade600,
                      size: 32,
                    ),
                  ],
                ),
              )
            else
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.location_off,
                      color: Colors.orange.shade700,
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'لم يتم تعيين الموقع',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.orange.shade700,
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 16),

            // Manual governorate picker (no GPS needed)
            DropdownButtonFormField<String>(
              value: IraqGovernorates.arabicNames.contains(governorate)
                  ? governorate
                  : null,
              decoration: InputDecoration(
                labelText: 'اختر المحافظة يدوياً (بدون GPS)',
                prefixIcon: const Icon(Icons.map_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                filled: true,
                fillColor: Colors.white,
              ),
              items: IraqGovernorates.all
                  .map(
                    (g) => DropdownMenuItem<String>(
                      value: g.nameArabic,
                      child: Text(g.nameArabic),
                    ),
                  )
                  .toList(),
              onChanged: (name) {
                if (name == null) return;
                final g = IraqGovernorates.findByArabicName(name);
                if (g != null) onManualSelect(g);
              },
            ),

            const SizedBox(height: 12),

            // Buttons Row
            Row(
              children: [
                // Capture Button
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: isLoading ? null : onCapture,
                    icon: isLoading
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Theme.of(context).primaryColor,
                              ),
                            ),
                          )
                        : const Icon(Icons.my_location),
                    label: Text(
                      isLoading ? 'جاري...' : 'استخدم موقعي',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                // Clear Button
                if (hasLocation)
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: IconButton(
                      onPressed: onClear,
                      icon: Icon(
                        Icons.close,
                        color: Colors.red.shade600,
                        size: 24,
                      ),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.red.shade50,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
