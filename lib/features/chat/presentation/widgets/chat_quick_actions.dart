import 'package:flutter/material.dart';

enum ChatShareLocation { current, home, work }

bool validChatCoordinates(double? lat, double? lng) =>
    lat != null && lng != null && lat.isFinite && lng.isFinite &&
    lat.abs() <= 90 && lng.abs() <= 180;

class ChatQuickActions extends StatelessWidget {
  final bool homeAvailable, workAvailable, busy, whatsappSaved;
  final void Function(ChatShareLocation) onLocation;
  final VoidCallback onWhatsApp, onImage;
  const ChatQuickActions({
    super.key, required this.homeAvailable, required this.workAvailable,
    required this.busy, required this.whatsappSaved,
    required this.onLocation, required this.onWhatsApp, required this.onImage,
  });

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final colors = Theme.of(context).colorScheme;
    Widget item({required String keyName, required IconData icon,
      required String label, required VoidCallback action, bool available = true,
      bool green = false}) {
      final tint = green ? const Color(0xFF168B4E) : colors.primary;
      return Expanded(child: Tooltip(
        message: available ? label : ar ? 'الموقع غير محفوظ في حسابك' : 'Location is not saved in your account',
        child: Semantics(button: true, enabled: available && !busy, label: label,
          child: InkWell(
            key: Key(keyName),
            borderRadius: BorderRadius.circular(12),
            onTap: busy || !available ? null : action,
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 36, height: 36, decoration: BoxDecoration(
                    color: tint.withValues(alpha: available ? .10 : .035),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, size: 20, color: available ? tint : colors.onSurface.withValues(alpha: .35)),
                ),
                const SizedBox(height: 3),
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600,
                    color: available ? colors.onSurface : colors.onSurface.withValues(alpha: .40))),
              ]),
            ),
          ),
        ),
      ));
    }
    return Material(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
        child: Row(children: [
          item(keyName: 'chat-share-current', icon: Icons.my_location,
            label: ar ? 'الحالي' : 'Current', action: () => onLocation(ChatShareLocation.current)),
          item(keyName: 'chat-share-home', icon: Icons.home_outlined,
            label: ar ? 'البيت' : 'Home', available: homeAvailable, action: () => onLocation(ChatShareLocation.home)),
          item(keyName: 'chat-share-work', icon: Icons.work_outline,
            label: ar ? 'العمل' : 'Work', available: workAvailable, action: () => onLocation(ChatShareLocation.work)),
          item(keyName: 'chat-share-whatsapp', icon: whatsappSaved ? Icons.mark_chat_read_outlined : Icons.chat_outlined,
            label: ar ? 'واتساب' : 'WhatsApp', green: true, action: onWhatsApp),
          item(keyName: 'chat-share-photo', icon: Icons.image_outlined,
            label: ar ? 'صورة' : 'Photo', action: onImage),
        ]),
      ),
    );
  }
}
