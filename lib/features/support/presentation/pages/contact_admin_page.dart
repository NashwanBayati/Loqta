import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/theme/loqta_colors.dart';
import '../../../chat/presentation/pages/chat_detail_page.dart';
import '../../services/support_chat_service.dart';

class ContactAdminPage extends StatefulWidget {
  const ContactAdminPage({super.key});

  @override
  State<ContactAdminPage> createState() => _ContactAdminPageState();
}

class _ContactAdminPageState extends State<ContactAdminPage> {
  final _form = GlobalKey<FormState>();
  final _subject = TextEditingController();
  final _details = TextEditingController();
  late final SupportChatService _service;
  SupportCategory _category = SupportCategory.support;
  String? _requestId;
  bool _sending = false;
  bool _checking = false;
  bool _available = false;
  String? _checkedUid;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = SupportChatService();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.watch<EnhancedAuthService>();
    final uid = auth.isGuest ? null : auth.user?.uid;
    if (_checkedUid != uid) {
      // Never retain one account's unsent complaint for another account.
      if (_checkedUid != null) {
        _subject.clear();
        _details.clear();
        _category = SupportCategory.support;
      }
      _checkedUid = uid;
      _available = false;
      _checking = false;
      _sending = false;
      _error = null;
      _requestId = null;
      if (uid != null) {
        _checking = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _checkedUid == uid) _checkAvailability();
        });
      }
    }
  }

  @override
  void dispose() {
    _subject.dispose();
    _details.dispose();
    super.dispose();
  }

  Future<void> _checkAvailability() async {
    final uid = _checkedUid;
    if (uid == null) return;
    setState(() {
      _available = false;
      _checking = true;
      _error = null;
    });
    try {
      final result = await _service.isAvailable();
      if (!mounted || uid != _checkedUid) return;
      setState(() {
        _available = result;
        if (!result) _error = 'التواصل مع الإدارة غير متاح حالياً.';
      });
    } catch (_) {
      if (!mounted || uid != _checkedUid) return;
      setState(() => _error = 'تعذر التحقق من فريق الدعم. حاول مرة أخرى.');
    } finally {
      if (mounted && uid == _checkedUid) setState(() => _checking = false);
    }
  }

  Future<void> _send() async {
    if (_sending || !_available || !_form.currentState!.validate()) return;
    final auth = context.read<EnhancedAuthService>();
    final uid = auth.user?.uid;
    if (auth.isGuest || uid == null || uid != _checkedUid) return;
    final draft = SupportRequestDraft(
      category: _category,
      subject: _subject.text,
      details: _details.text,
    );
    final id = _requestId ??= _service.newRequestId();
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final result = await _service.submit(
        requestId: id,
        draft: draft,
        displayName: auth.appUser?.name,
        avatar: auth.appUser?.profileImageUrl,
      );
      if (!mounted ||
          context.read<EnhancedAuthService>().user?.uid != result.senderUid)
        return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.alreadySent
                ? 'هذا الطلب مُرسل مسبقاً. يمكنك متابعة الرد هنا.'
                : 'تم إرسال طلبك إلى الإدارة. تابع الرد في الرسائل.',
          ),
        ),
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ChatDetailPage(
            chatId: result.chatId,
            otherUserId: result.adminUid,
            otherUserName: SupportChatService.adminName,
            currentUserId: result.senderUid,
            currentUserName: result.senderName,
            currentUserAvatar: result.senderAvatar,
            productId: '',
            productTitle: result.subject,
          supportCategory: result.category,
          supportSubject: result.subject,
          ),
        ),
      );
    } on SupportUnavailable {
      if (mounted)
        setState(() {
          _available = false;
          _error = 'التواصل مع الإدارة غير متاح حالياً؛ مسودتك ما زالت هنا.';
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _error = 'تعذر تأكيد الإرسال. حاول مرة أخرى؛ لن يكرر الطلب نفسه.';
        });
    } finally {
      if (mounted && _checkedUid == uid) setState(() => _sending = false);
    }
  }

  IconData _icon(SupportCategory type) => switch (type) {
    SupportCategory.complaint => Icons.report_problem_outlined,
    SupportCategory.suggestion => Icons.lightbulb_outline,
    SupportCategory.support => Icons.headset_mic_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<EnhancedAuthService>();
    final signedIn = !auth.isGuest && auth.user?.uid != null;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('تواصل مع الإدارة')),
      body: SafeArea(
        child: !signedIn
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.lock_outline,
                        color: LoqtaColors.orange,
                        size: 44,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'سجّل دخولك أولاً لتتابع طلبك والردود داخل خانة الرسائل.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('العودة إلى الحساب'),
                      ),
                    ],
                  ),
                ),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: Form(
                    key: _form,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
                      children: [
                        Card(
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const CircleAvatar(
                                  radius: 25,
                                  backgroundColor: LoqtaColors.orange,
                                  foregroundColor: Colors.white,
                                  child: Icon(Icons.support_agent),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'فريق لگطة',
                                        style: theme.textTheme.titleLarge,
                                      ),
                                      const SizedBox(height: 4),
                                      const Text(
                                        'اختر نوع الطلب واكتب عنواناً واضحاً. سنرد عليك هنا في الرسائل.',
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text('نوع الطلب', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 8),
                        // Wrap keeps all three category cards readable on phones.
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: SupportCategory.values
                              .map(
                                (type) => ChoiceChip(
                                  key: ValueKey(
                                    'support-category-${type.name}',
                                  ),
                                  avatar: Icon(_icon(type), size: 18),
                                  label: Text(type.title),
                                  selected: _category == type,
                                  onSelected: _sending
                                      ? null
                                      : (_) => setState(() => _category = type),
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 20),
                        TextFormField(
                          key: const ValueKey('support-subject'),
                          controller: _subject,
                          enabled: !_sending,
                          maxLength: 120,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'عنوان الطلب',
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) {
                            final text = (value ?? '').trim();
                            if (text.isEmpty) return 'أدخل عنواناً مختصراً';
                            if (text.length > 120) return 'العنوان طويل جداً';
                            return null;
                          },
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          key: const ValueKey('support-details'),
                          controller: _details,
                          enabled: !_sending,
                          minLines: 5,
                          maxLines: 10,
                          maxLength: 2000,
                          decoration: const InputDecoration(
                            labelText: 'التفاصيل',
                            hintText: 'اشرح لنا المشكلة أو فكرتك بالتفصيل',
                            border: OutlineInputBorder(),
                            alignLabelWithHint: true,
                          ),
                          validator: (value) {
                            final text = (value ?? '').trim();
                            if (text.isEmpty) return 'اكتب تفاصيل طلبك';
                            if (text.length > 2000)
                              return 'التفاصيل طويلة جداً';
                            return null;
                          },
                        ),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline,
                              color: theme.colorScheme.primary,
                              size: 19,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'لا ترسل كلمة المرور أو رمز تسجيل الدخول. سيظهر الطلب في رسائلك ورسائل الإدارة.',
                              ),
                            ),
                          ],
                        ),
                        if (_checking) ...[
                          const SizedBox(height: 16),
                          const LinearProgressIndicator(),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 16),
                          Text(
                            _error!,
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                          if (!_available && !_checking)
                            TextButton.icon(
                              onPressed: _checkAvailability,
                              icon: const Icon(Icons.refresh),
                              label: const Text('إعادة التحقق'),
                            ),
                        ],
                        const SizedBox(height: 22),
                        FilledButton.icon(
                          key: const ValueKey('send-support-request'),
                          onPressed: !_available || _checking || _sending
                              ? null
                              : _send,
                          style: FilledButton.styleFrom(
                            backgroundColor: LoqtaColors.orange,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          icon: _sending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.send_outlined),
                          label: Text(
                            _sending ? 'جارٍ الإرسال…' : 'إرسال الطلب',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
