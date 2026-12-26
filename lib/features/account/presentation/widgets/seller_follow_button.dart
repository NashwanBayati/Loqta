import 'dart:async';

import 'package:flutter/material.dart';

/// Displays the authenticated viewer's own relation. Only a confirmed server
/// response changes the button; a failed write leaves its previous state intact.
class SellerFollowButton extends StatefulWidget {
  const SellerFollowButton({
    super.key,
    required this.signedIn,
    required this.watchFollowing,
    required this.setFollowing,
  });

  final bool signedIn;
  final Stream<bool> Function() watchFollowing;
  final Future<bool> Function(bool desired) setFollowing;

  @override
  State<SellerFollowButton> createState() => _SellerFollowButtonState();
}

class _SellerFollowButtonState extends State<SellerFollowButton> {
  StreamSubscription<bool>? _subscription;
  bool? _following;
  bool _busy = false;
  bool _readFailed = false;
  bool? _latestRelation;

  String _tr(String ar, String en) =>
      Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

  @override
  void initState() {
    super.initState();
    if (widget.signedIn) _listen();
  }

  void _listen() {
    _subscription?.cancel();
    _subscription = widget.watchFollowing().listen((value) {
      if (!mounted) return;
      _latestRelation = value;
      // The callable response decides the state while a mutation is pending.
      if (!_busy)
        setState(() {
          _following = value;
          _readFailed = false;
        });
    }, onError: (Object _) {
      if (mounted) setState(() => _readFailed = true);
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _notice(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _press() async {
    if (!widget.signedIn) {
      _notice(
          _tr('سجّل الدخول حتى تتابع البائع', 'Sign in to follow this seller'));
      return;
    }
    if (_busy) return;
    if (_readFailed && _following == null) {
      setState(() => _readFailed = false);
      _listen();
      return;
    }
    final before = _following;
    if (before == null) return;
    setState(() => _busy = true);
    try {
      final result = await widget.setFollowing(!before);
      if (mounted)
        setState(() {
          _following = result;
          _readFailed = false;
        });
    } catch (_) {
      if (mounted) {
        setState(() => _following = _latestRelation ?? before);
        _notice(_tr('تعذر تحديث المتابعة، حاول مرة ثانية',
            'Could not update following. Try again.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final waiting = widget.signedIn && _following == null && !_readFailed;
    final following = _following == true;
    final retry = _readFailed && _following == null;
    final label = retry
        ? _tr('إعادة المحاولة', 'Retry')
        : following
            ? _tr('إلغاء المتابعة', 'Unfollow')
            : _tr('متابعة', 'Follow');
    final icon = waiting || _busy
        ? const SizedBox(
            width: 17,
            height: 17,
            child: CircularProgressIndicator(strokeWidth: 2))
        : Icon(retry
            ? Icons.refresh
            : following
                ? Icons.check
                : Icons.person_add_alt_1);
    final pressed = waiting || _busy ? null : _press;
    final colors = Theme.of(context).colorScheme;
    return following
        ? OutlinedButton.icon(
            onPressed: pressed,
            icon: icon,
            label: Text(label),
            style: OutlinedButton.styleFrom(
                foregroundColor: colors.secondary,
                side: BorderSide(color: colors.secondary)))
        : FilledButton.icon(
            onPressed: pressed,
            icon: icon,
            label: Text(label),
            style: FilledButton.styleFrom(
                backgroundColor: colors.primary,
                foregroundColor: colors.onPrimary));
  }
}
