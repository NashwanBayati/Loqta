import 'package:flutter/material.dart';
import '../utils/whatsapp_number.dart';

class WhatsAppContactChoice {
  final WhatsAppNumber number;
  final bool saveToProfile;
  const WhatsAppContactChoice(this.number, this.saveToProfile);
}

Future<WhatsAppContactChoice?> showWhatsAppContactDialog(
  BuildContext context, {
  WhatsAppNumber? initial,
  String? recipient,
  bool localOnly = false,
  bool legacySuggestion = false,
}) => showDialog<WhatsAppContactChoice>(
  context: context,
  builder: (_) => WhatsAppContactDialog(
    initial: initial, recipient: recipient, localOnly: localOnly,
    legacySuggestion: legacySuggestion,
  ),
);

class WhatsAppContactDialog extends StatefulWidget {
  final WhatsAppNumber? initial;
  final String? recipient;
  final bool localOnly;
  final bool legacySuggestion;
  const WhatsAppContactDialog({super.key, this.initial, this.recipient,
    this.localOnly = false, this.legacySuggestion = false});

  @override
  State<WhatsAppContactDialog> createState() => _WhatsAppContactDialogState();
}

class _WhatsAppContactDialogState extends State<WhatsAppContactDialog> {
  late final TextEditingController _input;
  late PhoneRegion _region;
  bool _save = false;
  bool get _ar => Localizations.localeOf(context).languageCode == 'ar';
  String tr(String ar, String en) => _ar ? ar : en;
  WhatsAppNumber? get _number =>
      WhatsAppNumber.parse(_input.text, regionIso: _region.iso);

  @override
  void initState() {
    super.initState();
    _region = widget.initial?.region ?? phoneRegion('IQ');
    _input = TextEditingController(text: widget.initial?.national ?? '');
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _selectCountry() async {
    final result = await showModalBottomSheet<PhoneRegion>(
      context: context, isScrollControlled: true,
      builder: (_) => _CountryPicker(initial: _region),
    );
    if (!mounted || result == null) return;
    setState(() {
      _region = result;
      // Changing country is an explicit choice; do not silently keep an old
      // international prefix that would override it.
      if (_input.text.startsWith('+') || _input.text.startsWith('00')) {
        _input.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final number = _number;
    final recipient = widget.recipient;
    return AlertDialog(
      title: Row(children: [
        const Icon(Icons.chat_outlined, color: Color(0xFF168B4E)),
        const SizedBox(width: 8),
        Expanded(child: Text(tr('رقم واتساب', 'WhatsApp number'))),
      ]),
      content: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (recipient != null)
            Text(tr('إرسال رقمي إلى $recipient', 'Share my number with $recipient')),
          if (widget.legacySuggestion)
            Text(tr('رقم التواصل القديم مقترح فقط. تأكد أنه رقم واتساب الذي تريد مشاركته.',
              'Old profile contact is only a suggestion; confirm it is the WhatsApp number you want to share.')),
          if (widget.localOnly)
            Text(tr('الرقم محفوظ على هذا الجهاز فقط. اختر الحفظ مجدداً للمزامنة.',
              'Saved on this device only. Select save again to synchronize.')),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('whatsapp-country'),
            onPressed: _selectCountry, icon: const Icon(Icons.public),
            label: Text(_region.label(_ar), overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('whatsapp-input'), controller: _input,
            keyboardType: TextInputType.phone, textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: tr('رقم الهاتف', 'Phone number'),
              hintText: _region.iso == 'IQ' ? '07XX XXX XXXX' : tr('الرقم المحلي أو الدولي', 'Local or international number'),
              errorText: _input.text.trim().isNotEmpty && number == null
                ? tr('أدخل رقماً بتنسيق صحيح', 'Enter a valid phone format') : null,
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (number != null) ...[
            const SizedBox(height: 10),
            Text(number.e164, textDirection: TextDirection.ltr,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            Text(number.region.label(_ar), style: Theme.of(context).textTheme.bodySmall),
          ],
          const SizedBox(height: 10),
          if (recipient != null)
            CheckboxListTile(
              key: const Key('whatsapp-save-consent'),
              contentPadding: EdgeInsets.zero, dense: true,
              value: _save, onChanged: (v) => setState(() => _save = v ?? false),
              title: Text(tr('احفظ الرقم في ملفي الشخصي', 'Save the number in my profile')),
              subtitle: Text(tr('خاص بحسابي، لا يُعرض للآخرين إلا عندما أشاركه.',
                'Private to my account; only shared when I choose.')),
            )
          else
            Text(tr('حفظ الرقم للتواصل فقط. لا يغير رقم تسجيل الدخول ولا يؤكد تسجيله في واتساب.',
              'Save this contact only. It does not change your sign-in number or verify WhatsApp registration.')),
        ],
      )),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context),
          child: Text(tr('إلغاء', 'Cancel'))),
        FilledButton(
          key: const Key('whatsapp-confirm'),
          onPressed: number == null ? null : () =>
            Navigator.pop(context, WhatsAppContactChoice(number, recipient == null || _save)),
          child: Text(recipient == null ? tr('حفظ الرقم', 'Save number') : tr('تأكيد وإرسال', 'Confirm and send')),
        ),
      ],
    );
  }
}

class _CountryPicker extends StatefulWidget {
  final PhoneRegion initial;
  const _CountryPicker({required this.initial});
  @override
  State<_CountryPicker> createState() => _CountryPickerState();
}

class _CountryPickerState extends State<_CountryPicker> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final countries = [...phoneRegions]..sort((a,b) {
      if (a.iso == 'IQ') return -1;
      if (b.iso == 'IQ') return 1;
      return (ar ? a.arabicName : a.englishName).compareTo(ar ? b.arabicName : b.englishName);
    });
    final q = WhatsAppNumber.asciiDigits(_query.toLowerCase().trim());
    final matches = countries.where((c) => c.label(ar).toLowerCase().contains(q) ||
      c.englishName.toLowerCase().contains(q) || c.iso.toLowerCase().contains(q)).toList();
    return SafeArea(child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(height: MediaQuery.sizeOf(context).height * .64,
        child: Column(children: [
          Padding(padding: const EdgeInsets.all(14), child: TextField(
            key: const Key('whatsapp-country-search'),
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search),
              labelText: ar ? 'ابحث عن الدولة أو الرمز' : 'Find a country or calling code'),
          )),
          Expanded(child: ListView.builder(itemCount: matches.length,
            itemBuilder: (_, i) {
              final c = matches[i];
              return ListTile(title: Text(c.label(ar)),
                trailing: widget.initial.iso == c.iso ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(context, c));
            })),
        ]),
      ),
    ));
  }
}
