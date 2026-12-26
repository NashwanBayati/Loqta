import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/service.dart';
import '../../../../core/services/coin_service.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/services/service_service.dart';
import '../../../../core/widgets/listing_detail_widgets.dart';
import '../widgets/simple_service_form.dart';

class ServiceDetailsPage extends StatelessWidget {
  const ServiceDetailsPage({
    super.key,
    required this.service,
    this.showOwnerManagement = false,
  });
  final Service service;
  final bool showOwnerManagement;
  @override
  Widget build(BuildContext context) => MarketplaceListingPage(
    collection: 'services',
    id: service.id,
    ownerManagement: showOwnerManagement,
    ownerEdit: _edit,
    ownerBoost: _boost,
  );
  Future<void> _edit(BuildContext context, Map<String, dynamic> data) async {
    final current = Service.fromJson({...data, 'id': service.id});
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => SimpleServiceForm(
        initialService: current,
        onSubmit: (updated) async {
          try {
            await ServiceService().updateService(updated);
            if (context.mounted)
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    listingTr(context, 'تم تحديث الإعلان', 'Listing updated'),
                  ),
                ),
              );
            return true;
          } catch (_) {
            if (context.mounted)
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    listingTr(
                      context,
                      'تعذر تحديث الخدمة',
                      'Unable to update service',
                    ),
                  ),
                ),
              );
            return false;
          }
        },
      ),
    );
  }

  Future<void> _boost(BuildContext context, Map<String, dynamic> data) async {
    final auth = context.read<EnhancedAuthService>();
    if (auth.user == null || auth.isGuest) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(listingTr(c, 'ترويج الخدمة؟', 'Boost service?')),
        content: Text(
          listingTr(
            c,
            'سيتم استخدام رصيد النقاط إذا كانت العملية متاحة.',
            'This uses your coin balance if the operation is available.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(listingTr(c, 'إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(listingTr(c, 'ترويج', 'Boost')),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final result = await context.read<CoinService>().boostServicePost(
      userId: auth.user!.uid,
      serviceId: service.id,
    );
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.success
                ? listingTr(context, 'تم الترويج', 'Boosted')
                : listingTr(context, 'تعذر الترويج', 'Boost unavailable'),
          ),
        ),
      );
  }
}
