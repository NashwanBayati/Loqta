import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/services/enhanced_auth_service.dart';
import '../../../account/presentation/pages/saved_items_page.dart';

/// The old wishlist entry point now displays marketplace bookmarks only.
/// No fake shopping cart or checkout is available in Loqta.
class WishlistPage extends StatelessWidget {
  const WishlistPage({super.key});
  @override
  Widget build(BuildContext context) {
    final auth = context.watch<EnhancedAuthService>();
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final member =
        auth.user != null && !auth.user!.isAnonymous && !auth.isGuest;
    return Scaffold(
      appBar: AppBar(title: Text(ar ? 'المحفوظات' : 'Saved')),
      body: member
          ? const SavedItemsPage()
          : Center(
              child: FilledButton(
                onPressed: () => Navigator.pushNamed(context, '/auth'),
                child: Text(ar ? 'تسجيل الدخول' : 'Sign in'),
              ),
            ),
    );
  }
}
