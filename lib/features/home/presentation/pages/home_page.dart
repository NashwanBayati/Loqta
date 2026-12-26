import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/services/enhanced_auth_service.dart';
import '../../../account/presentation/pages/account_page.dart';
import '../../../account/presentation/pages/saved_items_page.dart';
import '../../../chat/presentation/pages/chat_list_page.dart';
import '../../../product/presentation/pages/product_upload_page.dart';
import '../../../services/presentation/pages/services_page.dart';
import 'discover_feed_page.dart';

/// The marketplace has five genuine destinations. Publish is an action, not
/// a placeholder tab; private tabs are created only after the member opens them.
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  static final ValueNotifier<int?> switchTab = ValueNotifier<int?>(null);
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;
  final Set<int> _visited = {0};
  final ValueNotifier<int> _discoverRefresh = ValueNotifier(0);
  String _tr(String ar, String en) =>
      Localizations.localeOf(context).languageCode == 'ar' ? ar : en;
  bool _member(EnhancedAuthService auth) =>
      auth.user != null && !auth.user!.isAnonymous && !auth.isGuest;
  @override
  void initState() {
    super.initState();
    HomePage.switchTab.addListener(_externalTab);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _externalTab();
    });
  }

  @override
  void dispose() {
    HomePage.switchTab.removeListener(_externalTab);
    _discoverRefresh.dispose();
    super.dispose();
  }

  void _externalTab() {
    final target = HomePage.switchTab.value;
    if (target != null && mounted) {
      if ([0, 1, 3, 4].contains(target)) {
        setState(() => {_index = target, _visited.add(target)});
      }
      HomePage.switchTab.value = null;
    }
  }

  Future<void> _signInDialog() async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_tr('سجّل الدخول أولاً', 'Sign in first')),
        content: Text(
          _tr(
            'يمكنك تصفح الإعلانات مجاناً. النشر والحفظ والمراسلة تتطلب حساباً مسجلاً.',
            'Browse freely. Posting, saving and messaging require an account.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_tr('استمرار التصفح', 'Keep browsing')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_tr('تسجيل الدخول', 'Sign in')),
          ),
        ],
      ),
    );
    if (answer == true && mounted) Navigator.pushNamed(context, '/auth');
  }

  Future<void> _publish() async {
    final auth = context.read<EnhancedAuthService>();
    if (!_member(auth)) {
      await _signInDialog();
      return;
    }
    final type = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _tr('إنشاء إعلان', 'Create a listing'),
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              _tr(
                'حدد نوع الإعلان، ثم راجع التفاصيل قبل النشر.',
                'Choose the listing type, then review before publishing.',
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.inventory_2_outlined),
                title: Text(
                  _tr('منتج للبيع أو الإيجار', 'Product for sale or rent'),
                ),
                subtitle: Text(
                  _tr(
                    'صور وسعر وفئة وموقع عام',
                    'Photos, price, category and governorate',
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.pop(context, 'product'),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.handyman_outlined),
                title: Text(_tr('خدمة', 'Service')),
                subtitle: Text(
                  _tr(
                    'وصف الخدمة وتكلفتها وموقعها العام',
                    'Description, price and governorate',
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.pop(context, 'service'),
              ),
            ),
          ],
        ),
      ),
    );
    if (type == null || !mounted) return;
    if (!_member(context.read<EnhancedAuthService>())) {
      await _signInDialog();
      return;
    }
    final posted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => type == 'product'
            ? const ProductUploadPage()
            : const ServicesPage(),
      ),
    );
    if (posted == true && mounted) {
      setState(() => {_index = 0, _visited.add(0)});
      _discoverRefresh.value++;
    }
  }

  Widget _guestPage(IconData icon, String title, String description) =>
      Scaffold(
        appBar: AppBar(
          title: Text(title),
          backgroundColor: Theme.of(context).colorScheme.surface,
          foregroundColor: Theme.of(context).colorScheme.onSurface,
          automaticallyImplyLeading: false,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 58,
                    color: Theme.of(context).colorScheme.secondary,
                  ),
                  const SizedBox(height: 12),
                  Text(description, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.pushNamed(context, '/auth'),
                    child: Text(_tr('تسجيل الدخول', 'Sign in')),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
  Widget _tab(int index, Widget child) =>
      _visited.contains(index) ? child : const SizedBox.shrink();
  @override
  Widget build(BuildContext context) {
    final auth = context.watch<EnhancedAuthService>();
    final member = _member(auth);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          DiscoverFeedPage(refreshSignal: _discoverRefresh),
          _tab(
            1,
            member
                ? Scaffold(
                    key: ValueKey('saved:${auth.user!.uid}'),
                    appBar: AppBar(
                      title: Text(_tr('المحفوظات', 'Saved')),
                      backgroundColor: colors.surface,
                      foregroundColor: colors.onSurface,
                      automaticallyImplyLeading: false,
                    ),
                    body: const SavedItemsPage(),
                  )
                : _guestPage(
                    Icons.bookmark_border,
                    _tr('المحفوظات', 'Saved'),
                    _tr(
                      'سجّل الدخول لحفظ الإعلانات والعودة إليها لاحقاً.',
                      'Sign in to save listings and find them later.',
                    ),
                  ),
          ),
          const SizedBox.shrink(),
          _tab(
            3,
            member
                ? ChatListPage(key: ValueKey('messages:${auth.user!.uid}'))
                : _guestPage(
                    Icons.chat_bubble_outline,
                    _tr('الرسائل', 'Messages'),
                    _tr(
                      'سجّل الدخول للتواصل مع المعلنين من داخل التطبيق.',
                      'Sign in to contact sellers within the app.',
                    ),
                  ),
          ),
          _tab(4, const AccountPage()),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        height: 76,
        backgroundColor: colors.surface,
        indicatorColor: colors.primary.withValues(alpha: .13),
        selectedIndex: _index,
        onDestinationSelected: (index) {
          if (index == 2) {
            _publish();
            return;
          }
          setState(() => {_index = index, _visited.add(index)});
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: colors.primary),
            label: _tr('اكتشف', 'Discover'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.bookmark_border),
            selectedIcon: Icon(Icons.bookmark, color: colors.primary),
            label: _tr('المحفوظات', 'Saved'),
          ),
          NavigationDestination(
            icon: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFFF97316),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(Icons.add, size: 27, color: Colors.black87),
            ),
            label: _tr('انشر', 'Publish'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble, color: colors.primary),
            label: _tr('الرسائل', 'Messages'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person, color: colors.primary),
            label: _tr('حسابي', 'Account'),
          ),
        ],
      ),
    );
  }
}
