import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/theme/loqta_colors.dart';
import '../../services/support_chat_service.dart';

/// Explicitly opt the currently authenticated administrator into receiving
/// support requests in their own normal Messages inbox.
class SupportReceiverPage extends StatefulWidget {
  const SupportReceiverPage({super.key});

  @override
  State<SupportReceiverPage> createState() => _SupportReceiverPageState();
}

class _SupportReceiverPageState extends State<SupportReceiverPage> {
  final SupportChatService _service = SupportChatService();
  bool _loading = true;
  String? _receiver;
  String? _error;
  bool _loaded = false;
  bool _busy = false;
  String? _checkedUid;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.watch<EnhancedAuthService>();
    final uid = auth.appUser?.isAdmin == true && !auth.isGuest
        ? auth.user?.uid
        : null;
    if (_checkedUid != uid) {
      _checkedUid = uid;
      _loaded = false;
      _receiver = null;
      if (uid != null) {
        _loading = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && uid == _checkedUid) _load();
        });
      }
    }
  }

  Future<void> _load() async {
    final uid = _checkedUid;
    if (uid == null) return;
    setState(() {
      _loading = true;
      _error = null;
      _loaded = false;
    });
    try {
      final receiver = await _service.configuredReceiver();
      if (!mounted || uid != _checkedUid) return;
      setState(() {
        _receiver = receiver;
        _loaded = true;
      });
    } catch (_) {
      if (mounted && uid == _checkedUid)
        setState(
          () => _error = 'تعذر قراءة إعداد الدعم. تحقق من الصلاحيات والاتصال.',
        );
    } finally {
      if (mounted && uid == _checkedUid) setState(() => _loading = false);
    }
  }

  Future<void> _change(bool enable) async {
    if (_busy || !_loaded || _checkedUid == null) return;
    final uid = _checkedUid;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(enable ? 'تفعيل استقبال الدعم؟' : 'إيقاف استقبال الطلبات؟'),
        content: Text(
          enable
              ? 'ستصل الطلبات الجديدة إلى رسائل حسابك الحالي بصفة الإدارة. المحادثات القديمة لا تتغير.'
              : 'لن يتمكن المستخدمون من فتح طلبات جديدة حتى التفعيل مرة أخرى. المحادثات القديمة تبقى في الرسائل.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(enable ? 'تفعيل' : 'إيقاف'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || uid != _checkedUid) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (enable) {
        await _service.enableForMyAccount();
      } else {
        await _service.disableForMyAccount();
      }
      if (!mounted || uid != _checkedUid) return;
      // Read back from server instead of claiming a write succeeded locally.
      await _load();
      if (!mounted || !_loaded) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _receiver == uid
                ? 'استقبال طلبات الدعم مفعّل في رسائلك.'
                : 'تم إيقاف استقبال طلبات جديدة.',
          ),
        ),
      );
    } catch (_) {
      if (mounted && uid == _checkedUid)
        setState(
          () => _error = 'لم يتم تأكيد التغيير؛ أعد التحقق وحاول مرة أخرى.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<EnhancedAuthService>();
    final uid = auth.user?.uid;
    final allowed =
        auth.appUser?.isAdmin == true && !auth.isGuest && uid != null;
    final mine = _receiver != null && _receiver == uid;
    final assignedElsewhere = _receiver != null && !mine;
    return Scaffold(
      appBar: AppBar(title: const Text('استقبال دعم المستخدمين')),
      body: !allowed
          ? const Center(child: Text('هذه الإعدادات خاصة بالإدارة.'))
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.headset_mic_outlined,
                              color: LoqtaColors.orange,
                              size: 40,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'دعم لگطة',
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'حدد حساب الإدارة الذي يستقبل الشكاوى والاقتراحات وطلبات الدعم كمحادثات عادية.',
                            ),
                            const SizedBox(height: 14),
                            if (_loading)
                              const LinearProgressIndicator()
                            else if (_loaded)
                              Chip(
                                avatar: Icon(
                                  mine
                                      ? Icons.check_circle_outline
                                      : Icons.info_outline,
                                ),
                                label: Text(
                                  mine
                                      ? 'تستقبل الطلبات في حسابك'
                                      : assignedElsewhere
                                      ? 'مرتبط بحساب إدارة آخر'
                                      : 'الاستقبال غير مفعّل',
                                ),
                              ),
                            if (_error != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Text(
                                  _error!,
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (assignedElsewhere && _loaded)
                      const Text(
                        'حساب آخر مفعّل بالفعل. لا يمكن استبداله من هنا.',
                      ),
                    if (_loaded && !assignedElsewhere)
                      FilledButton.icon(
                        key: const ValueKey('support-receiver-toggle'),
                        onPressed: _busy || _loading
                            ? null
                            : () => _change(!mine),
                        icon: Icon(
                          mine
                              ? Icons.pause_circle_outline
                              : Icons.mark_chat_unread_outlined,
                        ),
                        label: Text(
                          mine
                              ? 'إيقاف استقبال الطلبات الجديدة'
                              : 'استقبال الطلبات في حسابي',
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: LoqtaColors.orange,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.all(14),
                        ),
                      ),
                    OutlinedButton.icon(
                      onPressed: _busy || _loading ? null : _load,
                      icon: const Icon(Icons.refresh),
                      label: const Text('تحديث الحالة'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
