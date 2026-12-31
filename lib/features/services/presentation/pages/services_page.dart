import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/services/service_service.dart';
import '../../../../core/services/image_compression_service.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../widgets/simple_service_form.dart';

class ServicesPage extends StatelessWidget {
  const ServicesPage({super.key});

  bool _isArabic(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'ar';

  String _tr(BuildContext context, String ar, String en) =>
      _isArabic(context) ? ar : en;

  @override
  Widget build(BuildContext context) {
    final serviceService = ServiceService();

    return SimpleServiceForm(
      onSubmit: (service) async {
        try {
          final auth = context.read<EnhancedAuthService>();
          final ownerId = auth.user?.uid;
          if (auth.isGuest || ownerId == null || ownerId.isEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  _tr(context, 'سجل الدخول أولاً لإضافة خدمة',
                      'Please sign in first to add a service'),
                ),
              ),
            );
            return false;
          }

          final serviceToCreate = service.copyWith(ownerId: ownerId);
          await serviceService.createService(serviceToCreate);

          if (!context.mounted) return true;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _tr(context, 'تم إضافة خدمتك بنجاح',
                    'Your service has been added successfully'),
              ),
            ),
          );

          return true;
        } catch (e) {
          if (!context.mounted) return false;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                e is ImagePreparationException
                    ? e.message(arabic: _isArabic(context))
                    : _tr(context, 'تعذر حفظ الخدمة. حاول مرة أخرى.',
                        'Failed to save service. Please try again.'),
              ),
            ),
          );
          return false;
        }
      },
    );
  }
}
