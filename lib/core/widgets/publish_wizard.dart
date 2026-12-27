import 'package:flutter/material.dart';

const _orange = Color(0xFFF97316);
const _teal = Color(0xFF0C6476);

/// Common visual shell for both product and service announcement forms.
/// Owns only the scroll position and presentation; the caller owns the form
/// data, step validation, photo uploads and final submission.
class PublishWizardFrame extends StatefulWidget {
  const PublishWizardFrame({
    super.key,
    required this.arabic,
    required this.isService,
    required this.step,
    required this.body,
    required this.onBack,
    required this.onNext,
    this.busy = false,
    this.nextLabel,
  });
  final bool arabic, isService, busy;
  final int step;
  final Widget body;
  final VoidCallback? onBack, onNext;
  final String? nextLabel;

  @override
  State<PublishWizardFrame> createState() => _PublishWizardFrameState();
}

class _PublishWizardFrameState extends State<PublishWizardFrame> {
  final ScrollController _scroll = ScrollController();
  String tr(String ar, String en) => widget.arabic ? ar : en;

  @override
  void didUpdateWidget(covariant PublishWizardFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.step != oldWidget.step) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final labels = [
      tr('الصور', 'Photos'), tr('البيانات', 'Details'),
      tr('السعر والموقع', 'Price & location'), tr('مراجعة', 'Review'),
    ];
    final step = widget.step.clamp(0, 3).toInt();
    final nextText = widget.nextLabel ?? (step == 3
        ? tr('نشر الإعلان', 'Publish listing')
        : tr('التالي: ${labels[step+1]}', 'Next: ${labels[step+1]}'));
    return Directionality(textDirection: widget.arabic ? TextDirection.rtl : TextDirection.ltr,
      child: SafeArea(top: false, child: Column(children: [
        Expanded(child: Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(children: [
            if (!keyboard)
              Padding(padding: const EdgeInsets.fromLTRB(13, 9, 13, 5),
                child: _PublishTypeStrip(arabic: widget.arabic, isService: widget.isService)),
            Container(
              color: theme.colorScheme.surface,
              child: Padding(padding: const EdgeInsets.fromLTRB(13, 7, 13, 8),
                child: _PublishStepStrip(labels: labels, selected: step, arabic: widget.arabic)),
            ),
            Expanded(child: SingleChildScrollView(
              key: const ValueKey('publish-wizard-scroll'),
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(13, 12, 13, 18),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: widget.body,
            )),
          ]),
        ))),
        Material(color: theme.colorScheme.surface, elevation: 5,
          child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 746),
            child: Padding(padding: const EdgeInsets.fromLTRB(13, 10, 13, 10), child: Row(children: [
              if (widget.onBack != null) ...[
                OutlinedButton(
                  key: const ValueKey('publish-wizard-back'),
                  onPressed: widget.busy ? null : widget.onBack,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(78, 47),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    side: BorderSide(color: theme.colorScheme.outlineVariant),
                  ),
                  child: Text(step == 0 ? tr('رجوع','Back') : tr('السابق','Previous'),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(child: FilledButton(
                key: const ValueKey('publish-wizard-next'),
                onPressed: widget.busy ? null : widget.onNext,
                style: FilledButton.styleFrom(backgroundColor: _orange,
                  foregroundColor: const Color(0xFF22160D),
                  minimumSize: const Size(0, 47),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: widget.busy
                    ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const SizedBox(width: 18, height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2)),
                        const SizedBox(width: 7), Flexible(child: Text(step == 3 ? tr('جاري رفع الصور وحفظ الإعلان…', 'Uploading photos and saving…') : tr('جاري الحفظ…', 'Saving…'))),
                      ])
                    : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Flexible(child: Text(nextText, textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w800))),
                        const SizedBox(width: 6),
                        Icon(step == 3 ? Icons.check_rounded
                            : widget.arabic ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded, size: 18),
                      ]),
              )),
            ]))),
          )),
      ])),
    );
  }
}

class _PublishTypeStrip extends StatelessWidget {
  const _PublishTypeStrip({required this.arabic, required this.isService});
  final bool arabic, isService;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    Widget chip(bool service) {
      final selected = service == isService;
      final title = service ? (arabic ? 'خدمة' : 'Service') : (arabic ? 'منتج' : 'Product');
      final detail = service
        ? (arabic ? 'قدّم مهاراتك وخدماتك' : 'Offer your services')
        : (arabic ? 'اعرض منتجاً للبيع أو الإيجار' : 'Sell or rent an item');
      return Expanded(child: Semantics(selected: selected, label: title, child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
        decoration: BoxDecoration(color: selected
            ? dark ? const Color(0xFF493125) : const Color(0xFFFFF2E3)
            : theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(13), border: Border.all(
            color: selected ? _orange : theme.colorScheme.outlineVariant, width: selected ? 1.6 : 1)),
        child: Row(children: [
          Icon(service ? Icons.handyman_outlined : Icons.inventory_2_outlined,
            color: selected ? _orange : theme.colorScheme.secondary, size: 23),
          const SizedBox(width: 6),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900)),
            Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ])),
          if (selected) Icon(Icons.check_rounded, size: 15, color: _orange),
        ]),
      )));
    }
    return Row(children: [chip(false), const SizedBox(width: 8), chip(true)]);
  }
}

