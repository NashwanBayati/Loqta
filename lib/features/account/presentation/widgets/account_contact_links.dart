import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';

/// Official LOQTA links supplied by the owner. Email opens a composer only.
class AccountContactLinks extends StatelessWidget {
  const AccountContactLinks({super.key, this.launch});
  final Future<bool> Function(Uri)? launch;

  static final facebook = Uri.parse('https://www.facebook.com/LOQTA.iq');
  static final instagram = Uri.parse('https://www.instagram.com/loqta_app');
  static final email = Uri(scheme: 'mailto', path: 'viterp.iq@outlook.com');

  Future<void> _open(BuildContext context, Uri uri) async {
    bool opened = false;
    try {
      opened = await (launch?.call(uri) ??
          launchUrl(uri,
              mode: kIsWeb
                  ? LaunchMode.platformDefault
                  : LaunchMode.externalApplication,
              webOnlyWindowName: uri.scheme == 'https' ? '_blank' : null));
    } catch (_) {
      // Some devices do not have a default browser or mail application.
    }
    if (!opened && context.mounted) {
      final ar = Localizations.localeOf(context).languageCode == 'ar';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ar
            ? 'تعذر فتح الرابط، حاول مرة أخرى.'
            : 'Unable to open the link. Please try again.'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 12,
      children: [
        IconButton(
          key: const ValueKey('account-facebook'),
          tooltip: ar ? 'فيسبوك لُگطة' : 'LOQTA Facebook',
          icon: SvgPicture.asset('assets/icons/facebook-2.svg',
              width: 25, height: 25),
          onPressed: () => _open(context, facebook),
        ),
        IconButton(
          key: const ValueKey('account-instagram'),
          tooltip: ar ? 'إنستغرام لُگطة' : 'LOQTA Instagram',
          icon: SvgPicture.string(
              '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><g fill="none" stroke="#E4405F" stroke-width="2.2"><rect x="3" y="3" width="18" height="18" rx="5"/><circle cx="12" cy="12" r="4"/></g><circle cx="17.5" cy="6.5" r="1.25" fill="#E4405F"/></svg>',
              width: 25,
              height: 25),
          onPressed: () => _open(context, instagram),
        ),
        IconButton(
          key: const ValueKey('account-email'),
          tooltip: ar ? 'البريد الإلكتروني' : 'Email',
          icon: const Icon(Icons.email_outlined, size: 25),
          onPressed: () => _open(context, email),
        ),
      ],
    );
  }
}
