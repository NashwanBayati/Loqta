import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/services/service_service.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../widgets/simple_service_form.dart';

class ServicesPage extends StatefulWidget {
  const ServicesPage({super.key});
  @override
  State<ServicesPage> createState() => _ServicesPageState();
}

class _ServicesPageState extends State<ServicesPage> {
  final _serviceService = ServiceService();
  late final String _draftId = _serviceService.newListingDraftId();
  String _tr(String ar, String en) =>
      Localizations.localeOf(context).languageCode == 'ar' ? ar : en;
  @override
  Widget build(BuildContext context) {
    final auth = context.watch<EnhancedAuthService>();
    final user = auth.user;
    if (user == null || user.isAnonymous || auth.isGuest)
      return Scaffold(
        appBar: AppBar(title: Text(_tr('إنشاء إعلان', 'Create listing'))),
        body: Center(
          child: FilledButton(
            onPressed: () => Navigator.pushNamed(context, '/auth'),
            child: Text(_tr('تسجيل الدخول أولاً', 'Sign in first')),
          ),
        ),
      );
    return SimpleServiceForm(
      draftId: _draftId,
      onSubmit: (service) async {
        try {
          final current = context.read<EnhancedAuthService>().user;
          if (current == null ||
              current.isAnonymous ||
              current.uid != service.ownerId)
            return false;
          await _serviceService.createService(service);
          if (mounted)
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  _tr(
                    'تم تأكيد نشر الخدمة.',
                    'Your service listing was published.',
                  ),
                ),
              ),
            );
          return true;
        } catch (_) {
          return false;
        }
      },
    );
  }
}