class _PublishStepStrip extends StatelessWidget {
  const _PublishStepStrip({required this.labels, required this.selected, required this.arabic});
  final List<String> labels;
  final int selected;
  final bool arabic;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(children: [
      Row(children: [
        Expanded(child: Text(labels[selected], style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900))),
        Text(arabic ? 'الخطوة ${selected+1} من 4' : 'Step ${selected+1} of 4',
            style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.secondary, fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: 8),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(child: Semantics(selected: i == selected, label: labels[i],
            child: Column(children: [
              Row(children: [
                Expanded(child: Container(height: 2, color: i <= selected && i > 0
                    ? _teal : i == 0 ? Colors.transparent : theme.colorScheme.outlineVariant)),
                Container(width: 29, height: 29, decoration: BoxDecoration(shape: BoxShape.circle,
                    color: i < selected ? _teal : i == selected ? _orange : theme.colorScheme.surfaceContainerHighest),
                  child: Center(child: i < selected
                    ? const Icon(Icons.check, color: Colors.white, size: 17)
                    : Text('${i+1}', style: TextStyle(fontWeight: FontWeight.w900,
                        color: i == selected ? const Color(0xFF21160C) : theme.colorScheme.onSurfaceVariant)))),
                Expanded(child: Container(height: 2, color: i < selected
                    ? _teal : i == labels.length-1 ? Colors.transparent : theme.colorScheme.outlineVariant)),
              ]),
              const SizedBox(height: 4),
              Text(labels[i], maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: i == selected ? theme.colorScheme.onSurface : theme.colorScheme.onSurfaceVariant,
                  fontWeight: i == selected ? FontWeight.w900 : FontWeight.w600)),
            ]),
          )),
      ]),
    ]);
  }
}

class PublishSection extends StatelessWidget {
  const PublishSection({super.key, required this.title, this.subtitle, required this.child});
  final String title;
  final String? subtitle;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(subtitle!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
          const SizedBox(height: 10), child,
        ]),
      ),
    );
  }
}

class PublishReviewSection extends StatelessWidget {
  const PublishReviewSection({super.key, required this.title, required this.child, required this.onEdit, required this.arabic});
  final String title;
  final Widget child;
  final VoidCallback onEdit;
  final bool arabic;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: const EdgeInsets.all(13),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900))),
            TextButton.icon(onPressed: onEdit, icon: const Icon(Icons.edit_outlined, size: 17),
              label: Text(arabic ? 'تعديل' : 'Edit')),
          ]),
          Divider(height: 12, color: theme.colorScheme.outlineVariant),
          child,
        ]),
      ),
    );
  }
}

/// Leave the sticky navigation usable when showing photo limits or other
/// validation messages. A fixed snackbar across the Scaffold body obscures
/// both bottom controls on small phones.
void showPublishNotice(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    behavior: SnackBarBehavior.floating,
    margin: const EdgeInsets.fromLTRB(12, 0, 12, 78),
    content: Text(message),
    backgroundColor: error ? Theme.of(context).colorScheme.error : null,
  ));
}

class PublishReviewRow extends StatelessWidget {
  const PublishReviewRow({super.key, required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: 4, child: Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
        const SizedBox(width: 10),
        Expanded(flex: 6, child: Text(value, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700))),
      ],
    ));
  }
}

/// Same visual type choice that appears in the shared wizard shell.
/// true = service, false = product; no data is created by selecting a type.
class PublishTypePicker extends StatelessWidget {
  const PublishTypePicker({super.key, required this.arabic, required this.onSelect});
  final bool arabic;
  final ValueChanged<bool> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String tr(String ar, String en) => arabic ? ar : en;
    Widget option(bool service) {
      final title = service ? tr('خدمة', 'Service') : tr('منتج', 'Product');
      final subtitle = service ? tr('اعرض مهارتك أو خدمتك', 'Offer your services')
        : tr('اعرض منتجاً للبيع أو الإيجار', 'Sell or rent an item');
      return Material(
        color: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15),
            side: BorderSide(color: theme.colorScheme.outlineVariant)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey(service ? 'publish-type-service' : 'publish-type-product'),
          onTap: () => onSelect(service),
          child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [
            Container(width: 50, height: 50, decoration: BoxDecoration(
              color: const Color(0xFFFFF1E3), borderRadius: BorderRadius.circular(14)),
              child: Icon(service ? Icons.handyman_outlined : Icons.inventory_2_outlined,
                color: const Color(0xFFB54A08), size: 28)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
              Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ])),
            Icon(arabic ? Icons.chevron_left : Icons.chevron_right, color: theme.colorScheme.secondary),
          ])),
        ),
      );
    }
    return Directionality(textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      child: SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(17, 4, 17, 22),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('ماذا تريد أن تنشر؟', 'What would you like to publish?'),
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(tr('أربع خطوات بسيطة ومراجعة قبل النشر', 'Four simple steps with a final review'),
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 14), option(false), const SizedBox(height: 10), option(true),
        ]),
      )),
    );
  }
}
