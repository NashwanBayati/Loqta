import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/services/enhanced_auth_service.dart';
import '../data/moderation_service.dart';
import 'moderation_actions.dart';

class BlockedUsersPage extends StatefulWidget {
  const BlockedUsersPage({super.key});
  @override
  State<BlockedUsersPage> createState() => _BlockedUsersPageState();
}

class _BlockedUsersPageState extends State<BlockedUsersPage> {
  late final _service = ModerationService();
  String? _uid;
  Stream<List<BlockedUser>>? _stream;
  final _pending = <String>{};

  Future<void> _unblock(String uid) async {
    setState(() => _pending.add(uid));
    try {
      await _service.setBlocked(uid, false);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        modTr(context, 'تعذر إلغاء الحظر.', 'Could not unblock user.'))));
    } finally {
      if (mounted) setState(() => _pending.remove(uid));
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<EnhancedAuthService>();
    final uid = auth.user?.uid;
    if (uid != _uid) {
      _uid = uid;
      _stream = uid == null || auth.isGuest ? null : _service.watchBlockedUsers(uid);
    }
    return Scaffold(
      appBar: AppBar(title: Text(modTr(context, 'المستخدمون المحظورون', 'Blocked users'))),
      body: uid == null || auth.isGuest
        ? Center(child: Text(modTr(context, 'سجّل الدخول أولاً.', 'Sign in first.')))
        : StreamBuilder<List<BlockedUser>>(
          key: ValueKey(uid), stream: _stream,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text(modTr(context, 'تعذر تحميل القائمة.', 'Could not load list.')));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final ids = snap.data!;
            if (ids.isEmpty) return Center(child: Text(modTr(context, 'لا يوجد مستخدمون محظورون.', 'No blocked users.')));
            return ListView.builder(itemCount: ids.length, itemBuilder: (context, i) {
              final user = ids[i];
              final name = user.displayName;
              // Label is the account's own snapshot of a public display name; old entries remain usable by ID.
              return ListTile(leading: const Icon(Icons.block),
                title: Text(name?.isNotEmpty == true ? name! : user.id),
                subtitle: name?.isNotEmpty == true ? Text(user.id) : null,
                trailing: TextButton(onPressed: _pending.contains(user.id) ? null : () => _unblock(user.id),
                  child: Text(modTr(context, 'إلغاء الحظر', 'Unblock'))));
            });
          },
        ),
    );
  }
}
