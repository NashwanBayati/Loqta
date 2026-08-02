import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/services/service_service.dart';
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
          final ownerId = context.read<EnhancedAuthService>().user?.uid;
          if (ownerId == null || ownerId.isEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  _tr(context, 'سجل الدخول أولاً لإضافة خدمة',
                      'Please sign in first to add a service'),
                ),
              ),
            );
            return;
          }

          final serviceToCreate = service.copyWith(ownerId: ownerId);
          await serviceService.createService(serviceToCreate);

          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _tr(context, 'تم إضافة خدمتك بنجاح',
                    'Your service has been added successfully'),
              ),
            ),
          );

          if (!context.mounted) return;
          Navigator.pop(context);
        } catch (e) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _tr(context, 'تعذر حفظ الخدمة: $e',
                    'Failed to save service: $e'),
              ),
            ),
          );
        }
      },
    );
  }
}
