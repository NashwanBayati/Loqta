import 'package:flutter/material.dart';

String listingTr(BuildContext context, String ar, String en) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

/// A two-step, mobile-first editor. Review is a local preview; the only
/// operation allowed to publish is the explicit second-step action.
class GuidedListingScaffold extends StatefulWidget {
  const GuidedListingScaffold({
    super.key,
    required this.title,
    required this.editor,
    required this.reviewBuilder,
    required this.validate,
    required this.onPublish,
    required this.hasChanges,
    this.editing = false,
  });
  final String title;
  final Widget editor;
  final Widget Function(BuildContext) reviewBuilder;
  final bool Function() validate;
  final Future<bool> Function() onPublish;
  final bool Function() hasChanges;
  final bool editing;

  @override
  State<GuidedListingScaffold> createState() => _GuidedListingScaffoldState();
}

class _GuidedListingScaffoldState extends State<GuidedListingScaffold> {
  bool _review = false;
  bool _busy = false;
  bool _allowPop = false;

  String _tr(String ar, String en) => listingTr(context, ar, en);

  Future<void> _leave() async {
    if (_busy) return;
    if (_review) {
      setState(() => _review = false);
      return;
    }
    if (widget.hasChanges()) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(_tr('ترك المسودة؟', 'Discard draft?')),
          content: Text(
            _tr(
              'لم يتم نشر التعديلات. ستفقد البيانات غير المحفوظة.',
              'Your changes are not published and will be lost.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(_tr('متابعة التحرير', 'Keep editing')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(_tr('ترك المسودة', 'Discard')),
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
    }
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  Future<void> _next() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    if (!_review) {
      if (widget.validate()) setState(() => _review = true);
      return;
    }
    setState(() => _busy = true);
    bool ok = false;
    try {
      ok = await widget.onPublish();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _tr(
                'تعذر نشر الإعلان. تحقق من الاتصال وحاول مجدداً.',
                'Could not publish. Check your connection and retry.',
              ),
            ),
          ),
        );
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) _allowPop = true;
    });
    if (ok)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop(true);
      });
  }

  Widget _step(String label, bool active) {
    final colors = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        decoration: BoxDecoration(
          color: active
              ? colors.primary.withValues(alpha: .13)
              : colors.surface,
          border: Border.all(
            color: active ? colors.primary : colors.outlineVariant,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: active
                ? (Theme.of(context).brightness == Brightness.dark
                      ? colors.primary
                      : const Color(0xFFB54700))
                : colors.onSurfaceVariant,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: colors.surface,
          foregroundColor: colors.onSurface,
          centerTitle: false,
          automaticallyImplyLeading: false,
          leading: IconButton(
            tooltip: _tr('رجوع', 'Back'),
            onPressed: _busy ? null : _leave,
            icon: const Icon(Icons.arrow_back),
          ),
          title: Text(widget.title),
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _tr(
                            'خطوتان واضحتان قبل النشر',
                            'Two clear steps before publishing',
                          ),
                          style: TextStyle(color: colors.onSurfaceVariant),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            _step(
                              _tr('١ تفاصيل الإعلان', '1 Listing details'),
                              !_review,
                            ),
                            const SizedBox(width: 8),
                            _step(
                              _tr('٢ مراجعة ونشر', '2 Review and publish'),
                              _review,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: IgnorePointer(
                      ignoring: _busy,
                      child: IndexedStack(
                        index: _review ? 1 : 0,
                        children: [
                          SingleChildScrollView(
                            key: const PageStorageKey('listingEditor'),
                            padding: const EdgeInsets.all(16),
                            child: widget.editor,
                          ),
                          if (_review)
                            SingleChildScrollView(
                              key: const PageStorageKey('listingReview'),
                              padding: const EdgeInsets.all(16),
                              child: widget.reviewBuilder(context),
                            )
                          else
                            const SizedBox.shrink(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Material(
            color: colors.surface,
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_review)
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() => _review = false),
                          child: Text(_tr('رجوع للتعديل', 'Back to edit')),
                        ),
                      SizedBox(
                        height: 52,
                        child: FilledButton(
                          key: const ValueKey('publish-next'),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFF97316),
                            foregroundColor: Colors.black87,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _busy ? null : _next,
                          child: _busy
                              ? const SizedBox.square(
                                  dimension: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  _review
                                      ? (widget.editing
                                            ? _tr(
                                                'حفظ التعديلات',
                                                'Save changes',
                                              )
                                            : _tr(
                                                'نشر الإعلان',
                                                'Publish listing',
                                              ))
                                      : _tr(
                                          'معاينة الإعلان',
                                          'Preview listing',
                                        ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ListingInfoCard extends StatelessWidget {
  const ListingInfoCard({
    super.key,
    required this.title,
    required this.body,
    this.icon = Icons.info_outline,
  });
  final String title;
  final String body;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final teal = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF7DD3DF)
        : const Color(0xFF0C6476);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: teal.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: teal),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(color: teal, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 5),
                Text(body, style: TextStyle(color: colors.onSurface)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
